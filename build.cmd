@echo off
setlocal
cd /d "%~dp0" || exit /b 1

rem From Codex, run this script with Full access to build outside the sandbox.
set "FBC=%~1"
if not defined FBC (
  set "FBC=%~dp0..\FreeBASIC-1.10.1-win64\fbc.exe"
  if not exist "%~dp0..\FreeBASIC-1.10.1-win64\fbc.exe" (
    where fbc.exe >nul 2>nul
    if errorlevel 1 (
      echo Install FreeBASIC 1.10.1 for Windows, then run:
      echo build.cmd "C:\path\to\FreeBASIC\fbc.exe"
      exit /b 1
    )
    set "FBC=fbc.exe"
  )
)

"%FBC%" -w all -s gui BibelLeser.bas -x BibelLeser.exe
if errorlevel 1 exit /b 1
echo Built BibelLeser.exe. Keep the bibles folder beside it.
