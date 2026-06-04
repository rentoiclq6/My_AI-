@echo off
setlocal enabledelayedexpansion

:: ============================================================
:: agent-sync -- restore.bat (Windows CMD 恢复脚本)
:: 从 agent-sync 目录还原 Claude Code 配置到新电脑
::
:: 用法:
::   restore.bat                          :: 交互主菜单
::   restore.bat --all                    :: 全部还原（先备份）
::   restore.bat --apply-local-permissions
::   restore.bat --undo                   :: 撤回最近一次还原
::   restore.bat --undo <备份目录名>       :: 撤回指定备份
::   restore.bat --undo-latest            :: 撤回最近一次还原
::   restore.bat --list-backups           :: 列出可撤回备份
::   restore.bat --help                   :: 显示帮助
::
:: 快捷键: Ctrl+C 可随时强制终止脚本
:: ============================================================

:: 确定脚本所在目录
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
:: 参数解析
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
    call :show_help_text
    exit /b 0
)
if /i "%~1"=="-h" (
    call :show_help_text
    exit /b 0
)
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
echo    蕾姆恢复助手 -- Claude Code 配置还原
echo    提示: 运行中按 Ctrl+C 可随时强制终止
echo ========================================
echo.

:: ============================================================
:: 主调度循环
:: ============================================================
:main_loop
if "%SKIP_MENU%"=="false" (
    call :show_main_menu
    if "!ACTION!"=="exit" exit /b 0
)

if "%ACTION%"=="list-backups" (
    call :list_backups
    echo.
    call :ask_yes_no "返回主菜单?" true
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
        set /p "UNDO_TARGET=输入要撤回的备份目录名（直接回车=最近一次）: "
    )
    call :perform_undo
    exit /b 0
)

if "%ACTION%"=="restore" (
    call :run_restore_flow
    exit /b 0
)

echo 未知操作: %ACTION%
exit /b 1

:: ============================================================
:: 显示帮助文本
:: ============================================================
:show_help_text
echo 用法: restore.bat [选项]
echo.
echo 交互模式（无参数）:
echo   主菜单 - 逐项还原 / 全部还原 / 撤回还原 / 查看备份 / 退出
echo.
echo 选项:
echo   --all, -a                   全部还原（还原前自动备份，不逐项询问）
echo   --apply-local-permissions   还原 settings.local.json 时直接应用权限
echo   --undo, -u [备份名]         从 .restore-backups 撤回至还原前状态
echo   --undo-latest               撤回最近一次还原
echo   --list-backups              列出所有可撤回备份
echo   --help, -h                  显示此帮助
echo.
echo 逐项还原时的快捷键:
echo   y / 回车 = 是    n = 否    a = 此后全部还原    q = 退出
echo   Ctrl+C = 强制终止脚本
echo.
echo 说明:
echo   每次执行还原前，会将当前配置备份到
echo   agent-sync\.restore-backups\[时间戳]\, 可用 --undo 随时撤回。
goto :eof

:: ============================================================
:: 显示主菜单
:: ============================================================
:show_main_menu
:show_main_menu_retry
echo.
echo ================================
echo 请选择操作:
echo   1) 逐项选择还原（还原前自动备份）
echo   2) 全部还原（还原前自动备份）
echo   3) 撤回最近一次还原（从备份恢复）
echo   4) 查看可撤回的备份列表
echo   5) 退出
echo ================================
echo.
set /p "choice=请输入选项数字 [1-5]: "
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
    echo 已退出。
    set "ACTION=exit"
    exit /b 0
)
if /i "!choice!"=="q" (
    echo 已退出。
    set "ACTION=exit"
    exit /b 0
)
echo 无效选项，请重新选择。
goto :show_main_menu_retry

:: ============================================================
:: 工具函数: ask_restore（y/n/a/q）
:: ============================================================
:ask_restore
if "%RESTORE_ALL%"=="true" exit /b 0
if "%AUTO_YES_AFTER_A%"=="true" exit /b 0
:ask_restore_loop
echo.
set /p "ans=%~1 -- 是否还原? [y=是 / n=否 / a=全部 / q=退出, Ctrl+C终止] : "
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
    echo 已取消还原（本次未修改配置）。
    exit /b 2
)
echo 请输入 y / n / a / q，或直接回车（=是）。
goto :ask_restore_loop

