@echo off
rem Leon's Academy: keeps D:\git\bulwark the same as GitHub's main, quietly (the scheduled task runs it),
rem then copies addon\Bulwark into the WoW AddOns folder so the game has the newest files.
rem A fast-forward pull only. Nothing is deleted. The log is D:\git\local\bulwark\bulwark-sync.log,
rem outside the repo, so a pull never touches it. The addon copy only adds and updates files.
rem In game, /reload picks up changed files. New files need a full restart of WoW.
setlocal
set ROOT=D:\git\bulwark
set LOGDIR=D:\git\local\bulwark
set LOG=%LOGDIR%\bulwark-sync.log
set ADDON=F:\World of Warcraft\_forever_\Interface\AddOns\Bulwark
if not exist "%LOGDIR%" mkdir "%LOGDIR%"
where git >nul 2>nul || (echo %date% %time% Git isn't on PATH>>"%LOG%" & exit /b 1)
if not exist "%ROOT%\.git" (echo %date% %time% %ROOT% is not a git repo. Run D:\git\local\bulwark\Update Bulwark from GitHub.bat once.>>"%LOG%" & exit /b 1)
git -C "%ROOT%" pull --ff-only -q origin main >>"%LOG%" 2>&1 || exit /b 1
echo %date% %time% pulled>>"%LOG%"

if not exist "%ROOT%\addon\Bulwark\Bulwark.toc" (echo %date% %time% addon\Bulwark not found in the repo, nothing copied>>"%LOG%" & exit /b 1)
if not exist "%ADDON%\.." (echo %date% %time% WoW AddOns folder not found, nothing copied>>"%LOG%" & exit /b 1)
robocopy "%ROOT%\addon\Bulwark" "%ADDON%" /E /NJH /NJS /NDL /NP /R:2 /W:5 >"%TEMP%\bulwark-copy.txt" 2>&1
set RC=%ERRORLEVEL%
if %RC% GEQ 8 (echo %date% %time% addon copy failed, robocopy code %RC%>>"%LOG%" & type "%TEMP%\bulwark-copy.txt">>"%LOG%" & exit /b 1)
if %RC% NEQ 0 echo %date% %time% addon files copied to WoW>>"%LOG%"
exit /b 0
