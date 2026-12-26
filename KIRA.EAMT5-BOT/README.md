# KIRA Trading Bot - Cross-Platform Trading System

## Overview
A complete trading bot system that works on all devices (iPhone, Android, Desktop) via web browser. The bot runs on a server and can be controlled from any device with a web browser.

## Files
```
KIRA.EAMT5-BOT/
├── package.json          # Node.js dependencies
├── server.js             # Main server (Web + WebSocket)
├── public/
│   └── index.html        # Web Dashboard (mobile-friendly)
├── mt5-bridge.mq5        # MT5 script to connect with server
├── .env                  # Configuration file (create this)
└── README.md             # This file
```

## Quick Setup

### 1. Install Node.js
Download from https://nodejs.org (v16 or higher)

### 2. Install Dependencies
```bash
cd KIRA.EAMT5-BOT
npm install
```

### 3. Create .env File
Create a file named `.env` with:
```
PORT=8766
MT5_HOST=localhost
MT5_PORT=8766
```

### 4. Start the Server
```bash
npm start
```

### 5. Access from Any Device
- **Local access**: Open `http://localhost:8766` in your browser
- **Mobile access**: Use your computer's IP address
  - Find IP: Open cmd and type `ipconfig` (look for IPv4 Address)
  - On phone: Open `http://YOUR_IP:8766`

## Connecting MT5

### Option A: Use MT5 Bridge Script
1. Copy `mt5-bridge.mq5` to your MT5 `MQL5/Scripts/` folder
2. Compile in MetaEditor
3. Attach to a chart
4. The bridge will connect to your server

### Option B: Use Python Bridge (Recommended)
```bash
pip install mt5 bridge
python mt5-bridge.py
```

## Features
- Real-time dashboard accessible from any device
- Start/stop trading with one tap
- View active positions and PnL
- Execute manual trades
- View trade history
- Strategy selection
- Risk management settings

## Trading Strategies
| Strategy | Description |
|----------|-------------|
| 0 | MA Crossover |
| 1 | RSI |
| 2 | MA + RSI Combined |
| 3 | Always Buy (Fast) |
| 4 | Always Sell (Fast) |

## Mobile Usage
1. Ensure phone and computer are on same WiFi
2. Find computer IP: `ipconfig` (look for 192.168.x.x)
3. On phone browser: `http://IP:8766`
4. Enable trading and tap BUY or SELL

## Troubleshooting
- **Can't connect?** Check firewall allows port 8766
- **MT5 not trading?** Make sure AutoTrading is enabled in MT5
- **Server won't start?** Port may be in use - try different port

## Security
- Change the API key in settings for production
- Use HTTPS in production (add SSL certificate)
- Don't expose server to public internet without VPN

## License
Free to use. Trading involves risk - use at your own expense.