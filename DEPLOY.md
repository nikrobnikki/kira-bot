# KIRA Trading Bot - Complete Deployment Guide

## Table of Contents
1. [Quick Start (Local)](#quick-start-local)
2. [Access from Phone](#access-from-phone)
3. [Deploy to Cloud](#deploy-to-cloud)
   - [Render.com (Free)](#rendercom-free)
   - [Heroku](#heroku)
   - [Railway](#railway)
4. [Remote Access with ngrok](#ngrok)
5. [Push Notifications Setup](#push-notifications)

---

## Quick Start (Local)

### Windows
```bash
# Install Node.js from https://nodejs.org (v16+)

# Open Command Prompt
cd C:\Users\KIRA OS\Desktop\kiramt5AI\KIRA.EAMT5-BOT

# Install dependencies
npm install

# Start server
npm start
```

### Linux/Mac
```bash
cd ~/Desktop/kiramt5AI/KIRA.EAMT5-BOT
npm install
npm start
```

### Verify
- Open browser: http://localhost:8766
- Login: admin / admin123

---

## Access from Phone

### Step 1: Find Your IP Address

**Windows:**
```cmd
ipconfig
```
Look for "IPv4 Address" (e.g., `192.168.1.100`)

**Linux/Mac:**
```bash
ip addr show | grep "inet "
# or
ifconfig
```

### Step 2: Access from Phone
1. Make sure phone is on same WiFi
2. Open browser: `http://YOUR_IP:8766`
   - Example: `http://192.168.1.100:8766`

### Step 3: Troubleshooting
- **Can't access?** Add firewall rule:
  ```powershell
  # Windows PowerShell (run as admin)
  New-NetFirewallRule -DisplayName "Allow Port 8766" -Direction Inbound -Protocol TCP -LocalPort 8766 -Action Allow
  ```

---

## Deploy to Cloud

### Render.com (Recommended - Free)

1. **Create GitHub Repository**
   ```bash
   # Create repo on GitHub, then:
   cd KIRA.EAMT5-BOT
   git init
   git add .
   git commit -m "Initial commit"
   git remote add origin https://github.com/YOUR_USERNAME/kira-bot.git
   git push -u origin main
   ```

2. **Deploy to Render**
   - Go to https://dashboard.render.com
   - Connect GitHub
   - Create "Web Service"
   - Settings:
     - Build Command: `npm install`
     - Start Command: `npm start`
     - Environment Variables:
       - `PORT`: `8766`
       - `ADMIN_PASSWORD`: `your_secure_password`

3. **Access**
   - Get URL from Render (e.g., `https://kira-bot.onrender.com`)
   - Open on phone

---

### Heroku

1. **Install Heroku CLI**
   Download from https://devcenter.heroku.com/articles/heroku-cli

2. **Create Procfile**
   ```
   web: node server.js
   ```

3. **Deploy**
   ```bash
   heroku login
   heroku create kira-trading-bot
   git push heroku main
   ```

4. **Access**
   ```bash
   heroku open
   ```

---

### Railway (Easy Setup)

1. Go to https://railway.app
2. Connect GitHub
3. Deploy `KIRA.EAMT5-BOT` folder
4. Add environment variables in Railway dashboard
5. Access via Railway URL

---

## Ngrok (Quick Remote Access)

Ngrok creates a public URL for your local server.

### Install Ngrok
```bash
# Windows (Chocolatey)
choco install ngrok

# Or download from https://ngrok.com/download
```

### Run with Ngrok
```bash
# Terminal 1: Start bot
cd KIRA.EAMT5-BOT
npm start

# Terminal 2: Start ngrok
ngrok http 8766
```

### Access Remotely
Ngrok will show a URL like:
```
https://abc123.ngrok.io -> http://localhost:8766
```
Open this URL on your phone from anywhere!

### Auto-restart ngrok (Optional)
Create `start.bat`:
```batch
@echo off
start cmd /k "npm start"
timeout /t 3
start cmd /k "ngrok http 8766 --authtoken YOUR_AUTH_TOKEN"
```

---

## MT5 Bridge Setup

### Option 1: Python Bridge (Recommended)

```bash
# Install dependencies
pip install -r requirements.txt

# Run bridge
python mt5_bridge.py --server http://localhost:8766
```

### Option 2: Cloud Server with MT5

For cloud deployment, you'll need:
1. VPS with Windows
2. MT5 installed
3. Python bridge running

**Recommended VPS Providers:**
- Contabo ($5-10/month)
- Contabo offers Windows VPS with good performance

---

## Environment Variables

Create `.env` file:

```env
# Server
PORT=8766

# Security
ADMIN_PASSWORD=your_secure_password
SESSION_SECRET=random_string_here

# CORS (for development)
CORS_ORIGIN=*

# Logging
LOG_LEVEL=info
```

---

## Push Notifications

### Mobile Push (Firebase)

1. Create Firebase project at https://console.firebase.google.com
2. Get FCM credentials
3. Add to server:
   ```javascript
   // In server.js, add Firebase admin SDK
   const admin = require('firebase-admin');
   const serviceAccount = require('./firebase-key.json');
   
   admin.initializeApp({
     credential: admin.credential.cert(serviceAccount)
   });
   ```

### Simple In-App Notifications
The system includes built-in notifications that appear in-app. For mobile push, integrate:
- OneSignal (easier): https://onesignal.com
- Firebase Cloud Messaging

---

## Security Checklist

- [ ] Change default admin password
- [ ] Use HTTPS in production (add SSL certificate)
- [ ] Don't expose API keys publicly
- [ ] Use VPN for remote access instead of ngrok
- [ ] Set up rate limiting (add to server.js):
  ```javascript
  const rateLimit = require('express-rate-limit');
  const limiter = rateLimit({
    windowMs: 15 * 60 * 1000, // 15 minutes
    max: 100 // limit each IP to 100 requests per windowMs
  });
  app.use(limiter);
  ```

---

## File Structure After Setup

```
KIRA.EAMT5-BOT/
├── package.json
├── server.js          # Main server
├── mt5_bridge.py      # Python bridge for MT5
├── requirements.txt   # Python deps
├── public/
│   └── index.html     # Mobile dashboard
├── .env               # Your settings
└── node_modules/      # Installed packages
```

---

## Support

- Issues? Check MT5 Experts tab for errors
- Server logs show in terminal
- Check network connectivity for cloud deployments