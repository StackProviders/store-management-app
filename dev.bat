@echo off
rem ============================================================================
rem  dev.bat - one double-click to develop the app.
rem
rem    1. Starts the backend (..\store-management, "pnpm run dev") in its own
rem       window, unless something already answers on port 3000. Next.js
rem       reloads the server by itself when its code changes.
rem    2. Opens Android Studio on this project: Logcat, Device Manager and the
rem       Flutter inspector (Run ^> Flutter Attach) are there.
rem    3. Runs the app on the emulator, booting it if needed, and hot reloads
rem       it every time a file under lib\ or assets\ is saved
rem       (tool\dev_run.dart). Keys: r reload, R restart, q quit.
rem
rem  Settings (set any of these before running, or edit the defaults below):
rem    DEV_AVD         emulator to use or boot      Pixel_8_Pro
rem    DEV_ENV         build settings               env\dev.emulator.json
rem    DEV_SERVER_DIR  backend checkout             ..\store-management
rem    DEV_STUDIO      0 to not open Android Studio
rem    DEV_DEVICE      run on this device id instead of an emulator
rem    DEV_VERBOSE     1 to show every Android log line, not just the app's
rem                    own output and errors (all of it: build\dev_run.log)
rem ============================================================================
setlocal EnableExtensions
chcp 65001 >nul
title My Store - dev
cd /d "%~dp0"

if not defined DEV_AVD set "DEV_AVD=Pixel_8_Pro"
if not defined DEV_ENV set "DEV_ENV=env\dev.emulator.json"

rem The backend sits beside this repo. From a worktree under .claude\worktrees
rem it is four folders up instead.
if not defined DEV_SERVER_DIR if exist "%~dp0..\store-management\package.json" set "DEV_SERVER_DIR=%~dp0..\store-management"
if not defined DEV_SERVER_DIR if exist "%~dp0..\..\..\..\store-management\package.json" set "DEV_SERVER_DIR=%~dp0..\..\..\..\store-management"
if defined DEV_SERVER_DIR for %%I in ("%DEV_SERVER_DIR%") do set "DEV_SERVER_DIR=%%~fI"

where flutter >nul 2>nul
if errorlevel 1 (
  echo [dev] Flutter is not on PATH.
  goto :fail
)
if not exist "%DEV_ENV%" (
  echo [dev] %DEV_ENV% is missing. Copy env\example.json to it and set API_BASE_URL;
  echo [dev] http://10.0.2.2:3000/api/mobile/v1 reaches this PC from the emulator.
  goto :fail
)

rem ---- 1. Server -------------------------------------------------------------
if not defined DEV_SERVER_DIR (
  echo [dev] No ..\store-management beside this repo: set DEV_SERVER_DIR. Going on without a server.
  goto :studio
)
netstat -ano | findstr /R /C:":3000 .*LISTENING" >nul
if not errorlevel 1 (
  echo [dev] A server already answers on port 3000; using it.
  goto :studio
)
where pnpm >nul 2>nul
if errorlevel 1 (
  echo [dev] pnpm is not on PATH. Install it with: npm install -g pnpm
  goto :fail
)
echo [dev] Starting the server in its own window: %DEV_SERVER_DIR%
start "store-management server" /D "%DEV_SERVER_DIR%" cmd /k pnpm run dev

rem ---- 2. Android Studio -----------------------------------------------------
:studio
if "%DEV_STUDIO%"=="0" goto :app
set "STUDIO=%ProgramFiles%\Android\Android Studio\bin\studio64.exe"
if not exist "%STUDIO%" set "STUDIO=%LOCALAPPDATA%\Programs\Android Studio\bin\studio64.exe"
if not exist "%STUDIO%" (
  echo [dev] Android Studio not found; skipping it.
  goto :app
)
tasklist /FI "IMAGENAME eq studio64.exe" 2>nul | find /I "studio64.exe" >nul
if not errorlevel 1 (
  echo [dev] Android Studio is already open.
  goto :app
)
echo [dev] Opening Android Studio on this project.
start "" "%STUDIO%" "%CD%"

rem ---- 3. The app, with hot reload on save -----------------------------------
:app
echo [dev] Tip: the app runs from this window. Use Android Studio for Logcat and
echo [dev]      the inspector; pressing Run there as well would start a second copy.
dart tool\dev_run.dart --avd "%DEV_AVD%" --env "%DEV_ENV%" --server-dir "%DEV_SERVER_DIR%" %*
if errorlevel 1 goto :fail
exit /b 0

:fail
echo.
echo [dev] Stopped with an error; see above.
pause
exit /b 1
