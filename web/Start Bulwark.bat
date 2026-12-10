@echo off
title Bulwark
cd /d "%~dp0"
set PORT=8765
set PY=
where py >nul 2>nul && set PY=py -3
if not defined PY where python >nul 2>nul && set PY=python
if not defined PY goto nopy
if not exist "lib.wasm" if exist "%USERPROFILE%\Downloads\Bulwark-offline\Bulwark\lib.wasm" (
  echo   Copying the sim engine from your old Bulwark-offline folder...
  copy /y "%USERPROFILE%\Downloads\Bulwark-offline\Bulwark\lib.wasm" "lib.wasm" >nul
)
if not exist "lib.wasm" echo   Note: lib.wasm is missing, so the Sims tab won't run. See README.md.
echo.
echo   Bulwark is running at http://localhost:%PORT%/
echo   Leave this window open while you use it. Close it to stop Bulwark.
echo.
start "" /b cmd /c "timeout /t 2 >nul & start "" http://localhost:%PORT%/"
%PY% serve.py
echo.
echo   The server stopped. If the port was busy, close the other Bulwark window and try again.
pause
goto :eof
:nopy
echo.
echo   Python was not found on this PC.
echo   Install it from https://www.python.org/downloads/ and tick "Add python.exe to PATH",
echo   then double-click Start Bulwark.bat again.
echo.
pause
