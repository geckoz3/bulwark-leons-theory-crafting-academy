@echo off
rem Leon's Academy: keeps D:\git\bulwark the same as GitHub's main, quietly (the scheduled task runs it).
rem First run: if D:\git\bulwark isn't a git repo, it's renamed to bulwark-old-snapshot and a fresh clone takes its place.
rem After that: a fast-forward pull. Nothing is deleted. What happened goes to D:\git\bulwark-sync.log.
setlocal
cd /d "%~dp0" || exit /b 1
set LOG=%~dp0bulwark-sync.log
set REPO=https://github.com/geckoz3/bulwark-leons-theory-crafting-academy.git
where git >nul 2>nul || (echo %date% %time% Git isn't on PATH>>"%LOG%" & exit /b 1)
if exist "bulwark\.git" (
  git -C bulwark pull --ff-only -q origin main >>"%LOG%" 2>&1 && echo %date% %time% pulled>>"%LOG%"
  exit /b 0
)
if exist "bulwark" (
  if exist "bulwark-old-snapshot" (echo %date% %time% bulwark isn't a repo and bulwark-old-snapshot exists: rename one>>"%LOG%" & exit /b 1)
  ren "bulwark" "bulwark-old-snapshot" || (echo %date% %time% couldn't rename bulwark>>"%LOG%" & exit /b 1)
)
git clone -q %REPO% bulwark >>"%LOG%" 2>&1 || exit /b 1
git -C bulwark config user.name "geckoz3"
git -C bulwark config user.email "geckoseven@gmail.com"
echo %date% %time% cloned>>"%LOG%"
