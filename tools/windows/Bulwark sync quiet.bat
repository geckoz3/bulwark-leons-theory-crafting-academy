@echo off
rem Leon's Academy: keeps D:\git\bulwark the same as GitHub's main, quietly (the scheduled task runs it),
rem then copies addon\Bulwark into the WoW AddOns folder so the game has the newest files.
rem First run: if D:\git\bulwark isn't a git repo, it's renamed to bulwark-old-snapshot and a fresh clone takes its place.
rem After that: a fast-forward pull. Nothing is deleted. What happened goes to D:\git\bulwark-sync.log.
rem The addon copy only adds and updates files; it never deletes any. Saved settings live in WTF and aren't touched.
rem In game, /reload picks up changed files. New files need a full restart of WoW.
setlocal
cd /d "%~dp0" || exit /b 1
set LOG=%~dp0bulwark-sync.log
set REPO=https://github.com/geckoz3/bulwark-leons-theory-crafting-academy.git
set ADDON=F:\World of Warcraft\_forever_\Interface\AddOns\Bulwark
where git >nul 2>nul || (echo %date% %time% Git isn't on PATH>>"%LOG%" & exit /b 1)
if exist "bulwark\.git" (
  git -C bulwark pull --ff-only -q origin main >>"%LOG%" 2>&1 || exit /b 1
  echo %date% %time% pulled>>"%LOG%"
  goto install
)
if exist "bulwark" (
  if exist "bulwark-old-snapshot" (echo %date% %time% bulwark isn't a repo and bulwark-old-snapshot exists: rename one>>"%LOG%" & exit /b 1)
  ren "bulwark" "bulwark-old-snapshot" || (echo %date% %time% couldn't rename bulwark>>"%LOG%" & exit /b 1)
)
git clone -q %REPO% bulwark >>"%LOG%" 2>&1 || exit /b 1
git -C bulwark config user.name "geckoz3"
git -C bulwark config user.email "geckoseven@gmail.com"
echo %date% %time% cloned>>"%LOG%"

:install
if not exist "bulwark\addon\Bulwark\Bulwark.toc" (echo %date% %time% addon\Bulwark not found in the repo, nothing copied>>"%LOG%" & exit /b 1)
if not exist "%ADDON%\.." (echo %date% %time% WoW AddOns folder not found, nothing copied>>"%LOG%" & exit /b 1)
robocopy "bulwark\addon\Bulwark" "%ADDON%" /E /NJH /NJS /NDL /NP /R:2 /W:5 >"%TEMP%\bulwark-copy.txt" 2>&1
set RC=%ERRORLEVEL%
if %RC% GEQ 8 (echo %date% %time% addon copy failed, robocopy code %RC%>>"%LOG%" & type "%TEMP%\bulwark-copy.txt">>"%LOG%" & exit /b 1)
if %RC% NEQ 0 echo %date% %time% addon files copied to WoW>>"%LOG%"
exit /b 0
