@echo off
chcp 65001 >nul
echo ╔════════════════════════════════════════════════════════════╗
echo ║       KIRA Trading Bot - Complete Cloud Deployment         ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo This script will help you deploy to Render.com (FREE)
echo.

:menu
echo.
echo ┌─────────────────────────────────────────────────┐
echo │                    MAIN MENU                     │
echo ├─────────────────────────────────────────────────┤
echo │  [1] Deploy to Render.com (RECOMMENDED)         │
echo │  [2] Deploy to Railway.app (EASY)               │
echo │  [3] Local Setup with Ngrok (Quick Remote)      │
echo │  [4] Setup MT5 Python Bridge                    │
echo │  [5] View Current Settings                      │
echo │  [0] Exit                                       │
echo └─────────────────────────────────────────────────┘
echo.

set /p choice="Enter choice [0-5]: "

if "%choice%"=="1" goto deploy_render
if "%choice%"=="2" goto deploy_railway
if "%choice%"=="3" goto setup_ngrok
if "%choice%"=="4" goto setup_mt5_bridge
if "%choice%"=="5" goto view_settings
if "%choice%"=="0" exit /b
goto menu

:deploy_render
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║         Deploying to Render.com (FREE)                     ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo STEP 1: Prepare Files
echo ──────────────────────
if not exist "package.json" (
    echo ERROR: package.json not found!
    pause
    goto menu
)
echo [OK] package.json found

echo.
echo STEP 2: Create Git Repository (if not exists)
echo ─────────────────────────────────────────────
if not exist ".git" (
    echo Initializing git...
    git init >nul 2>&1
    echo [OK] Git initialized
) else (
    echo [OK] Git already initialized
)

echo.
echo STEP 3: Commit Changes
echo ──────────────────────
git add . 2>nul
echo Enter commit message (or press Enter for default):
set /p commit_msg="> "
if "%commit_msg%"=="" set commit_msg="KIRA Trading Bot deployment"
git commit -m "%commit_msg%" >nul 2>&1
echo [OK] Changes committed

echo.
echo STEP 4: GitHub Setup
echo ───────────────────
echo.
echo IMPORTANT: You need a GitHub account first!
echo 1. Go to https://github.com
echo 2. Sign up for free account
echo 3. Create NEW repository named: "kira-bot"
echo    - Do NOT initialize with README
echo    - Make it PUBLIC (free)
echo.
echo After creating repo, copy the URL (it looks like):
echo https://github.com/YOUR_USERNAME/kira-bot.git

echo.
set /p github_url="Paste your GitHub repository URL: "

if "%github_url%"=="" (
    echo ERROR: Please enter URL
    pause
    goto deploy_render
)

echo.
echo Adding remote and pushing...
git remote add origin "%github_url%" >nul 2>&1
git branch -M main
git push -u origin main

if errorlevel 1 (
    echo.
    echo ERROR: Push failed. You may need to create the GitHub repo first!
    echo Make sure the repository exists on GitHub before pushing.
    pause
    goto deploy_render
)

echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║  STEP 5: Deploy on Render.com                              ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo 1. Go to https://dashboard.render.com
echo 2. Click "New +" and select "Web Service"
echo 3. Connect your GitHub account
echo 4. Select the "kira-bot" repository
echo 5. Configure the service:
echo    - Name: kira-trading-bot
echo    - Build Command: npm install
echo    - Start Command: npm start
echo    - Environment: Node
echo 6. Click "Create Web Service"
echo.
echo 7. After deploy, add environment variable:
echo    - Key: ADMIN_PASSWORD
echo    - Value: (your secure password)
echo.
echo 8. Your bot will be at:
echo    https://kira-trading-bot.onrender.com
echo.
echo 9. Open on your phone to verify!

echo.
set /p open_browser="Open Render.com in browser? (y/n): "
if "%open_browser%"=="y" start https://dashboard.render.com

pause
goto menu

