@echo off
rem FixFSRVI: install. Extra arguments go to install.ps1 (for example -Target "D:\Larp\bin" or -Force).
rem (A PowerShell 7 parent leaves its module path behind, which Windows PowerShell 5.1 cannot use.)
set "PSModulePath="
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
echo.
pause