:: ============================================================
:: 工具函数: ask_yes_no（带默认值）
:: ============================================================
:ask_yes_no
set "default_yes=%~2"
:ask_yn_loop
if "%default_yes%"=="true" (
    set /p "ans=%~1 [Y/n, Ctrl+C终止] : "
) else (
    set /p "ans=%~1 [y/N, Ctrl+C终止] : "
)
if /i "!ans!"=="y" exit /b 0
if /i "!ans!"=="yes" exit /b 0
if /i "!ans!"=="n" exit /b 1
if /i "!ans!"=="no" exit /b 1
if "!ans!"=="" (
    if "%default_yes%"=="true" (exit /b 0) else (exit /b 1)
)
echo 请输入 y 或 n。
goto :ask_yn_loop

:: ============================================================
:: 工具函数: 备份单文件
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
:: 工具函数: 备份目录（仅当非空时）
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
        echo     [OK] %~3 （!item_count! 项）
        exit /b 0
    )
)
exit /b 1

:: ============================================================
:: 生成时间戳（YYYYMMDD-HHMMSS 格式）
:: ============================================================
:get_timestamp
for /f "usebackq delims=" %%T in (`powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd-HHmmss'"`) do set "TIMESTAMP=%%T"
goto :eof

:: ============================================================
:: 还原前备份当前配置
:: ============================================================
:backup_all_configs
call :get_timestamp
set "BACKUP_DIR=%BACKUP_ROOT%\!TIMESTAMP!"
if not exist "%BACKUP_DIR%\config" mkdir "%BACKUP_DIR%\config"

echo.
echo [备份中] 正在备份当前配置到:
echo          !BACKUP_DIR!
echo ----------------------------------------

call :_backup_file "%CLAUDE_DIR%\settings.json" "%BACKUP_DIR%\config" || echo     （跳过: settings.json 不存在）
call :_backup_file "%CLAUDE_DIR%\settings.local.json" "%BACKUP_DIR%\config" || echo     （跳过: settings.local.json 不存在）
call :_backup_file "%CLAUDE_DIR%\CLAUDE.md" "%BACKUP_DIR%\config" || echo     （跳过: CLAUDE.md 不存在）
call :_backup_dir "%CLAUDE_DIR%\skills" "%BACKUP_DIR%\skills" "skills" || echo     （跳过: skills 目录为空或不存在）
call :_backup_dir "%CLAUDE_DIR%\output-styles" "%BACKUP_DIR%\output-styles" "output-styles" || echo     （跳过: output-styles 目录为空或不存在）
call :_backup_dir "%CLAUDE_DIR%\agents" "%BACKUP_DIR%\agents" "agents" || echo     （跳过: agents 目录为空或不存在）
call :_backup_dir "%CLAUDE_DIR%\commands" "%BACKUP_DIR%\commands" "commands" || echo     （跳过: commands 目录为空或不存在）
call :_backup_dir "%CLAUDE_DIR%\stacks" "%BACKUP_DIR%\stacks" "stacks" || echo     （跳过: stacks 目录为空或不存在）
call :_backup_dir "%CLAUDE_DIR%\bin" "%BACKUP_DIR%\bin" "bin" || echo     （跳过: bin 目录为空或不存在）

