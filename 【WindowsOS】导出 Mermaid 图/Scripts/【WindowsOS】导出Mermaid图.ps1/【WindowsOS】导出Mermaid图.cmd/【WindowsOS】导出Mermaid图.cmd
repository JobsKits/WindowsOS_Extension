@echo off
setlocal DisableDelayedExpansion
set "entry=%~dpn0.ps1"
if exist "%~dp0..\%~nx0\%~nx0" set "entry=%~dp0..\%~n0.ps1"
if not exist "%entry%" (
    echo Missing launcher: "%entry%" 1>&2
    exit /b 2
)
set "shell=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "shell=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
"%shell%" -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%entry%" %*
set "jobs_exit=%errorlevel%"
if not "%jobs_exit%"=="0" (
    "%shell%" -NoLogo -NoProfile -NonInteractive -Command "$n=$env:jobs_exit; $color=if($n -eq '0'){'Green'}else{'Red'}; if([Console]::IsOutputRedirected -or (Test-Path Env:NO_COLOR) -or $env:PLAIN_OUTPUT -eq '1' -or $env:TERM -eq 'dumb'){Write-Host ('Exit code: '+$n+'')}else{Write-Host 'Exit code: ' -NoNewline; Write-Host $n -ForegroundColor $color}" 1>&2 || echo Exit code: %jobs_exit% 1>&2
)
if "%~1"=="" pause
exit /b %jobs_exit%
