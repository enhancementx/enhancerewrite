@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0" || goto :fail

title EnhanceRewrite GitHub Upload
set "REPO_URL=https://github.com/enhancementx/enhancerewrite.git"
set "BRANCH=main"

echo ========================================
echo EnhanceRewrite - Upload Everything
echo ========================================
echo Project folder: %CD%
echo Target: %REPO_URL%
echo Branch: %BRANCH%
echo.

where git >nul 2>nul
if errorlevel 1 (
    echo [ERROR] Git is not installed or is not in PATH.
    echo Install Git for Windows from https://git-scm.com/download/win
    goto :fail
)

git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 (
    echo Initializing Git repository...
    git init
    if errorlevel 1 goto :gitfail
)

git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin "%REPO_URL%"
) else (
    git remote set-url origin "%REPO_URL%"
)
if errorlevel 1 goto :gitfail

rem Clear an unfinished operation left by an earlier upload attempt.
rem These commands do nothing when no merge or rebase is in progress.
git rebase --abort >nul 2>nul
git merge --abort >nul 2>nul

echo.
echo Staging all project changes...
git add -A
if errorlevel 1 goto :gitfail

set "MSG="
set /p "MSG=Commit message (blank = update): "
if not defined MSG set "MSG=update"

git diff --cached --quiet
if errorlevel 1 (
    echo.
    echo Creating commit...
    git commit -m "%MSG%"
    if errorlevel 1 goto :gitfail
) else (
    echo No new changes to commit. Continuing with upload.
)

rem Read the exact current remote SHA. This lets the push replace the remote
rem branch only if nobody changed it after this check.
set "REMOTE_INFO=%TEMP%\enhancerewrite_remote_%RANDOM%_%RANDOM%.txt"
set "REMOTE_SHA="

echo.
echo Checking GitHub main branch...
git ls-remote --heads origin %BRANCH% > "%REMOTE_INFO%"
if errorlevel 1 (
    if exist "%REMOTE_INFO%" del "%REMOTE_INFO%" >nul 2>nul
    echo [ERROR] Could not read the remote branch. Check internet access and GitHub login.
    goto :fail
)

for /f "usebackq tokens=1" %%H in ("%REMOTE_INFO%") do set "REMOTE_SHA=%%H"
if exist "%REMOTE_INFO%" del "%REMOTE_INFO%" >nul 2>nul

echo.
if defined REMOTE_SHA (
    echo Updating GitHub main to match the files in this project folder...
    echo This replaces the remote main history that differs from your local project.
    git push -u --force-with-lease=refs/heads/%BRANCH%:%REMOTE_SHA% origin HEAD:refs/heads/%BRANCH%
) else (
    echo Remote main does not exist yet. Creating it from this project...
    git push -u origin HEAD:refs/heads/%BRANCH%
)
if errorlevel 1 goto :gitfail

echo.
echo [SUCCESS] Everything tracked by Git has been uploaded to %REPO_URL%
echo.
pause
exit /b 0

:gitfail
echo.
echo [ERROR] A Git command failed. Read the Git error shown above.
:fail
echo.
echo Upload did not complete. Your local project files were not deleted.
echo Fix the GitHub permission, authentication, or Git error and run this file again.
echo.
pause
exit /b 1
