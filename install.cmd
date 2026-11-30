@echo off
rem Installs the MCP SAP GUI server and adds it to your AI clients.
rem Options are passed on, for example:  install.cmd -AutoSave   or   install.cmd -Uninstall
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
set SAPMCP_EXIT=%ERRORLEVEL%
echo.
pause
exit /b %SAPMCP_EXIT%
