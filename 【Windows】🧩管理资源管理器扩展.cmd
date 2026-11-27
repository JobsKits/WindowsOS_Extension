@echo off
setlocal DisableDelayedExpansion
rem Resolve the paired VBS from this file, regardless of the working directory.
set "JOBS_LAYOUT_TARGET=%~dpn0.vbs"
if exist "%JOBS_LAYOUT_TARGET%\" set "JOBS_LAYOUT_TARGET=%JOBS_LAYOUT_TARGET%\%~n0.vbs"
if not exist "%JOBS_LAYOUT_TARGET%" goto missing_launcher
if exist "%JOBS_LAYOUT_TARGET%\" goto missing_launcher
"%SystemRoot%\System32\wscript.exe" //nologo "%JOBS_LAYOUT_TARGET%" %*
exit /b %errorlevel%

:missing_launcher
>&2 echo The paired VBS launcher is missing. Copy the complete package.
exit /b 1