:: 生成 ISO 时间戳
for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "Get-Date -Format 'yyyy-MM-ddTHH:mm:sszzz'"`) do set "ISO_TS=%%I"

:: 写入 manifest.json
(
echo {
echo   "created_at": "!ISO_TS!",
echo   "backup_dir": "!BACKUP_DIR!",
echo   "claude_dir": "!CLAUDE_DIR!",
echo   "sync_dir": "!SYNC_DIR!",
echo   "restored_items": []
echo }
) > "%BACKUP_DIR%\manifest.json"

:: 记录 latest 指针（兼容无符号链接环境）
if not exist "%BACKUP_ROOT%" mkdir "%BACKUP_ROOT%"
echo !TIMESTAMP! > "%BACKUP_ROOT%\latest.txt"

echo ----------------------------------------
echo   [OK] 备份完成: !BACKUP_DIR!
goto :eof

:: ============================================================
:: 记录本次还原的项到 manifest
:: ============================================================
:record_restored_item
if "!BACKUP_DIR!"=="" goto :eof
if not exist "!BACKUP_DIR!\manifest.json" goto :eof

:: 优先用 PowerShell 写入 JSON
powershell -NoProfile -Command "$p='!BACKUP_DIR!\manifest.json'; $i='%~1'; $m=Get-Content $p -Raw | ConvertFrom-Json; if ($m.restored_items -notcontains $i) { $m.restored_items += $i; $m | ConvertTo-Json -Depth 5 | Set-Content $p -Encoding UTF8 }" 2>nul
if %ERRORLEVEL% equ 0 goto :eof

:: 降级: 简单日志文件
echo "%~1" >> "%BACKUP_DIR%\restored_items.log" 2>nul
goto :eof

:: ============================================================
:: 列出可撤回备份
:: ============================================================
:list_backups
echo.
echo [备份列表] 可撤回的备份:
echo           %BACKUP_ROOT%
echo ----------------------------------------

if not exist "%BACKUP_ROOT%" (
    echo   （暂无备份）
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
    if "%%D"=="!latest_ts!" set "marker=  <-- 最近一次"
    echo   [!found!] %%D!marker!
    powershell -NoProfile -Command "$m=Get-Content '%BACKUP_ROOT%\%%D\manifest.json' -Raw | ConvertFrom-Json; Write-Host ('      创建时间: ' + $m.created_at); $items=$m.restored_items; if ($items) { Write-Host ('      已还原项: ' + ($items -join ', ')) } else { Write-Host '      已还原项: （未记录 / 仅备份）'}" 2>nul
)
if !found! equ 0 echo   （暂无有效备份）
echo ----------------------------------------
goto :eof

:: ============================================================
:: 解析撤回目标目录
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
    echo   [错误] 找不到备份: !target!
    exit /b 1
)

:: 尝试 latest.txt
if exist "%BACKUP_ROOT%\latest.txt" (
    for /f "usebackq delims=" %%L in ("%BACKUP_ROOT%\latest.txt") do set "ts=%%L"
    if exist "%BACKUP_ROOT%\!ts!\" (
        echo %BACKUP_ROOT%\!ts!
        exit /b 0
    )
)

:: 降级: 最新目录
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

echo   [错误] 没有可撤回的备份。请先执行一次还原以生成备份。
exit /b 1

:: ============================================================
:: 执行撤回（从备份恢复）
:: ============================================================
:perform_undo
call :resolve_undo_dir "%UNDO_TARGET%"
if %ERRORLEVEL% neq 0 exit /b 1
set "UNDO_RESOLVED=%UNDO_RESOLVED%"

echo.
echo [撤回] 撤回还原操作
echo   来源备份: %UNDO_RESOLVED%
echo   目标目录: %CLAUDE_DIR%
echo.

call :ask_yes_no "确认将上述备份写回 .claude？（会覆盖当前对应文件）" false
if !ERRORLEVEL! neq 0 (
    echo 已取消撤回。
    exit /b 0
)

if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"

echo.
echo 正在恢复...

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
echo [OK] 已撤回至备份状态: !undo_name!
echo      再次撤回: restore.bat --undo !undo_name!
echo ========================================
goto :eof

:: ============================================================
:: 前置条件检查
:: ============================================================
:check_prerequisites
set "strict=%~1"
if "%strict%"=="true" (
    where claude >nul 2>nul
    if !ERRORLEVEL! equ 0 (
        for /f "delims=" %%W in ('where claude 2^>nul') do set "claude_path=%%W"
        echo   [OK] Claude 已安装: !claude_path!
    ) else (
        echo   [警告] 未检测到 claude 命令
        echo          请先安装: npm install -g @anthropic-ai/claude-code
        set "HAS_ERROR=true"
    )

    if not exist "%SYNC_DIR%\config\settings.json" (
        echo   [警告] 缺少必要文件: %SYNC_DIR%\config\settings.json
        set "HAS_ERROR=true"
    )
    if not exist "%SYNC_DIR%\config\.env.example" (
        echo   [警告] 缺少必要文件: %SYNC_DIR%\config\.env.example
        set "HAS_ERROR=true"
    )
)

if "%HAS_ERROR%"=="true" (
    echo [错误] 前置检查失败，请修复后重试。
    exit /b 1
)
echo   [OK] 检查通过
goto :eof

:: ============================================================
:: 加载 .env 环境变量
:: ============================================================
:load_env_if_present
echo.
echo [环境变量] 正在加载...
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
    echo   [OK] .env 已加载
) else (
    echo   [警告] 未找到 .env（settings 中的 API Key 可能仍为占位符）
    echo          请复制: copy "%SYNC_DIR%\config\.env.example" "%SYNC_DIR%\config\.env"
)
goto :eof

:: ============================================================
:: 还原 settings.json
:: ============================================================
:restore_settings
call :ask_restore "1. settings.json（API 与模型配置）"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 settings.json...
if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"

if exist "%SYNC_DIR%\config\.env" (
    if defined ANTHROPIC_AUTH_TOKEN (
        set "AUTH_TOKEN=!ANTHROPIC_AUTH_TOKEN!"
    ) else (
        set "AUTH_TOKEN=__PLACEHOLDER__REPLACE_ME__"
    )
    powershell -NoProfile -Command "(Get-Content '%SYNC_DIR%\config\settings.json' -Raw -Encoding UTF8) -replace '__PLACEHOLDER__REPLACE_ME__', '!AUTH_TOKEN!' | Set-Content '%CLAUDE_DIR%\settings.json' -Encoding UTF8 -NoNewline" 2>nul
    if !ERRORLEVEL! equ 0 (
        echo   [OK] 已还原（API Key 已从 .env 填入）
    ) else (
        echo   [警告] PowerShell 替换失败，已复制原始文件
        copy /Y "%SYNC_DIR%\config\settings.json" "%CLAUDE_DIR%\settings.json" >nul 2>nul
        echo   [警告] API Key 仍为占位符，请手动编辑 %CLAUDE_DIR%\settings.json
    )
) else (
    copy /Y "%SYNC_DIR%\config\settings.json" "%CLAUDE_DIR%\settings.json" >nul 2>nul
    echo   [警告] 已复制，但 API Key 仍为占位符，请编辑 %CLAUDE_DIR%\settings.json
)
call :record_restored_item "settings"
goto :eof

:: ============================================================
:: 还原 settings.local.json
:: ============================================================
:restore_settings_local
call :ask_restore "2. settings.local.json（本地权限）"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 settings.local.json...
if not exist "%SYNC_DIR%\config\settings.local.json" (
    echo   （跳过: agent-sync 中无此文件）
    goto :eof
)
if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"
copy /Y "%SYNC_DIR%\config\settings.local.json" "%CLAUDE_DIR%\settings.local.json" >nul 2>nul
if "%APPLY_LOCAL%"=="true" (
    echo   [OK] 已还原（--apply-local-permissions：含权限列表）
) else (
    echo   [OK] 已还原；新电脑上部分权限可能仍需在对话框中重新确认
)
call :record_restored_item "settings_local"
goto :eof

:: ============================================================
:: 还原 CLAUDE.md
:: ============================================================
:restore_claude_md
call :ask_restore "3. CLAUDE.md（全局指令）"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 CLAUDE.md...
if exist "%SYNC_DIR%\config\CLAUDE.md" (
    if not exist "%CLAUDE_DIR%" mkdir "%CLAUDE_DIR%"
    copy /Y "%SYNC_DIR%\config\CLAUDE.md" "%CLAUDE_DIR%\CLAUDE.md" >nul 2>nul
    echo   [OK] 已还原
    call :record_restored_item "claude_md"
) else (
    echo   （跳过: 无 CLAUDE.md）
)
goto :eof

:: ============================================================
:: 还原 Skills
:: ============================================================
:restore_skills
call :ask_restore "4. Skills"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Skills...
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
        echo   [OK] !skill_count! 个 Skills 已还原
        call :record_restored_item "skills"
    ) else (
        echo   （跳过: skills 目录为空）
    )
) else (
    echo   （跳过: 无 skills 目录）
)
goto :eof

:: ============================================================
:: 还原 Output Styles
:: ============================================================
:restore_output_styles
call :ask_restore "5. Output Styles"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Output Styles...
if exist "%SYNC_DIR%\output-styles\" (
    set "has_os=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\output-styles" 2^>nul') do set "has_os=true"
    if "!has_os!"=="true" (
        if not exist "%CLAUDE_DIR%\output-styles" mkdir "%CLAUDE_DIR%\output-styles"
        xcopy /E /I /H /Y "%SYNC_DIR%\output-styles\*" "%CLAUDE_DIR%\output-styles\" >nul 2>nul
        set "os_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\output-styles" 2^>nul') do set /a os_count+=1
        echo   [OK] !os_count! 个 Output Styles 已还原
        call :record_restored_item "output_styles"
    ) else (
        echo   （跳过: output-styles 目录为空）
    )
) else (
    echo   （跳过: 无 output-styles 目录）
)
goto :eof

:: ============================================================
:: 还原 Agents
:: ============================================================
:restore_agents
call :ask_restore "6. Agents"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Agents...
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
        echo   [OK] !agent_count! 个 Agents 已还原
        call :record_restored_item "agents"
    ) else (
        echo   （跳过: agents 目录为空）
    )
) else (
    echo   （跳过: 无 agents 目录）
)
goto :eof

:: ============================================================
:: 还原 Commands
:: ============================================================
:restore_commands
call :ask_restore "7. Commands"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Commands...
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
        echo   [OK] !cmd_count! 个 Commands 已还原
        call :record_restored_item "commands"
    ) else (
        echo   （跳过: commands 目录为空）
    )
) else (
    echo   （跳过: 无 commands 目录）
)
goto :eof

:: ============================================================
:: 还原 Stacks
:: ============================================================
:restore_stacks
call :ask_restore "8. Stacks"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Stacks...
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
        echo   [OK] Stacks 已还原
        call :record_restored_item "stacks"
    ) else (
        echo   （跳过: stacks 目录为空）
    )
) else (
    echo   （跳过: 无 stacks 目录）
)
goto :eof

:: ============================================================
:: 还原 Bin 脚本
:: ============================================================
:restore_bin
call :ask_restore "9. Bin 脚本"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [还原] 正在还原 Bin...
if exist "%SYNC_DIR%\bin\" (
    set "has_bin=false"
    for /f "delims=" %%F in ('dir /b /a "%SYNC_DIR%\bin" 2^>nul') do set "has_bin=true"
    if "!has_bin!"=="true" (
        if not exist "%CLAUDE_DIR%\bin" mkdir "%CLAUDE_DIR%\bin"
        xcopy /E /I /H /Y "%SYNC_DIR%\bin\*" "%CLAUDE_DIR%\bin\" >nul 2>nul
        set "bin_count=0"
        for /f "delims=" %%F in ('dir /b "%CLAUDE_DIR%\bin" 2^>nul') do set /a bin_count+=1
        echo   [OK] !bin_count! 个 Bin 项已还原
        call :record_restored_item "bin"
    ) else (
        echo   （跳过: bin 目录为空）
    )
) else (
    echo   （跳过: 无 bin 目录）
)
goto :eof

:: ============================================================
:: 显示 MCP 插件重装指引
:: ============================================================
:show_mcp_guide
call :ask_restore "10. 显示 MCP 插件重装指引（仅提示，不修改文件）"
if !ERRORLEVEL! equ 2 exit /b 2
if !ERRORLEVEL! neq 0 goto :eof

echo.
echo [MCP] MCP 插件配置...
if exist "%SYNC_DIR%\plugins\" if exist "%SYNC_DIR%\plugins\known_marketplaces.json" (
    echo   需要重新安装的 MCP 插件:
    for /f "delims=" %%F in ('dir /b /s /a-d "%SYNC_DIR%\plugins\marketplaces" 2^>nul ^| findstr /i "\.mcp\.json$"') do (
        for %%D in ("%%~dpF\.") do (
            for %%P in ("%%~dpD\.") do (
                for %%G in ("%%~dpP\.") do (
                    echo     - %%~nxF （来自 %%~nxD / %%~nxG）
                )
            )
        )
    )
    echo.
    echo   安装示例:
    echo     claude mcp add context7 -- npx -y @upstash/context7-mcp
    echo     或通过 /mcp 对话框添加
    call :record_restored_item "mcp_guide"
) else (
    echo   （跳过: 无 plugins 配置）
)
goto :eof

:: ============================================================
:: 打印结束消息
:: ============================================================
:print_finish_message
echo.
echo ========================================
echo [完成] 配置还原流程结束
echo ========================================
if not "!BACKUP_DIR!"=="" (
    echo.
    echo   本次备份: !BACKUP_DIR!
    echo   撤回最近: restore.bat --undo
    echo   撤回指定: restore.bat --undo ^<备份目录名^>
)
echo.
if not exist "%SYNC_DIR%\config\.env" (
    echo   1. 配置 API Key 后重新运行 restore.bat 以填入 settings
    echo.
)
echo   2. 按需重装 MCP（见上方指引或 README）
echo   3. 运行 claude 验证
echo.
goto :eof

:: ============================================================
:: 主还原流程
:: ============================================================
:run_restore_flow
echo.
echo [检查] 正在检查前置条件...
call :check_prerequisites true
call :load_env_if_present
call :backup_all_configs

echo.
echo ========================================
echo 开始还原（每项可单独选择；输入 a=全部，q=退出）
echo 备份位置: !BACKUP_DIR!
echo 撤回命令: restore.bat --undo
echo ========================================

call :restore_settings
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_settings_local
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_claude_md
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_skills
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_output_styles
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_agents
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_commands
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_stacks
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :restore_bin
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)
call :show_mcp_guide
if !ERRORLEVEL! equ 2 (echo 已取消还原。 & exit /b 0)

call :print_finish_message
goto :eof
