@echo off
setlocal EnableExtensions EnableDelayedExpansion
rem Gakumas Direct Launcher (CMD edition)
rem Reads the latest DMM launch record from dll.log without storing tokens elsewhere.

set "LOG=%APPDATA%\dmmgameplayer5\logs\dll.log"
if /I "%~1"=="--help" goto help
if /I "%~1"=="--check" set "CHECK_ONLY=1"
if /I "%~1"=="--start" set "USE_START=1"

if not exist "%LOG%" (
  echo [ERROR] DMM launch log not found: %LOG%
  echo Open DMM and click launch on gakumas once to populate dll.log, then retry.
  exit /b 2
)

set "ENTRY="
for /f "usebackq delims=" %%L in (`findstr /L /C:"Execute of:: gakumas exe:" "%LOG%"`) do set "ENTRY=%%L"
if not defined ENTRY (
  echo [ERROR] No gakumas launch record was found in dll.log.
  echo Open DMM and click launch on gakumas once, then retry.
  exit /b 3
)

set "RECORD=!ENTRY:*Execute of:: gakumas exe: =!"
if "!RECORD!"=="!ENTRY!" goto invalid
set "RECORD=!RECORD: dir:=|!"
set "RECORD=!RECORD: arg:=|!"
set "RECORD=!RECORD: admin:=|!"
set "GAME_EXE="
set "GAME_DIR="
set "GAME_ARGS="
for /f "tokens=1,2,3 delims=|" %%A in ("!RECORD!") do (
  set "GAME_EXE=%%~A"
  set "GAME_DIR=%%~B"
  set "GAME_ARGS=%%~C"
)
if not defined GAME_EXE goto invalid
if not defined GAME_DIR goto invalid
if not defined GAME_ARGS goto invalid
set "GAME_EXE=!GAME_EXE:\\=\!"
set "GAME_DIR=!GAME_DIR:\\=\!"

for %%K in (viewer_id onetime_token open_id pf_access_token) do (
  if "!GAME_ARGS:/%%K=#!"=="!GAME_ARGS!" goto invalid
)
for %%F in ("!GAME_EXE!") do if /I not "%%~nxF"=="gakumas.exe" goto invalid
if not exist "!GAME_EXE!" (
  echo [ERROR] Game executable not found: !GAME_EXE!
  exit /b 4
)
if not exist "!GAME_DIR!\" (
  echo [ERROR] Game working directory not found: !GAME_DIR!
  exit /b 5
)

if defined CHECK_ONLY (
  echo [OK] Found DMM launch record and game executable.
  exit /b 0
)

if defined USE_START (
  start "" /D "!GAME_DIR!" "!GAME_EXE!" !GAME_ARGS!
  exit /b 0
)
pushd "!GAME_DIR!"
if errorlevel 1 exit /b 8
"!GAME_EXE!" !GAME_ARGS!
set "GAME_RC=!ERRORLEVEL!"
popd
exit /b !GAME_RC!

:invalid
echo [ERROR] The latest game launch entry has an unexpected format.
exit /b 7

:help
echo Usage: %~nx0 [--check ^| --start ^| --help]
exit /b 0
