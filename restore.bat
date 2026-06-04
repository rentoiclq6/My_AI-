@echo off
setlocal enabledelayedexpansion

:: ============================================================
:: agent-sync -- restore.bat (Windows CMD restore script)
:: Ported from restore.sh for native Windows CMD compatibility
::
:: Usage:
::   restore.bat                          :: interactive menu
::   restore.bat --all                    :: restore all (backup first)
::   restore.bat --apply-local-permissions
::   restore.bat --undo                   :: undo latest restore
::   restore.bat --undo <backup_name>     :: undo specific backup
::   restore.bat --undo-latest            :: undo latest restore
::   restore.bat --list-backups           :: list available backups
::   restore.bat --help                   :: show help
:: ============================================================

:: -- Determine script directory
set "SYNC_DIR=%~dp0"
if "%SYNC_DIR:~-1%"=="\" set "SYNC_DIR=%SYNC_DIR:~0,-1%"

set "CLAUDE_DIR=%USERPROFILE%\.claude"
set "BACKUP_ROOT=%SYNC_DIR%\.restore-backups"
set "APPLY_LOCAL=false"
set "HAS_ERROR=false"
set "RESTORE_ALL=false"
set "SKIP_MENU=false"
set "ACTION=menu"
set "UNDO_TARGET="
set "BACKUP_DIR="
set "AUTO_YES_AFTER_A=false"

:: ============================================================
:: Parse arguments
:: ============================================================
:parse_loop
if "%~1"=="" goto parse_done
if /i "%~1"=="--apply-local-permissions" (
    set "APPLY_LOCAL=true"
    shift & goto parse_loop
)
if /i "%~1"=="--all" (
    set "RESTORE_ALL=true"
    set "SKIP_MENU=true"
    set "ACTION=restore"
    shift & goto parse_loop
)
if /i "%~1"=="-a" (
    set "RESTORE_ALL=true"
    set "SKIP_MENU=true"
    set "ACTION=restore"
    shift & goto parse_loop
)
if /i "%~1"=="--undo" (
    set "ACTION=undo"
    set "SKIP_MENU=true"
    shift
    if not "%~1"=="" if not "%~1:~0,2%"=="--" (
        set "UNDO_TARGET=%~1"
        shift
    )
    goto parse_loop
)
if /i "%~1"=="-u" (
    set "ACTION=undo"
    set "SKIP_MENU=true"
    shift
    if not "%~1"=="" if not "%~1:~0,2%"=="--" (
        set "UNDO_TARGET=%~1"
        shift
    )
    goto parse_loop
)
if /i "%~1"=="--undo-latest" (
    set "ACTION=undo"
    set "SKIP_MENU=true"
    set "UNDO_TARGET=latest"
    shift & goto parse_loop
)
if /i "%~1"=="--list-backups" (
    set "ACTION=list-backups"
    set "SKIP_MENU=true"
    shift & goto parse_loop
)
if /i "%~1"=="--help" (
    echo Usage: restore.bat [options]
    echo.
    echo Interactive mode (no args):
    echo   Main menu - restore item by item / restore all / undo / list backups / exit
    echo.
    echo Options:
    echo   --all, -a                   Restore all (auto-backup first, no prompts per item)
    echo   --apply-local-permissions   Apply permissions when restoring settings.local.json
    echo   --undo, -u [backup_name]    Undo restore from backup
    echo   --undo-latest               Undo most recent restore
    echo   --list-backups              List all available backups
    echo   --help, -h                  Show this help
    echo.
    echo Shortcuts during item-by-item restore:
    echo   y / Enter = Yes    n = No    a = Yes to all from now on    q = Quit
    echo.
    echo Notes:
    echo   Before each restore, current .claude config is backed up to
    echo   agent-sync\.restore-backups\[timestamp]\, undoable via --undo.
    exit /b 0
)
if /i "%~1"=="-h" (
    echo Usage: restore.bat [options]
    echo.
    echo Interactive mode (no args):
    echo   Main menu - restore item by item / restore all / undo / list backups / exit
    echo.
    echo Options:
    echo   --all, -a                   Restore all (auto-backup first, no prompts per item)
    echo   --apply-local-permissions   Apply permissions when restoring settings.local.json
    echo   --undo, -u [backup_name]    Undo restore from backup
    echo   --undo-latest               Undo most recent restore
    echo   --list-backups              List all available backups
    echo   --help, -h                  Show this help
    echo.
    echo Shortcuts during item-by-item restore:
    echo   y / Enter = Yes    n = No    a = Yes to all from now on    q = Quit
    echo.
    echo Notes:
    echo   Before each restore, current .claude config is backed up to
    echo   agent-sync\.restore-backups\[timestamp]\, undoable via --undo.
    exit /b 0
)
:: Check for --undo=value format
set "arg1=%~1"
set "undo_prefix=!arg1:~0,7!"
if "!undo_prefix!"=="--undo=" (
    set "ACTION=undo"
    set "SKIP_MENU=true"
    set "UNDO_TARGET=!arg1:~7!"
    shift & goto parse_loop
)
shift
goto parse_loop