:deploy_railway
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║         Deploy to Railway.app (EASY)                       ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo Railway is another free option that's very easy to use.
echo.
echo 1. Go to https://railway.app
echo 2. Sign up with GitHub
echo 3. Click "New Project"
echo 4. Select "Deploy from GitHub repo"
echo 5. Select your "kira-bot" repository
echo 6. Railway will auto-detect Node.js
echo 7. Add environment variable:
echo    - ADMIN_PASSWORD: your_password
echo 8. Deploy!
echo.
echo Your URL will be like:
echo https://kira-trading-bot.up.railway.app

echo.
set /p open_railway="Open Railway.app in browser? (y/n): "
if "%open_railway%"=="y" start https://railway.app

pause
goto menu

:setup_ngrok
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║         Quick Remote Access with Ngrok                     ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo This gives you a public URL to access your bot from anywhere!
echo.

where ngrok >nul 2>nul
if errorlevel 1 (
    echo Ngrok is not installed. Installing...
    echo.
    echo DOWNLOAD NGROK:
    echo 1. Go to https://ngrok.com/download
    echo 2. Download Windows version
    echo 3. Extract to this folder
    echo 4. Run this script again
    echo.
    start https://ngrok.com/download
    pause
    goto menu
)

echo Ngrok found! Starting services...
echo.
echo Starting KIRA Bot server...
start "KIRA Bot" cmd /k "cd /d %~dp0 && npm start && pause"

echo.
echo Waiting for server to start (3 seconds)...
timeout /t 3 >nul

echo.
echo Starting ngrok tunnel...
start "Ngrok" cmd /k "ngrok http 8766"

echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║  YOUR PUBLIC URL WILL APPEAR IN THE NGROK WINDOW!          ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo Copy the URL (https://xxxx-xxxx.ngrok.io) and open it on your phone!
echo.
echo NOTE: Free ngrok URL changes every time you restart!
echo       For permanent URL, create free ngrok account.
echo.
pause
goto menu

:setup_mt5_bridge
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║         MT5 Python Bridge Setup                            ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
echo The bridge connects the web bot to your MT5 terminal.
echo.
echo PREREQUISITES:
echo 1. MetaTrader 5 installed and running
echo 2. MT5 logged in to your trading account
echo 3. AutoTrading ENABLED (green button in MT5)
echo.
echo SETUP STEPS:
echo.
echo 1. Install Python from https://python.org (3.8+)
echo.
echo 2. Install required packages:
echo    pip install -r requirements.txt
echo.
echo 3. Install MT5 Python package:
echo    pip install MetaTrader5
echo.
echo 4. Edit mt5_bridge.py to add your account:
echo    - Uncomment the login section
echo    - Add your account number
echo    - Add your password
echo    - Add your broker server
echo.
echo 5. Run the bridge:
echo    python mt5_bridge.py --server http://localhost:8766
echo.
echo 6. Verify in server logs that MT5 is connected!
echo.
echo FOR CLOUD DEPLOYMENT:
echo - You need a WINDOWS VPS
echo - Install MT5 on the VPS
echo - Run the bridge on the VPS
echo - Connect to the same server
echo.
echo RECOMMENDED VPS PROVIDERS:
echo - Contabo.com ($6-10/month, Windows VPS available)
echo - Interserver.net
echo - Kamatera.com
echo.

set /p open_mt5_docs="View MT5 Python documentation? (y/n): "
if "%open_mt5_docs%"=="y" start https://www.mql5.com/en/docs/python_metatrader5

pause
goto menu

:view_settings
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║         Current Configuration                              ║
echo ╚════════════════════════════════════════════════════════════╝
echo.
if exist ".env" (
    echo .env file contents:
    echo ──────────────
    type .env
    echo.
) else (
    echo .env file not created yet.
    echo Default settings will be used.
    echo.
)
echo Current configuration:
echo - Port: 8766
echo - Default admin: admin / admin123
echo - MT5 Host: localhost
echo.

pause
goto menu