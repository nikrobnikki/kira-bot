//+------------------------------------------------------------------+
//|             KIRA Trading Bot Server v2.0                          |
//|    With Authentication, Push Notifications & Cloud Ready          |
//+------------------------------------------------------------------+

const express = require('express');
const http = require('http');
const WebSocket = require('ws');
const bodyParser = require('body-parser');
const cors = require('cors');
const path = require('path');
const crypto = require('crypto');
require('dotenv').config();

const app = express();
const server = http.createServer(app);
const wss = new WebSocket.Server({ server });

// Middleware
app.use(cors({
    origin: process.env.CORS_ORIGIN || '*',
    credentials: true
}));
app.use(bodyParser.json());
app.use(express.static(path.join(__dirname, 'public')));

// ============== AUTHENTICATION SYSTEM ==============
const users = new Map();
const sessions = new Map();
const API_KEYS = new Map();

// Initialize default admin
const ADMIN_PASSWORD = process.env.ADMIN_PASSWORD;
if (!ADMIN_PASSWORD) {
    console.error('Set the ADMIN_PASSWORD environment variable before starting.');
    process.exit(1);
}
users.set('admin', {
    password: crypto.createHash('sha256').update(ADMIN_PASSWORD).digest('hex'),
    role: 'admin',
    created: Date.now()
});

// Generate API key
function generateApiKey() {
    return 'kira_' + crypto.randomBytes(24).toString('hex');
}

// Middleware to check authentication
function requireAuth(req, res, next) {
    const apiKey = req.headers['x-api-key'] || req.query.api_key;
    const sessionId = req.headers['x-session-id'];
    
    if (API_KEYS.has(apiKey)) {
        req.user = API_KEYS.get(apiKey);
        return next();
    }
    
    if (sessions.has(sessionId)) {
        req.user = sessions.get(sessionId);
        return next();
    }
    
    return res.status(401).json({ error: 'Unauthorized' });
}

// ============== PUSH NOTIFICATIONS ==============
let pushSubscriptions = [];

// Web Push for mobile notifications
function sendPushNotification(title, body, data = {}) {
    // Store notification for polling by mobile app
    pushSubscriptions.forEach(sub => {
        sub.notifications = sub.notifications || [];
        sub.notifications.unshift({
            title,
            body,
            data,
            timestamp: Date.now()
        });
        // Keep only last 50 notifications
        if (sub.notifications.length > 50) {
            sub.notifications = sub.notifications.slice(0, 50);
        }
    });
    
    // Log notification
    console.log(`[PUSH] ${title}: ${body}`);
}

// Broadcast to all connected clients
function broadcast(data) {
    const message = JSON.stringify(data);
    wss.clients.forEach(client => {
        if (client.readyState === WebSocket.OPEN) {
            client.send(message);
        }
    });
}

// ============== TRADING STATE ==============
let tradingState = {
    enabled: false,
    strategy: 3,
    riskPercent: 0.5,
    rewardRisk: 2.0,
    maxDailyTrades: 50,
    tradesToday: 0,
    totalTrades: 0,
    winningTrades: 0,
    losingTrades: 0,
    netPnL: 0,
    hasPosition: false,
    positionType: null,
    positionEntry: 0,
    positionCurrent: 0,
    positionPnL: 0
};

let tradeHistory = [];
let lastTradeDate = new Date().toDateString();
let lastNotification = {};

// Connected clients
let clients = [];

// ============== WEB SOCKET ==============
wss.on('connection', (ws, req) => {
    const clientId = crypto.randomBytes(8).toString('hex');
    ws.clientId = clientId;
    clients.push(ws);
    
    console.log(`Client connected: ${clientId}`);
    
    // Send initial state
    ws.send(JSON.stringify({ 
        type: 'status', 
        ...tradingState,
        clientId 
    }));
    
    ws.on('message', (message) => {
        try {
            const data = JSON.parse(message);
            handleMessage(data, ws);
        } catch (e) {
            console.log('Message error:', e.message);
        }
    });
    
    ws.on('close', () => {
        clients = clients.filter(c => c !== ws);
        pushSubscriptions = pushSubscriptions.filter(s => s.ws !== ws);
        console.log(`Client disconnected: ${clientId}`);
    });
});