:parse_done

echo.
echo ========================================
echo    Remu Restore Assistant -- Claude Code Config Restore
echo ========================================

:: ============================================================
:: Main dispatch loop
:: ============================================================
:main_loop
if "%SKIP_MENU%"=="false" (
    call :show_main_menu
    if "!ACTION!"=="exit" exit /b 0
)

if "%ACTION%"=="list-backups" (
    call :list_backups
    echo.
    call :ask_yes_no "Return to main menu?" true
    if !ERRORLEVEL! equ 0 (
        set "ACTION=menu"
        set "SKIP_MENU=false"
        goto :main_loop
    )
    exit /b 0
)

if "%ACTION%"=="undo" (
    call :list_backups
    if "!UNDO_TARGET!"=="" if "%SKIP_MENU%"=="false" (
        echo.
        set /p "UNDO_TARGET=Enter backup name to undo (press Enter for latest): "
    )
    call :perform_undo
    exit /b 0
)

if "%ACTION%"=="restore" (
    call :run_restore_flow
    exit /b 0
)

echo Unknown action: %ACTION%
exit /b 1

:: ============================================================
:: Utility: ask_restore with y/n/a/q
:: ============================================================
:ask_restore
if "%RESTORE_ALL%"=="true" exit /b 0
if "%AUTO_YES_AFTER_A%"=="true" exit /b 0
:ask_restore_loop
echo.
set /p "ans=%~1 -- Restore? [y=yes / n=no / a=all / q=quit] : "
if /i "!ans!"=="y" exit /b 0
if /i "!ans!"=="yes" exit /b 0
if "!ans!"=="" exit /b 0
if /i "!ans!"=="n" exit /b 1
if /i "!ans!"=="no" exit /b 1
if /i "!ans!"=="a" (
    set "AUTO_YES_AFTER_A=true"
    set "RESTORE_ALL=true"
    exit /b 0
)
if /i "!ans!"=="q" (
    echo Restore cancelled (no changes made).
    exit /b 2
)
echo Please enter y / n / a / q, or press Enter (= yes).
goto :ask_restore_loop

:: ============================================================
:: Utility: ask_yes_no with default
:: ============================================================
:ask_yes_no
set "default_yes=%~2"
:ask_yn_loop
if "%default_yes%"=="true" (
    set /p "ans=%~1 [Y/n]: "
) else (
    set /p "ans=%~1 [y/N]: "
)
if /i "!ans!"=="y" exit /b 0
if /i "!ans!"=="yes" exit /b 0
if /i "!ans!"=="n" exit /b 1
if /i "!ans!"=="no" exit /b 1
if "!ans!"=="" (
    if "%default_yes%"=="true" (exit /b 0) else (exit /b 1)
)
echo Please enter y or n.
goto :ask_yn_loop

:: ============================================================
:: Utility: backup a single file
:: ============================================================
:_backup_file
if exist "%~1" (
    if not exist "%~2" mkdir "%~2"
    copy /Y "%~1" "%~2\" >nul 2>nul
    for %%F in ("%~1") do echo     [OK] %%~nxF
    exit /b 0
)
exit /b 1

