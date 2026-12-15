@echo off
setlocal
cd /d "%~dp0"

set "REPO_URL=https://github.com/enhancementx/enhancerewrite.git"
set "BRANCH=main"

where git >nul 2>nul
if errorlevel 1 (
	echo Git is not installed. Get it from https://git-scm.com/download/win
	pause
	exit /b 1
)

if not exist ".git" (
	git init
	git checkout -b %BRANCH%
)

git remote get-url origin >nul 2>nul
if errorlevel 1 (
	git remote add origin %REPO_URL%
) else (
	git remote set-url origin %REPO_URL%
)

git add -A

set "MSG="
set /p "MSG=Commit message (blank = update): "
if "%MSG%"=="" set "MSG=update"

git commit -m "%MSG%"

git push -u origin %BRANCH%
if errorlevel 1 (
	echo Push rejected, syncing with remote and retrying...
	git pull origin %BRANCH% --rebase --allow-unrelated-histories
	git push -u origin %BRANCH%
)

if errorlevel 1 (
	echo Upload failed. Check the messages above.
) else (
	echo Uploaded to %REPO_URL%
)
pause
