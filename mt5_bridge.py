# KIRA Trading Bot - Complete Setup Guide

## Complete System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     KIRA TRADING SYSTEM                         │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   ┌──────────┐     ┌──────────────┐     ┌──────────────────┐   │
│   │  Mobile  │     │   Web App    │     │   Python Bridge  │   │
│   │  Browser │◄───►│   (Node.js)  │◄───►│   (MT5 Bridge)   │   │
│   └──────────┘     └──────────────┘     └────────┬─────────┘   │
│         │                                      │              │
│         │                                      ▼              │
│         │                              ┌──────────────┐       │
│         └─────────────────────────────►│    MT5       │       │
│                                        │  Terminal    │       │
│                                        └──────────────┘       │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

## Step 1: MT5 Python Integration

### Install Required Packages
```bash
pip install mt5pylib==1.0.0 websocket-client requests
# OR use MetaTrader5 official package
pip install MetaTrader5
```

### Create mt5_bridge.py
```python
#!/usr/bin/env python3
"""
KIRA MT5 Bridge - Connects MT5 to Web Server
"""
import asyncio
import json
import threading
import time
import sys
from datetime import datetime

# Try MetaTrader5 package first
try:
    import MetaTrader5 as mt5
    USE_MT5_PACKAGE = True
except ImportError:
    USE_MT5_PACKAGE = False

import requests
import websocket

class MT5Bridge:
    def __init__(self, server_url="http://localhost:8766", symbol="EURUSD"):
        self.server_url = server_url
        self.symbol = symbol
        self.connected = False
        self.running = False
        self.ws = None
        self.positions = {}
        
    def initialize_mt5(self):
        """Connect to MT5 terminal"""
        if USE_MT5_PACKAGE:
            if not mt5.initialize():
                print("Failed to initialize MT5")
                return False
            print(f"MT5 initialized - Version: {mt5.version()}")
            
            # Login to account (uncomment and set credentials)
            # account = 12345678
            # password = "your_password"
            # server = "your_broker_server"
            # if not mt5.login(account, password, server):
            #     print("Login failed")
            #     return False
            # print(f"Logged in as {account}")
            
            return True
        return False
    
    def get_price(self):
        """Get current ask/bid price"""
        if USE_MT5_PACKAGE:
            tick = mt5.symbol_info_tick(self.symbol)
            if tick:
                return {"ask": tick.ask, "bid": tick.bid}
        return {"ask": 0, "bid": 0}
    
    def get_positions(self):
        """Get all open positions"""
        if USE_MT5_PACKAGE:
            positions = mt5.positions_get(symbol=self.symbol)
            return [self.format_position(p) for p in positions]
        return []
    
    def format_position(self, position):
        """Format position data"""
        return {
            "ticket": position.ticket,
            "type": "BUY" if position.type == mt5.POSITION_TYPE_BUY else "SELL",
            "volume": position.volume,
            "price_open": position.price_open,
            "price_current": position.price_current,
            "pnl": position.profit,
            "sl": position.sl,
            "tp": position.tp,
            "magic": position.magic
        }
    
    def execute_trade(self, trade_type, volume=0.01, sl_points=100, tp_multiplier=2.0):
        """Execute a trade"""
        if not USE_MT5_PACKAGE:
            return {"success": False, "error": "MT5 not connected"}
        
        symbol_info = mt5.symbol_info(self.symbol)
        if not symbol_info:
            return {"success": False, "error": "Symbol not found"}
        
        price = symbol_info.ask if trade_type == "BUY" else symbol_info.bid
        sl = price - sl_points * symbol_info.point if trade_type == "BUY" else price + sl_points * symbol_info.point
        tp = price + sl_points * tp_multiplier * symbol_info.point if trade_type == "BUY" else price - sl_points * tp_multiplier * symbol_info.point
        
        if trade_type == "BUY":
            order_type = mt5.ORDER_TYPE_BUY
            action = mt5.TRADE_ACTION_DEAL
        else:
            order_type = mt5.ORDER_TYPE_SELL
            action = mt5.TRADE_ACTION_DEAL
        
        request = {
            "action": action,
            "symbol": self.symbol,
            "volume": volume,
            "type": order_type,
            "price": price,
            "sl": sl,
            "tp": tp,
            "deviation": 10,
            "magic": 26012601,
            "comment": "KIRA_Web_Bridge"
        }
        
        result = mt5.order_send(request)
        
        if result.retcode != mt5.TRADE_RETCODE_DONE:
            return {"success": False, "error": result.comment}
        
        return {
            "success": True,
            "ticket": result.order,
            "price": result.price,
            "volume": result.volume
        }
    
    def close_position(self, ticket):
        """Close a position by ticket"""
        if not USE_MT5_PACKAGE:
            return {"success": False, "error": "MT5 not connected"}
        
        position = mt5.position_getByTicket(ticket)
        if not position:
            return {"success": False, "error": "Position not found"}
        
        price = mt5.symbol_info_tick(self.symbol).bid if position.type == mt5.POSITION_TYPE_BUY else mt5.symbol_info_tick(self.symbol).ask
        
        request = {
            "action": mt5.TRADE_ACTION_DEAL,
            "symbol": self.symbol,
            "volume": position.volume,
            "type": mt5.ORDER_TYPE_SELL if position.type == mt5.POSITION_TYPE_BUY else mt5.ORDER_TYPE_BUY,
            "position": ticket,
            "price": price,
            "deviation": 10,
            "magic": position.magic
        }
        
        result = mt5.order_send(request)
        return {"success": result.retcode == mt5.TRADE_RETCODE_DONE}
    
    def on_ws_message(self, ws, message):
        """Handle WebSocket messages from server"""
        try:
            data = json.loads(message)
            
            if data.get("action") == "execute_trade":
                result = self.execute_trade(data["type"])
                self.send_to_server({"action": "trade_result", "result": result})
            
            elif data.get("action") == "close_position":
                result = self.close_position(data["ticket"])
                self.send_to_server({"action": "close_result", "result": result})
            
            elif data.get("action") == "get_status":
                self.send_status()
                
        except Exception as e:
            print(f"Message error: {e}")
    
    def send_status(self):
        """Send current status to server"""
        status = {
            "action": "status",
            "connected": self.connected,
            "positions": self.get_positions(),
            "price": self.get_price(),
            "timestamp": datetime.now().isoformat()
        }
        self.send_to_server(status)
    
    def send_to_server(self, data):
        """Send data to web server"""
        try:
            requests.post(f"{self.server_url}/api/mt5/status", json=data, timeout=2)
        except:
            pass
    
    def start_websocket(self):
        """Connect to web server via WebSocket"""
        ws_url = f"ws://{self.server_url.replace('http://', '')}/ws/mt5"
        
        self.ws = websocket.WebSocketApp(
            ws_url,
            on_message=self.on_ws_message,
            on_error=lambda ws, error: print(f"WS Error: {error}"),
            on_close=lambda ws: print("WS Closed"),
            on_open=lambda ws: print("WS Connected to server")
        )
        
        self.running = True
        self.connected = True
        
        # Start status update thread
        def status_loop():
            while self.running:
                if self.connected:
                    self.send_status()
                time.sleep(3)
        
        threading.Thread(target=status_loop, daemon=True).start()
        
        self.ws.run_forever()
    
    def stop(self):
        """Stop the bridge"""
        self.running = False
        if self.ws:
            self.ws.close()
        if USE_MT5_PACKAGE:
            mt5.shutdown()


if __name__ == "__main__":
    import argparse
    
    parser = argparse.ArgumentParser(description="KIRA MT5 Bridge")
    parser.add_argument("--server", default="http://localhost:8766", help="Server URL")
    parser.add_argument("--symbol", default="EURUSD", help="Trading symbol")
    args = parser.parse_args()
    
    bridge = MT5Bridge(args.server, args.symbol)
    
    if bridge.initialize_mt5():
        print(f"Starting MT5 Bridge for {args.symbol}...")
        print(f"Connecting to {args.server}...")
        bridge.start_websocket()
    else:
        print("MT5 initialization failed")
        print("Make sure MT5 terminal is running and logged in")