:: ============================================================
:: Utility: backup a directory (only if non-empty)
:: ============================================================
:_backup_dir
if exist "%~1\" (
    set "has_content=false"
    for /f "delims=" %%F in ('dir /b /a "%~1" 2^>nul') do set "has_content=true"
    if "!has_content!"=="true" (
        for %%D in ("%~2") do set "dest_parent=%%~dpD"
        if not exist "!dest_parent!" mkdir "!dest_parent!"
        if exist "%~2" rmdir /s /q "%~2"
        xcopy /E /I /H /Y "%~1" "%~2" >nul 2>nul
        set "item_count=0"
        for /f "delims=" %%F in ('dir /b /s "%~2" 2^>nul') do set /a item_count+=1
        echo     [OK] %~3 (!item_count! items^)
        exit /b 0
    )
)
exit /b 1

:: ============================================================
:: Generate timestamp (YYYYMMDD-HHMMSS format)
:: ============================================================
:get_timestamp
for /f "usebackq delims=" %%T in (`powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd-HHmmss'"`) do set "TIMESTAMP=%%T"
goto :eof

:: ============================================================
:: Backup all configs before restore
:: ============================================================
:backup_all_configs
call :get_timestamp
set "BACKUP_DIR=%BACKUP_ROOT%\!TIMESTAMP!"
if not exist "%BACKUP_DIR%\config" mkdir "%BACKUP_DIR%\config"

echo.
echo [BACKUP] Backing up current config to:
echo          !BACKUP_DIR!
echo ----------------------------------------

call :_backup_file "%CLAUDE_DIR%\settings.json" "%BACKUP_DIR%\config" || echo     (skipped: settings.json not found^)
call :_backup_file "%CLAUDE_DIR%\settings.local.json" "%BACKUP_DIR%\config" || echo     (skipped: settings.local.json not found^)
call :_backup_file "%CLAUDE_DIR%\CLAUDE.md" "%BACKUP_DIR%\config" || echo     (skipped: CLAUDE.md not found^)
call :_backup_dir "%CLAUDE_DIR%\skills" "%BACKUP_DIR%\skills" "skills" || echo     (skipped: skills dir empty or missing^)
call :_backup_dir "%CLAUDE_DIR%\output-styles" "%BACKUP_DIR%\output-styles" "output-styles" || echo     (skipped: output-styles dir empty or missing^)
call :_backup_dir "%CLAUDE_DIR%\agents" "%BACKUP_DIR%\agents" "agents" || echo     (skipped: agents dir empty or missing^)
call :_backup_dir "%CLAUDE_DIR%\commands" "%BACKUP_DIR%\commands" "commands" || echo     (skipped: commands dir empty or missing^)
call :_backup_dir "%CLAUDE_DIR%\stacks" "%BACKUP_DIR%\stacks" "stacks" || echo     (skipped: stacks dir empty or missing^)
call :_backup_dir "%CLAUDE_DIR%\bin" "%BACKUP_DIR%\bin" "bin" || echo     (skipped: bin dir empty or missing^)

:: Generate ISO timestamp for manifest
for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz'"`) do set "ISO_TS=%%I"

:: Write manifest.json
(
echo {
echo   "created_at": "!ISO_TS!",
echo   "backup_dir": "!BACKUP_DIR!",
echo   "claude_dir": "!CLAUDE_DIR!",
echo   "sync_dir": "!SYNC_DIR!",
echo   "restored_items": []
echo }
) > "%BACKUP_DIR%\manifest.json"

:: Record latest pointer (Windows-compatible, no symlinks)
if not exist "%BACKUP_ROOT%" mkdir "%BACKUP_ROOT%"
echo !TIMESTAMP! > "%BACKUP_ROOT%\latest.txt"

echo ----------------------------------------
echo   [OK] Backup complete: !BACKUP_DIR!
goto :eof

:: ============================================================
:: Record restored item to manifest (via PowerShell or fallback)
:: ============================================================
:record_restored_item
if "!BACKUP_DIR!"=="" goto :eof
if not exist "!BACKUP_DIR!\manifest.json" goto :eof

