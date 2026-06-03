@echo off
setlocal

:: ===== 查看 Claude Code 最新 debug 日志 =====
:: 用法: show-log      查看最新日志
::        show-log api 只看 API 相关
::        show-log err 只看错误

set DEBUG_DIR=%USERPROFILE%\.claude\debug

:: 找最新日志文件
for /f "tokens=*" %%f in ('dir /b /o-d "%DEBUG_DIR%\*.txt" 2^>nul') do (
    set LATEST=%DEBUG_DIR%\%%f
    goto found
)

echo No debug logs found in %DEBUG_DIR%
exit /b 1

:found
echo === Latest debug log: %LATEST% ===
echo.

if /i "%1"=="api" (
    type "%LATEST%" | findstr /i "API REQUEST\|API.*error\|SyntaxError\|stream\|非\|JSON"
) else if /i "%1"=="err" (
    type "%LATEST%" | findstr /i "ERROR\|Error\|SyntaxError\|fail\|crash\|非"
) else if /i "%1"=="tail" (
    powershell -Command "Get-Content '%LATEST%' -Tail 30"
) else (
    type "%LATEST%"
)

endlocal
