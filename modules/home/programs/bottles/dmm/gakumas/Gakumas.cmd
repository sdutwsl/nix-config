@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Launch Gakuen Idolmaster (gakumas) inside the DMM Bottle; DMM itself need not be running.
rem Preloads original CrackProof driver usrdrv017764.sys via SCM before invoking gakumas.exe.
set "DRIVER=C:\GakumasTools\usrdrv017764.sys"
set "LAUNCHER=C:\GakumasTools\GakumasDirectLauncher.cmd"
set "PREPARE_ONLY="
if /I "%~1"=="-PrepareOnly" set "PREPARE_ONLY=1"
if /I "%~1"=="--prepare-only" set "PREPARE_ONLY=1"
if not "%~1"=="" if not defined PREPARE_ONLY goto usage
if not "%~2"=="" goto usage
if not exist "%DRIVER%" (
  echo [ERROR] Original driver missing: %DRIVER%
  echo         Run: bottles-bootstrap extract-gakumas-driver
  exit /b 2
)
if not exist "%LAUNCHER%" (
  echo [ERROR] Game launcher missing: %LAUNCHER%
  exit /b 2
)
if not defined PREPARE_ONLY (
  echo [INFO] Direct launch using cached DMM parameters; DMM need not be open.
  call "%LAUNCHER%" --check
  if errorlevel 1 exit /b 4
)
set "WORK=%TEMP%\Gakumas-prepare-%RANDOM%-%RANDOM%"
mkdir "%WORK%" 2>nul
if errorlevel 1 exit /b 3
sc.exe query usrdrv017764 > "%WORK%\service.txt" 2>&1
set "QUERY_RC=%ERRORLEVEL%"
if "%QUERY_RC%"=="0" goto validate
if not "%QUERY_RC%"=="1060" (
  echo [ERROR] Cannot query driver service. Exit code: %QUERY_RC%
  goto failed
)
sc.exe create usrdrv017764 type= kernel start= demand binPath= %DRIVER%
if errorlevel 1 (
  echo [ERROR] Cannot create driver service.
  goto failed
)
:validate
rem Check the registry path; Wine sc.exe qc can return empty output.
reg.exe query HKLM\SYSTEM\CurrentControlSet\Services\usrdrv017764 /v ImagePath > "%WORK%\path.txt" 2>&1
if errorlevel 1 goto failed
set "IMAGE_PATH="
for /f "tokens=2,*" %%A in ('type "%WORK%\path.txt"') do if /I "%%A"=="REG_EXPAND_SZ" set "IMAGE_PATH=%%B"
for /f "tokens=2,*" %%A in ('type "%WORK%\path.txt"') do if /I "%%A"=="REG_SZ" set "IMAGE_PATH=%%B"
if /I not "%IMAGE_PATH%"=="%DRIVER%" (
  echo [ERROR] Service ImagePath differs. Service was NOT changed or deleted.
  goto failed
)
sc.exe query usrdrv017764 > "%WORK%\service.txt" 2>&1
if errorlevel 1 goto failed
findstr /R /C:"STATE *: *4 " "%WORK%\service.txt" >nul
if not errorlevel 1 goto ready
sc.exe start usrdrv017764
for /L %%N in (1,1,20) do (
  sc.exe query usrdrv017764 > "%WORK%\service.txt" 2>&1
  if not errorlevel 1 (
    findstr /R /C:"STATE *: *4 " "%WORK%\service.txt" >nul
    if not errorlevel 1 goto ready
  )
  ping.exe -n 2 127.0.0.1 >nul 2>&1
)
echo [ERROR] Driver did not reach RUNNING.
goto failed
:ready
echo [OK] Driver service path verified; service RUNNING.
rmdir /s /q "%WORK%"
if defined PREPARE_ONLY exit /b 0
call "%LAUNCHER%"
exit /b %ERRORLEVEL%
:failed
if exist "%WORK%\service.txt" type "%WORK%\service.txt"
rmdir /s /q "%WORK%"
exit /b 1
:usage
echo Usage: Gakumas.cmd [-PrepareOnly ^| --prepare-only]
exit /b 2