function handleMessage(data, ws) {
    const clientId = ws.clientId;

    // The web page sends its session ID right after connecting
    if (data.action === 'login' && data.sessionId) {
        ws.authed = sessions.has(data.sessionId);
        return;
    }
    if (data.action === 'register') return; // public sign-up disabled
    if (data.action !== 'login' && !ws.authed) {
        ws.send(JSON.stringify({ type: 'error', error: 'Not authenticated' }));
        return;
    }
    
    switch(data.action) {
        // Authentication
        case 'login':
            handleLogin(data, ws);
            break;
            
        case 'register':
            handleRegister(data, ws);
            break;
            
        case 'api_key_request':
            handleApiKeyRequest(data, ws);
            break;
            
        // Trading
        case 'toggle':
            tradingState.enabled = data.enabled;
            broadcast({ type: 'status', ...tradingState });
            sendPushNotification(
                'Trading ' + (data.enabled ? 'Enabled' : 'Disabled'),
                data.enabled ? 'Bot is now active' : 'Bot has been stopped'
            );
            if(data.enabled) startTradingLoop();
            break;
            
        case 'strategy':
            tradingState.strategy = data.value;
            broadcast({ type: 'status', ...tradingState });
            break;
            
        case 'settings':
            if(data.riskPercent) tradingState.riskPercent = data.riskPercent;
            if(data.rewardRisk) tradingState.rewardRisk = data.rewardRisk;
            if(data.maxDailyTrades) tradingState.maxDailyTrades = data.maxDailyTrades;
            broadcast({ type: 'status', ...tradingState });
            break;
            
        case 'trade':
            executeManualTrade(data.type);
            break;
            
        case 'closePosition':
            closeCurrentPosition();
            break;
            
        case 'getStatus':
            updateStateFromMT5();
            ws.send(JSON.stringify({ type: 'status', ...tradingState }));
            break;
            
        // Push notifications
        case 'register_push':
            pushSubscriptions.push({ ws, clientId: clientId });
            ws.send(JSON.stringify({ 
                type: 'push_registered', 
                success: true 
            }));
            break;
            
        case 'get_notifications':
            const sub = pushSubscriptions.find(s => s.ws === ws);
            if (sub) {
                ws.send(JSON.stringify({
                    type: 'notifications',
                    notifications: sub.notifications || []
                }));
                sub.notifications = [];
            }
            break;
    }
}

// ============== AUTH HANDLERS ==============
function handleLogin(data, ws) {
    const { username, password } = data;
    const hash = crypto.createHash('sha256').update(password).digest('hex');
    
    const user = users.get(username);
    if (user && user.password === hash) {
        const sessionId = crypto.randomBytes(32).toString('hex');
        sessions.set(sessionId, { username, role: user.role });
        ws.authed = true;
        
        ws.send(JSON.stringify({
            type: 'login_success',
            sessionId,
            user: { username, role: user.role }
        }));
        
        console.log(`User logged in: ${username}`);
    } else {
        ws.send(JSON.stringify({ type: 'login_error', error: 'Invalid credentials' }));
    }
}

function handleRegister(data, ws) {
    const { username, password } = data;
    
    if (users.has(username)) {
        ws.send(JSON.stringify({ type: 'register_error', error: 'User exists' }));
        return;
    }
    
    users.set(username, {
        password: crypto.createHash('sha256').update(password).digest('hex'),
        role: 'user',
        created: Date.now()
    });
    
    ws.send(JSON.stringify({ type: 'register_success' }));
    console.log(`User registered: ${username}`);
}

function handleApiKeyRequest(data, ws) {
    if (!data.sessionId || !sessions.has(data.sessionId)) {
        ws.send(JSON.stringify({ type: 'error', error: 'Not authenticated' }));
        return;
    }
    
    const user = sessions.get(data.sessionId);
    const apiKey = generateApiKey();
    API_KEYS.set(apiKey, { user: user.username, created: Date.now() });
    
    ws.send(JSON.stringify({ type: 'api_key', apiKey }));
}

// ============== TRADING LOGIC ==============
let tradingInterval = null;

function startTradingLoop() {
    if (tradingInterval) return;
    
    tradingInterval = setInterval(async () => {
        if (!tradingState.enabled) {
            clearInterval(tradingInterval);
            tradingInterval = null;
            return;
        }
        
        await checkAndTrade();
        updateStateFromMT5();
        broadcast({ type: 'status', ...tradingState });
        
    }, 1000);
}

async function checkAndTrade() {
    const today = new Date().toDateString();
    if (lastTradeDate !== today) {
        tradingState.tradesToday = 0;
        lastTradeDate = today;
    }
    
    if (tradingState.hasPosition) return;
    if (tradingState.tradesToday >= tradingState.maxDailyTrades) return;
    
    let shouldTrade = false;
    let tradeType = null;
    
    switch(tradingState.strategy) {
        case 3: shouldTrade = true; tradeType = 'BUY'; break;
        case 4: shouldTrade = true; tradeType = 'SELL'; break;
    }
    
    if (shouldTrade && tradeType) {
        const result = await executeTrade(tradeType);
        if (result.success) {
            tradingState.tradesToday++;
            tradingState.totalTrades++;
            
            sendPushNotification(
                'Trade Executed',
                `${tradeType} ${result.lot} lots at ${result.price}`,
                { ticket: result.ticket }
            );
        }
    }
}

async function executeTrade(type) {
    console.log(`Executing ${type} trade...`);
    
    // Simulate trade (replace with actual MT5 bridge call)
    const trade = {
        type: type,
        price: 1.1000 + Math.random() * 0.01,
        lot: tradingState.riskPercent * 10,
        ticket: Date.now()
    };
    
    tradingState.hasPosition = true;
    tradingState.positionType = type;
    tradingState.positionEntry = trade.price;
    tradingState.positionPnL = 0;
    
    tradeHistory.unshift({
        type,
        price: trade.price,
        time: new Date().toLocaleTimeString(),
        pnl: 0,
        id: trade.ticket
    });
    
    if (tradeHistory.length > 50) tradeHistory.pop();
    
    broadcast({ type: 'trade', trade: tradeHistory[0] });
    
    return { success: true, ...trade };
}

