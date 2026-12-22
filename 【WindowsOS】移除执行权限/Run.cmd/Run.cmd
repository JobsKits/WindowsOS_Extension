@echo off
setlocal DisableDelayedExpansion
rem Standalone file execution ACL action. No target file is executed.
rem JOBS_SOURCE_LAYOUT_ROOT_V1: Resolve the source package or its flat release.
set "JOBS_LAYOUT_ENTRY=%~dp0"
if not exist "%JOBS_LAYOUT_ENTRY%Scripts\" if exist "%JOBS_LAYOUT_ENTRY%..\Extension.json" set "JOBS_LAYOUT_ENTRY=%~dp0..\"
set "JOBS_LAYOUT_TARGET=%JOBS_LAYOUT_ENTRY%Scripts\ChangeRunPermission.ps1"
if exist "%JOBS_LAYOUT_TARGET%\ChangeRunPermission.ps1" set "JOBS_LAYOUT_TARGET=%JOBS_LAYOUT_TARGET%\ChangeRunPermission.ps1"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%JOBS_LAYOUT_TARGET%" %*
set "jobsExitCode=%errorlevel%"
pause
exit /b %jobsExitCode%
