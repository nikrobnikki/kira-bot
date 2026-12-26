@echo off
chcp 65001 >nul
echo ╔════════════════════════════════════════════════════════════╗
echo ║         KIRA Trading Bot - Starting Server                 ║
echo ╚════════════════════════════════════════════════════════════╝
echo.

cd /d "%~dp0"

REM Check if Node.js is installed
node --version >nul 2>&1
if errorlevel 1 (
    echo ERROR: Node.js is not installed!
    echo.
    echo Please download and install Node.js:
    echo 1. Go to https://nodejs.org
    echo 2. Download "LTS" version (18.x or higher)
    echo 3. Run the installer
    echo 4. Restart this command prompt
    echo 5. Run this script again
    echo.
    start https://nodejs.org
    pause
    exit /b 1
)

echo Node.js found: %node%
echo.

REM Check if npm packages are installed
if not exist "node_modules" (
    echo Installing npm packages (this may take a minute)...
    echo.
    call npm install
    if errorlevel 1 (
        echo ERROR: npm install failed!
        pause
        exit /b 1
    )
    echo.
    echo ✓ Packages installed successfully!
) else (
    echo ✓ npm packages already installed
)

echo.
echo Starting KIRA Trading Bot server...
echo ─────────────────────────────────────────────────────────────
echo.
echo Server will be available at:
echo   Local:   http://localhost:8766
echo   Network: http://YOUR_IP:8766
echo.
echo Default login:
echo   Username: admin
echo   Password: admin123
echo.
echo ╔════════════════════════════════════════════════════════════╗
echo ║  After starting, open http://localhost:8766 in your       ║
echo ║  browser to access the trading bot!                       ║
echo ╚════════════════════════════════════════════════════════════╝
echo.

REM Start the server
npm start

echo.
pause