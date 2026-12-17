@echo off
setlocal
pushd "%~dp0..\.." || exit /b 1
where godot >nul 2>nul || (
    echo Godot 4.6.2 is required on PATH.
    pause
    popd
    exit /b 1
)
set "verify="
if /I "%~1"=="check" set "verify=check"
choice /C 123456 /M "Player"
set "player=%errorlevel%"
choice /C 12345 /M "Session P01-P05"
set "task=%errorlevel%"
choice /C 12 /M "Round"
set "round=%errorlevel%"
if not defined TEMP exit /b 1
set "APPDATA=%TEMP%\FortressPlaytests\%RANDOM%-%RANDOM%-%RANDOM%"
if exist "%APPDATA%" exit /b 1
mkdir "%APPDATA%" || exit /b 1
set "LOCALAPPDATA=%APPDATA%"
echo %APPDATA%
git rev-parse --short HEAD 2>nul
call godot --path . --script tests/playtest/run.gd -- %player% P0%task% %round% %verify%
set "result=%errorlevel%"
popd
if not "%result%"=="0" echo Failed with code %result%.
if not defined verify pause
exit /b %result%
