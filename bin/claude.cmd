@echo off
setlocal

:: ===== Claude Code 自动重启包装器 =====
:: 闪退后自动重启，并保留 debug 日志

set DEBUG_FILE=%USERPROFILE%\.claude\debug\crash.log

:restart
echo [%date% %time%] Starting Claude Code...
echo [%date% %time%] Debug log: %DEBUG_FILE%
echo [%date% %time%] If crash happens, check: %DEBUG_FILE%
echo.

:: 启动 Claude，开启 API 级别 debug 日志
claude --debug api --debug-file "%DEBUG_FILE%" %*

:: 检查退出码
set EXIT_CODE=%ERRORLEVEL%
echo.
echo [%date% %time%] Claude exited with code: %EXIT_CODE%

:: 如果是非正常退出（非0），自动重启
if %EXIT_CODE% NEQ 0 (
    echo [%date% %time%] Claude crashed! Restarting in 3 seconds...
    timeout /t 3 /nobreak >nul
    goto restart
)

echo [%date% %time%] Claude exited normally.
endlocal
