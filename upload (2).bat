@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0" || goto :fail

title EnhanceRewrite - Upload Entire Project
set "REPO_URL=https://github.com/enhancementx/enhancerewrite.git"
set "BRANCH=main"

set "REMOTE_INFO=%TEMP%\enhancerewrite_remote_%RANDOM%_%RANDOM%.txt"
set "VERIFY_INFO=%TEMP%\enhancerewrite_verify_%RANDOM%_%RANDOM%.txt"
set "REMOTE_SHA="
set "PUSHED_SHA="
set "LOCAL_SHA="
set "MSG="
set "GIT_PREFIX="
set "FILE_COUNT=0"

echo ========================================
echo   EnhanceRewrite - Upload Entire Project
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

rem Use this folder as the repository root. Do not accidentally upload a parent folder.
git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 (
    echo [INFO] Initializing Git in this project folder...
    git init
    if errorlevel 1 goto :git_error
)
for /f "delims=" %%P in ('git rev-parse --show-prefix 2^>nul') do set "GIT_PREFIX=%%P"
if defined GIT_PREFIX (
    echo [ERROR] upload.bat is inside a subfolder of another Git repository.
    echo Move upload.bat to the actual project root and run it there.
    goto :fail
)

rem Clear the unfinished rebase/merge left by the previous failed upload attempt.
rem The user's project files remain in this folder; only the Git operation is aborted.
git rebase --abort >nul 2>nul
git merge --abort >nul 2>nul

rem Point origin at the intended GitHub repository.
git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin "%REPO_URL%"
) else (
    git remote set-url origin "%REPO_URL%"
)
if errorlevel 1 goto :git_error

echo.
echo [1/3] Staging the entire project folder...
git add -A -- .
if errorlevel 1 goto :git_error

echo.
echo Files staged for the next commit:
git status --short

echo.
set /p "MSG=Commit message (press Enter for 'update'): "
if not defined MSG set "MSG=update"

git diff --cached --quiet
if errorlevel 1 (
    echo.
    echo [INFO] Creating commit...
    git commit -m "%MSG%"
    if errorlevel 1 goto :git_error
) else (
    echo.
    echo [INFO] No new local changes. The current complete project snapshot will still be uploaded.
)

git rev-parse --verify HEAD >nul 2>nul
if errorlevel 1 (
    echo [ERROR] There is no commit to upload. Make sure the project folder contains files.
    goto :fail
)
for /f "delims=" %%H in ('git rev-parse HEAD 2^>nul') do set "LOCAL_SHA=%%H"
for /f "delims=" %%F in ('git ls-tree -r --name-only HEAD 2^>nul') do set /a FILE_COUNT+=1
if "%FILE_COUNT%"=="0" (
    echo [ERROR] The current Git commit contains no files.
    echo Make sure you are running upload.bat from the project root.
    goto :fail
)

echo.
echo [2/3] Local project snapshot contains %FILE_COUNT% files.
echo [3/3] Updating GitHub main to match this complete local snapshot...
echo [INFO] This replaces the remote main branch history if it differs from this project.

git ls-remote --heads origin "refs/heads/%BRANCH%" > "%REMOTE_INFO%"
if errorlevel 1 (
    echo [ERROR] Could not read the GitHub branch. Check your internet connection and GitHub login.
    goto :git_error
)
for /f "usebackq tokens=1" %%H in ("%REMOTE_INFO%") do set "REMOTE_SHA=%%H"
if exist "%REMOTE_INFO%" del "%REMOTE_INFO%" >nul 2>nul

if defined REMOTE_SHA (
    git push -u "--force-with-lease=refs/heads/%BRANCH%:%REMOTE_SHA%" origin "HEAD:refs/heads/%BRANCH%"
) else (
    git push -u origin "HEAD:refs/heads/%BRANCH%"
)
if errorlevel 1 goto :git_error

rem Verify GitHub now points to the exact commit containing the local snapshot.
git ls-remote --heads origin "refs/heads/%BRANCH%" > "%VERIFY_INFO%"
if errorlevel 1 goto :git_error
for /f "usebackq tokens=1" %%H in ("%VERIFY_INFO%") do set "PUSHED_SHA=%%H"
if exist "%VERIFY_INFO%" del "%VERIFY_INFO%" >nul 2>nul
if not "%PUSHED_SHA%"=="%LOCAL_SHA%" (
    echo [ERROR] GitHub responded, but its main branch does not match the uploaded commit.
    goto :fail
)

echo.
echo [SUCCESS] Uploaded the complete local project snapshot.
echo Files in uploaded commit: %FILE_COUNT%
echo GitHub branch: %REPO_URL% (main)
echo.
echo Note: files excluded by your .gitignore are not uploaded.
pause
exit /b 0

:git_error
echo.
echo [ERROR] A Git command failed. Read the Git error shown above.
:fail
echo.
echo Upload did not complete. Your local project files were not deleted.
echo Check GitHub write access, authentication, branch protection, and the Git error above.
if exist "%REMOTE_INFO%" del "%REMOTE_INFO%" >nul 2>nul
if exist "%VERIFY_INFO%" del "%VERIFY_INFO%" >nul 2>nul
echo.
pause
exit /b 1
