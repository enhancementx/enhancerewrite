@echo off
setlocal
set "REPO=https://github.com/enhancementx/enhancerewrite.git"
set "SRC=%~dp0."
set "WORK=%TEMP%\enhancerewrite-upload-%RANDOM%%RANDOM%"

where git >nul 2>nul || (echo Git is not installed. Get it from https://git-scm.com/download/win & goto :fail)
if not exist "%SRC%\ui\assets\dropdown\v4.png" (echo Extract the whole zip first, then run upload.bat from the extracted folder. & goto :fail)

git clone -c core.autocrlf=false "%REPO%" "%WORK%" || goto :fail

rem Adds and updates files. Nothing that exists only on GitHub is deleted.
robocopy "%SRC%" "%WORK%" /E /XD .git /NFL /NDL /NJH /NJS >nul
if errorlevel 8 (echo Copying files failed. & goto :fail)

git -C "%WORK%" add -A || goto :fail
git -C "%WORK%" diff --cached --quiet && (echo Nothing to upload, GitHub is already up to date. & goto :done)
git -C "%WORK%" status --short

set /p "OK=Upload these changes? (y/n): "
if /i not "%OK%"=="y" (echo Cancelled. & goto :done)

git -C "%WORK%" commit -m "Update icons and V4 logo" || (echo Commit failed. If Git asks who you are, set user.name and user.email with git config --global. & goto :fail)
git -C "%WORK%" push origin HEAD || (echo Push failed. Sign in with an account that can write to the repo. & goto :fail)
echo Upload complete.

:done
rmdir /s /q "%WORK%" 2>nul
pause
exit /b 0

:fail
if exist "%WORK%" rmdir /s /q "%WORK%"
pause
exit /b 1
