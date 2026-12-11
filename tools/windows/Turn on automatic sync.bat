@echo off
rem Leon's Academy: run once. Keeps D:\git\bulwark up to date with GitHub by itself.
rem Each sync also copies addon\Bulwark into your WoW AddOns folder (see Bulwark sync quiet.bat).
rem Makes a scheduled task, "Leon's Academy git sync", that runs "bulwark sync hidden.vbs" (no window) every 10 minutes
rem and when you log on, then syncs once now. To stop it: Task Scheduler, or
rem   schtasks /Delete /TN "Leon's Academy git sync" /F
setlocal
cd /d "%~dp0"
where git >nul 2>nul || (echo Git isn't on PATH. Install Git for Windows, then run this again. & pause & exit /b 1)
set TASK=Leon's Academy git sync
set RUN=wscript.exe \"%~dp0bulwark sync hidden.vbs\"
schtasks /Create /TN "%TASK%" /TR "%RUN%" /SC MINUTE /MO 10 /F >nul || (echo Couldn't create the scheduled task. & pause & exit /b 1)
echo Scheduled task "%TASK%" made: every 10 minutes.
echo Syncing now...
call "%~dp0Bulwark sync quiet.bat"
echo.
if exist "%~dp0bulwark\.git" (git -C "%~dp0bulwark" log --oneline -3) else (echo Something went wrong: see "%~dp0bulwark-sync.log".)
echo.
echo Done. D:\git\bulwark now follows GitHub's main by itself.
pause
