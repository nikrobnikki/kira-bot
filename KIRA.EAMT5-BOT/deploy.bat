@echo off
echo ============================================
echo   KIRA Trading Bot - Git Setup & Deploy
echo ============================================
echo.

REM Check if git is installed
where git >nul 2>nul
if errorlevel 1 (
    echo ERROR: Git is not installed!
    echo Please download from: https://git-scm.com/download/win
    pause
    exit /b 1
)

echo Step 1: Initializing Git repository...
cd /d "%~dp0"
git init

echo.
echo Step 2: Adding files...
git add .

echo.
echo Step 3: Creating initial commit...
echo Enter a commit message (press Enter for default):
set /p msg="> "
if "%msg%"=="" set msg="Initial KIRA Trading Bot commit"
git commit -m "%msg%"

echo.
echo ============================================
echo   GitHub Setup
echo ============================================
echo.
echo If you don't have a GitHub account:
echo 1. Go to https://github.com
echo 2. Create free account
echo 3. Create new repository named "kira-bot" (uncheck "Initialize with README")
echo 4. Copy the repository URL

echo.
set /p repo="Paste your GitHub repository URL (e.g., https://github.com/username/kira-bot.git): "

if "%repo%"=="" (
    echo ERROR: Please enter repository URL
    pause
    exit /b 1
)

echo.
echo Adding remote...
git remote add origin %repo%

echo.
echo ============================================
echo   Pushing to GitHub...
echo ============================================
git branch -M main
git push -u origin main

echo.
echo ============================================
echo   Complete!
echo ============================================
echo.
echo Next steps:
echo 1. Go to https://dashboard.render.com
echo 2. Connect your GitHub
echo 3. Create new "Web Service"
echo 4. Select your repository
echo 5. Set:
echo    - Build Command: npm install
echo    - Start Command: npm start
echo 6. Add environment variable:
echo    - ADMIN_PASSWORD: your_secure_password
echo 7. Deploy!
echo.
echo Your bot will be available at:
echo https://your-service-name.onrender.com
echo.
pause