:: Try PowerShell first (always available on Win10+)
powershell -NoProfile -Command "$p='!BACKUP_DIR!\manifest.json'; $i='%~1'; $m=Get-Content $p -Raw | ConvertFrom-Json; if ($m.restored_items -notcontains $i) { $m.restored_items += $i; $m | ConvertTo-Json -Depth 5 | Set-Content $p -Encoding UTF8 }" 2>nul
if %ERRORLEVEL% equ 0 goto :eof

:: Fallback: simple log file
echo "%~1" >> "%BACKUP_DIR%\restored_items.log" 2>nul
goto :eof

:: ============================================================
:: List available backups
:: ============================================================
:list_backups
echo.
echo [BACKUPS] Available backups in:
echo           %BACKUP_ROOT%
echo ----------------------------------------

if not exist "%BACKUP_ROOT%" (
    echo   (no backups found^)
    goto :eof
)

set "latest_ts="
if exist "%BACKUP_ROOT%\latest.txt" (
    for /f "usebackq delims=" %%L in ("%BACKUP_ROOT%\latest.txt") do set "latest_ts=%%L"
)

set "found=0"
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "Get-ChildItem '%BACKUP_ROOT%' -Directory | Where-Object { $_.Name -ne 'latest' -and (Test-Path (Join-Path $_.FullName 'manifest.json')) } | Sort-Object Name -Descending | ForEach-Object { $_.Name }"`) do (
    set /a found+=1
    set "marker="
    if "%%D"=="!latest_ts!" set "marker=  <-- latest"
    echo   [!found!] %%D!marker!
    powershell -NoProfile -Command "$m=Get-Content '%BACKUP_ROOT%\%%D\manifest.json' -Raw | ConvertFrom-Json; Write-Host ('      Created: ' + $m.created_at); $items=$m.restored_items; if ($items) { Write-Host ('      Restored: ' + ($items -join ', ')) } else { Write-Host '      Restored: (none recorded)'}" 2>nul
)
if !found! equ 0 echo   (no valid backups found^)
echo ----------------------------------------
goto :eof

:: ============================================================
:: Resolve undo target directory
:: ============================================================
:resolve_undo_dir
set "target=%~1"
if not "!target!"=="" (
    if exist "!target!\" (
        echo !target!
        exit /b 0
    )
    if exist "%BACKUP_ROOT%\!target!\" (
        echo %BACKUP_ROOT%\!target!
        exit /b 0
    )
    echo   [ERROR] Cannot find backup: !target!
    exit /b 1
)

:: Try latest.txt
if exist "%BACKUP_ROOT%\latest.txt" (
    for /f "usebackq delims=" %%L in ("%BACKUP_ROOT%\latest.txt") do set "ts=%%L"
    if exist "%BACKUP_ROOT%\!ts!\" (
        echo %BACKUP_ROOT%\!ts!
        exit /b 0
    )
)

:: Fallback: newest directory
set "newest="
for /f "usebackq delims=" %%D in (`powershell -NoProfile -Command "Get-ChildItem '%BACKUP_ROOT%' -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'manifest.json') } | Sort-Object Name -Descending | Select-Object -First 1 | ForEach-Object { $_.FullName }"`) do (
    set "newest=%%D"
    goto :found_newest
)
:found_newest
if not "!newest!"=="" (
    echo !newest!
    exit /b 0
)

echo   [ERROR] No backups available. Run a restore first to create a backup.
exit /b 1

:: ============================================================
:: Perform undo (restore from backup)
:: ============================================================
:perform_undo
call :resolve_undo_dir "%UNDO_TARGET%"
if %ERRORLEVEL% neq 0 exit /b 1
set "UNDO_RESOLVED=%UNDO_RESOLVED%"

echo.
echo [UNDO] Undo restore
echo   Source backup: %UNDO_RESOLVED%
echo   Target dir:    %CLAUDE_DIR%
echo.

call :ask_yes_no "Confirm writing backup back to .claude? (will overwrite current files)" false
if !ERRORLEVEL! neq 0 (
    echo Undo cancelled.
    exit /b 0
)

if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"

echo.
echo Restoring...

if exist "%UNDO_RESOLVED%\config\settings.json" (
    copy /Y "%UNDO_RESOLVED%\config\settings.json" "%CLAUDE_DIR%\settings.json" >nul 2>nul
    echo   [OK] settings.json
)
if exist "%UNDO_RESOLVED%\config\settings.local.json" (
    copy /Y "%UNDO_RESOLVED%\config\settings.local.json" "%CLAUDE_DIR%\settings.local.json" >nul 2>nul
    echo   [OK] settings.local.json
)
if exist "%UNDO_RESOLVED%\config\CLAUDE.md" (
    copy /Y "%UNDO_RESOLVED%\config\CLAUDE.md" "%CLAUDE_DIR%\CLAUDE.md" >nul 2>nul
    echo   [OK] CLAUDE.md
)

for %%N in (skills output-styles agents commands stacks bin) do (
    if exist "%UNDO_RESOLVED%\%%N\" (
        if exist "%CLAUDE_DIR%\%%N" rmdir /s /q "%CLAUDE_DIR%\%%N"
        xcopy /E /I /H /Y "%UNDO_RESOLVED%\%%N" "%CLAUDE_DIR%\%%N" >nul 2>nul
        echo   [OK] %%N/
    )
)

for %%F in ("%UNDO_RESOLVED%") do set "undo_name=%%~nxF"
echo.
echo ========================================
echo [OK] Undo complete -- restored to backup: !undo_name!
echo      To undo again: restore.bat --undo !undo_name!
echo ========================================
goto :eof

:: ============================================================
:: Show main menu
:: ============================================================
:show_main_menu
:show_main_menu_retry
echo.
echo Please select an action:
echo   1^) Restore item by item (auto-backup first^)
echo   2^) Restore all (auto-backup first^)
echo   3^) Undo most recent restore
echo   4^) List available backups
echo   5^) Exit
echo.
set /p "choice=Enter choice [1-5]: "
if "!choice!"=="1" (
    set "ACTION=restore"
    set "RESTORE_ALL=false"
    set "AUTO_YES_AFTER_A=false"
    exit /b 0
)
if "!choice!"=="2" (
    set "ACTION=restore"
    set "RESTORE_ALL=true"
    set "AUTO_YES_AFTER_A=true"
    exit /b 0
)
if "!choice!"=="3" (
    set "ACTION=undo"
    exit /b 0
)
if "!choice!"=="4" (
    set "ACTION=list-backups"
    exit /b 0
)
if "!choice!"=="5" (
    echo Exiting.
    set "ACTION=exit"
    exit /b 0
)
if /i "!choice!"=="q" (
    echo Exiting.
    set "ACTION=exit"
    exit /b 0
)
echo Invalid choice, please try again.
goto :show_main_menu_retry

:: ============================================================
:: Check prerequisites
:: ============================================================
:check_prerequisites
set "strict=%~1"
if "%strict%"=="true" (
    where claude >nul 2>nul
    if !ERRORLEVEL! equ 0 (
        for /f "delims=" %%W in ('where claude 2^>nul') do set "claude_path=%%W"
        echo   [OK] Claude installed: !claude_path!
    ) else (
        echo   [WARN] claude command not found
        echo          Install: npm install -g @anthropic-ai/claude-code
        set "HAS_ERROR=true"
    )

    if not exist "%SYNC_DIR%\config\settings.json" (
        echo   [WARN] Missing file: %SYNC_DIR%\config\settings.json
        set "HAS_ERROR=true"
    )
    if not exist "%SYNC_DIR%\config\.env.example" (
        echo   [WARN] Missing file: %SYNC_DIR%\config\.env.example
        set "HAS_ERROR=true"
    )
)

if "%HAS_ERROR%"=="true" (
    echo [ERROR] Prerequisites check failed. Please fix and retry.
    exit /b 1
)
echo   [OK] Prerequisites check passed
goto :eof

:: ============================================================
:: Load .env if present
:: ============================================================
:load_env_if_present
echo.
echo [ENV] Loading environment variables...
if exist "%SYNC_DIR%\config\.env" (
    for /f "usebackq delims=" %%L in ("%SYNC_DIR%\config\.env") do (
        set "line=%%L"
        if not "!line:~0,1!"=="#" (
            if not "!line!"=="" (
                for /f "tokens=1* delims==" %%K in ("!line!") do (
                    set "env_val=%%L"
                    set "%%K=!env_val!"
                )
            )
        )
    )
    echo   [OK] .env loaded
) else (
    echo   [WARN] .env not found (API Key in settings may still be placeholder^)
    echo          Copy: copy "%SYNC_DIR%\config\.env.example" "%SYNC_DIR%\config\.env"
)
goto :eof

:: ============================================================
:: Restore settings.json
:: ============================================================
:restore_settings
call :ask_restore "1. settings.json (API and model config^)"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring settings.json...
if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"

if exist "%SYNC_DIR%\config\.env" (
    if defined ANTHROPIC_AUTH_TOKEN (
        set "AUTH_TOKEN=!ANTHROPIC_AUTH_TOKEN!"
    ) else (
        set "AUTH_TOKEN=__PLACEHOLDER__REPLACE_ME__"
    )
    powershell -NoProfile -Command "(Get-Content '%SYNC_DIR%\config\settings.json' -Raw -Encoding UTF8) -replace '__PLACEHOLDER__REPLACE_ME__', '!AUTH_TOKEN!' | Set-Content '%CLAUDE_DIR%\settings.json' -Encoding UTF8 -NoNewline" 2>nul
    if !ERRORLEVEL! equ 0 (
        echo   [OK] Restored (API Key filled from .env^)
    ) else (
        echo   [WARN] PowerShell substitution failed, copying raw file
        copy /Y "%SYNC_DIR%\config\settings.json" "%CLAUDE_DIR%\settings.json" >nul 2>nul
        echo   [WARN] API Key is still placeholder, edit %CLAUDE_DIR%\settings.json manually
    )
) else (
    copy /Y "%SYNC_DIR%\config\settings.json" "%CLAUDE_DIR%\settings.json" >nul 2>nul
    echo   [WARN] Copied, but API Key is still placeholder. Edit %CLAUDE_DIR%\settings.json
)
call :record_restored_item "settings"
goto :eof

:: ============================================================
:: Restore settings.local.json
:: ============================================================
:restore_settings_local
call :ask_restore "2. settings.local.json (local permissions^)"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring settings.local.json...
if not exist "%SYNC_DIR%\config\settings.local.json" (
    echo   (skipped: file not in agent-sync^)
    goto :eof
)
if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"
copy /Y "%SYNC_DIR%\config\settings.local.json" "%CLAUDE_DIR%\settings.local.json" >nul 2>nul
if "%APPLY_LOCAL%"=="true" (
    echo   [OK] Restored (with permissions via --apply-local-permissions^)
) else (
    echo   [OK] Restored; some permissions may need re-confirmation on new PC
)
call :record_restored_item "settings_local"
goto :eof

:: ============================================================
:: Restore CLAUDE.md
:: ============================================================
:restore_claude_md
call :ask_restore "3. CLAUDE.md (global instructions^)"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring CLAUDE.md...
if exist "%SYNC_DIR%\config\CLAUDE.md" (
    if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"
    copy /Y "%SYNC_DIR%\config\CLAUDE.md" "%CLAUDE_DIR%\CLAUDE.md" >nul 2>nul
    echo   [OK] Restored
    call :record_restored_item "claude_md"
) else (
    echo   (skipped: no CLAUDE.md^)
)
goto :eof

:: ============================================================
:: Restore skills
:: ============================================================
:restore_skills
call :ask_restore "4. Skills"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Skills...
if exist "%SYNC_DIR%\skills\" (
    set "has_skills=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\skills" 2^>nul') do set "has_skills=true"
    if "!has_skills!"=="true" (
        if not exist "%CLAUDE_DIR%\skills" mkdir "%CLAUDE_DIR%\skills"
        set "skill_count=0"
        for /f "delims=" %%D in ('dir /b /ad "%SYNC_DIR%\skills" 2^>nul') do (
            if exist "%CLAUDE_DIR%\skills\%%D" rmdir /s /q "%CLAUDE_DIR%\skills\%%D"
            xcopy /E /I /H /Y "%SYNC_DIR%\skills\%%D" "%CLAUDE_DIR%\skills\%%D" >nul 2>nul
            set /a skill_count+=1
        )
        echo   [OK] !skill_count! skills restored
        call :record_restored_item "skills"
    ) else (
        echo   (skipped: skills dir empty^)
    )
) else (
    echo   (skipped: no skills dir^)
)
goto :eof

:: ============================================================
:: Restore output-styles
:: ============================================================
:restore_output_styles
call :ask_restore "5. Output Styles"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Output Styles...
if exist "%SYNC_DIR%\output-styles\" (
    set "has_os=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\output-styles" 2^>nul') do set "has_os=true"
    if "!has_os!"=="true" (
        if not exist "%CLAUDE_DIR%\output-styles" mkdir "%CLAUDE_DIR%\output-styles"
        xcopy /E /I /H /Y "%SYNC_DIR%\output-styles\*" "%CLAUDE_DIR%\output-styles\" >nul 2>nul
        set "os_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\output-styles" 2^>nul') do set /a os_count+=1
        echo   [OK] !os_count! output styles restored
        call :record_restored_item "output_styles"
    ) else (
        echo   (skipped: output-styles dir empty^)
    )
) else (
    echo   (skipped: no output-styles dir^)
)
goto :eof

:: ============================================================
:: Restore agents
:: ============================================================
:restore_agents
call :ask_restore "6. Agents"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Agents...
if exist "%SYNC_DIR%\agents\" (
    set "has_agents=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\agents" 2^>nul') do set "has_agents=true"
    if "!has_agents!"=="true" (
        if not exist "%CLAUDE_DIR%\agents" mkdir "%CLAUDE_DIR%\agents"
        for /f "delims=" %%D in ('dir /b /ad "%SYNC_DIR%\agents" 2^>nul') do (
            if exist "%CLAUDE_DIR%\agents\%%D" rmdir /s /q "%CLAUDE_DIR%\agents\%%D"
            xcopy /E /I /H /Y "%SYNC_DIR%\agents\%%D" "%CLAUDE_DIR%\agents\%%D" >nul 2>nul
        )
        set "agent_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\agents" 2^>nul') do set /a agent_count+=1
        echo   [OK] !agent_count! agents restored
        call :record_restored_item "agents"
    ) else (
        echo   (skipped: agents dir empty^)
    )
) else (
    echo   (skipped: no agents dir^)
)
goto :eof

:: ============================================================
:: Restore commands
:: ============================================================
:restore_commands
call :ask_restore "7. Commands"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Commands...
if exist "%SYNC_DIR%\commands\" (
    set "has_cmds=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\commands" 2^>nul') do set "has_cmds=true"
    if "!has_cmds!"=="true" (
        if not exist "%CLAUDE_DIR%\commands" mkdir "%CLAUDE_DIR%\commands"
        for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\commands" 2^>nul') do (
            if exist "%CLAUDE_DIR%\commands\%%F" (
                if exist "%CLAUDE_DIR%\commands\%%F\" (rmdir /s /q "%CLAUDE_DIR%\commands\%%F") else (del /f /q "%CLAUDE_DIR%\commands\%%F" >nul 2>nul)
            )
            if exist "%SYNC_DIR%\commands\%%F\" (
                xcopy /E /I /H /Y "%SYNC_DIR%\commands\%%F" "%CLAUDE_DIR%\commands\%%F" >nul 2>nul
            ) else (
                copy /Y "%SYNC_DIR%\commands\%%F" "%CLAUDE_DIR%\commands\%%F" >nul 2>nul
            )
        )
        set "cmd_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\commands" 2^>nul') do set /a cmd_count+=1
        echo   [OK] !cmd_count! commands restored
        call :record_restored_item "commands"
    ) else (
        echo   (skipped: commands dir empty^)
    )
) else (
    echo   (skipped: no commands dir^)
)
goto :eof

:: ============================================================
:: Restore stacks
:: ============================================================
:restore_stacks
call :ask_restore "8. Stacks"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Stacks...
if exist "%SYNC_DIR%\stacks\" (
    set "has_stacks=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\stacks" 2^>nul') do set "has_stacks=true"
    if "!has_stacks!"=="true" (
        if not exist "%CLAUDE_DIR%\stacks" mkdir "%CLAUDE_DIR%\stacks"
        for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\stacks" 2^>nul') do (
            if exist "%SYNC_DIR%\stacks\%%F\" (
                xcopy /E /I /H /Y "%SYNC_DIR%\stacks\%%F" "%CLAUDE_DIR%\stacks\%%F" >nul 2>nul
            ) else (
                copy /Y "%SYNC_DIR%\stacks\%%F" "%CLAUDE_DIR%\stacks\%%F" >nul 2>nul
            )
        )
        echo   [OK] Stacks restored
        call :record_restored_item "stacks"
    ) else (
        echo   (skipped: stacks dir empty^)
    )
) else (
    echo   (skipped: no stacks dir^)
)
goto :eof

:: ============================================================
:: Restore bin scripts
:: ============================================================
:restore_bin
call :ask_restore "9. Bin scripts"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [RESTORE] Restoring Bin...
if exist "%SYNC_DIR%\bin\" (
    set "has_bin=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\bin" 2^>nul') do set "has_bin=true"
    if "!has_bin!"=="true" (
        if not exist "%CLAUDE_DIR%\bin" mkdir "%CLAUDE_DIR%\bin"
        xcopy /E /I /H /Y "%SYNC_DIR%\bin\*" "%CLAUDE_DIR%\bin\" >nul 2>nul
        set "bin_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\bin" 2^>nul') do set /a bin_count+=1
        echo   [OK] !bin_count! bin items restored
        call :record_restored_item "bin"
    ) else (
        echo   (skipped: bin dir empty^)
    )
) else (
    echo   (skipped: no bin dir^)
)
goto :eof

:: ============================================================
:: Show MCP plugin guide
:: ============================================================
:show_mcp_guide
call :ask_restore "10. Show MCP plugin reinstall guide (info only, no files changed^)"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [MCP] MCP Plugin Configuration...
if exist "%SYNC_DIR%\plugins\" if exist "%SYNC_DIR%\plugins\known_marketplaces.json" (
    echo   MCP plugins to reinstall:
    for /f "delims=" %%F in ('dir /b /s /a-d "%SYNC_DIR%\plugins\marketplaces" 2^>nul ^| findstr /i "\.mcp\.json$"') do (
        for %%D in ("%%~dpF\.") do (
            for %%P in ("%%~dpD\.") do (
                for %%G in ("%%~dpP\.") do (
                    echo     - %%~nxF (from %%~nxD / %%~nxG^)
                )
            )
        )
    )
    echo.
    echo   Install example:
    echo     claude mcp add context7 -- npx -y @upstash/context7-mcp
    echo     Or use the /mcp dialog in Claude Code
    call :record_restored_item "mcp_guide"
) else (
    echo   (skipped: no plugins config^)
)
goto :eof

:: ============================================================
:: Print finish message
:: ============================================================
:print_finish_message
echo.
echo ========================================
echo [DONE] Config restore complete
echo ========================================
if not "!BACKUP_DIR!"=="" (
    echo.
    echo   Backup location: !BACKUP_DIR!
    echo   Undo latest:     restore.bat --undo
    echo   Undo specific:   restore.bat --undo ^<backup_name^>
)
echo.
if not exist "%SYNC_DIR%\config\.env" (
    echo   1. Configure API Key, then re-run restore.bat to fill settings
    echo.
)
echo   2. Reinstall MCP plugins as needed (see guide above or README^)
echo   3. Run 'claude' to verify everything works
echo.
goto :eof

:: ============================================================
:: Main restore flow
:: ============================================================
:run_restore_flow
echo.
echo [CHECK] Checking prerequisites...
call :check_prerequisites true
call :load_env_if_present
call :backup_all_configs

echo.
echo ========================================
echo Starting restore (each item selectable; a=all, q=quit^)
echo Backup: !BACKUP_DIR!
echo Undo:   restore.bat --undo
echo ========================================

call :restore_settings
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_settings_local
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_claude_md
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_skills
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_output_styles
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_agents
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_commands
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_stacks
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :restore_bin
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)
call :show_mcp_guide
if !ERRORLEVEL! equ 2 (echo Restore cancelled. & exit /b 0)

call :print_finish_message
goto :eof