function executeManualTrade(type) {
    executeTrade(type).then(trade => {
        clients.forEach(client => {
            if(client.readyState === WebSocket.OPEN) {
                client.send(JSON.stringify({ 
                    type: 'trade', 
                    trade: tradeHistory[0] 
                }));
            }
        });
    });
}

function closeCurrentPosition() {
    if (!tradingState.hasPosition) return;
    
    const pnl = tradingState.positionPnL;
    
    if (pnl > 0) {
        tradingState.winningTrades++;
        tradingState.netPnL += pnl;
    } else {
        tradingState.losingTrades++;
        tradingState.netPnL += pnl;
    }
    
    // Update last trade PnL
    if (tradeHistory.length > 0 && tradeHistory[0].pnl === 0) {
        tradeHistory[0].pnl = pnl;
    }
    
    tradingState.hasPosition = false;
    tradingState.positionType = null;
    tradingState.positionEntry = 0;
    tradingState.positionPnL = 0;
    
    sendPushNotification(
        'Position Closed',
        `PnL: $${pnl.toFixed(2)}`,
        { pnl }
    );
    
    broadcast({ type: 'status', ...tradingState });
}

async function updateStateFromMT5() {
    // In production, this calls the MT5 bridge
    if (tradingState.hasPosition) {
        const change = (Math.random() - 0.5) * 0.0005;
        tradingState.positionCurrent = tradingState.positionEntry + change;
        
        const priceChange = tradingState.positionType === 'BUY' 
            ? tradingState.positionCurrent - tradingState.positionEntry
            : tradingState.positionEntry - tradingState.positionCurrent;
            
        tradingState.positionPnL = priceChange * 10000;
    }
}

// ============== REST API ==============
app.post('/api/login', (req, res) => {
    const { username, password } = req.body;
    const hash = crypto.createHash('sha256').update(password).digest('hex');
    const user = users.get(username);
    
    if (user && user.password === hash) {
        const sessionId = crypto.randomBytes(32).toString('hex');
        sessions.set(sessionId, { username, role: user.role });
        res.json({ success: true, sessionId });
    } else {
        res.status(401).json({ error: 'Invalid credentials' });
    }
});

app.post('/api/register', (req, res) => {
    res.status(403).json({ error: 'Registration is disabled' });
});

app.post('/api/api-key', requireAuth, (req, res) => {
    const apiKey = generateApiKey();
    API_KEYS.set(apiKey, { user: req.user.username, created: Date.now() });
    res.json({ apiKey });
});

app.get('/api/status', (req, res) => {
    res.json(tradingState);
});

app.get('/api/history', (req, res) => {
    res.json(tradeHistory);
});

app.post('/api/trade', requireAuth, (req, res) => {
    const { type } = req.body;
    executeManualTrade(type);
    res.json({ success: true });
});

app.post('/api/close', requireAuth, (req, res) => {
    closeCurrentPosition();
    res.json({ success: true });
});

app.post('/api/settings', requireAuth, (req, res) => {
    const { enabled, strategy, riskPercent, rewardRisk, maxDailyTrades } = req.body;
    
    if (enabled !== undefined) tradingState.enabled = enabled;
    if (strategy !== undefined) tradingState.strategy = strategy;
    if (riskPercent !== undefined) tradingState.riskPercent = riskPercent;
    if (rewardRisk !== undefined) tradingState.rewardRisk = rewardRisk;
    if (maxDailyTrades !== undefined) tradingState.maxDailyTrades = maxDailyTrades;
    
    broadcast({ type: 'status', ...tradingState });
    res.json({ success: true });
});

// MT5 bridge endpoint
app.post('/api/mt5/status', (req, res) => {
    const { connected, positions, price } = req.body;
    if (positions) {
        tradingState.hasPosition = positions.length > 0;
        if (positions.length > 0) {
            tradingState.positionPnL = positions[0].pnl || 0;
        }
    }
    res.json({ success: true });
});

// ============== SERVER START ==============
const PORT = process.env.PORT || 8766;

server.listen(PORT, '0.0.0.0', () => {
    console.log(`
╔════════════════════════════════════════════════════════════╗
║                                                            ║
║   �abot  KIRA Trading Bot v2.0                              ║
║                                                            ║
║   Server running on:                                       ║
║   ► Local:     http://localhost:${PORT}                        ║
║   ► Network:   http://YOUR_IP:${PORT}                          ║
║   ► WebSocket: ws://localhost:${PORT}                          ║
║                                                            ║
║   Default Login:                                           ║
║   ► Username: admin                                         ║
║   ► Password: (from ADMIN_PASSWORD)                                  ║
║                                                            ║
║   To access from phone:                                    ║
║   ► Find IP: ipconfig                                      ║
║   ► Open: http://IP_ADDRESS:${PORT}                          ║
║                                                            ║
╚════════════════════════════════════════════════════════════╝
`);
});

module.exports = { app, server, wss };