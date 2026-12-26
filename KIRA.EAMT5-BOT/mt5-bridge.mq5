//+------------------------------------------------------------------+
//|                    MT5 Bridge - Connect to Web Server            |
//+------------------------------------------------------------------+
// This script connects MT5 to the web dashboard server
// Copy to MQL5/Scripts/ and compile in MetaEditor

#property script_show_confirm

// Server Settings - CHANGE THESE
input string ServerHost = "localhost";    // Server IP address
input int    ServerPort = 8766;           // Server port
input string ApiKey = "";                 // API Key (if set)

// Trading Settings
input ulong  MagicNumber = 26012601;      // Magic number for trades
input double RiskPercent = 0.5;           // Risk per trade
input double RewardRisk = 2.0;            // Reward:Risk ratio

// --- GLOBAL VARIABLES ---
string g_ws_url = "";
int g_ws_handle = INVALID_HANDLE;
bool g_connected = false;
datetime g_last_heartbeat = 0;
string g_last_error = "";

//+------------------------------------------------------------------+
//| Script initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
{
   g_ws_url = "ws://" + ServerHost + ":" + IntegerToString(ServerPort);
   
   Print("========================================");
   Print("   MT5 Bridge v1.0                     ");
   Print("========================================");
   Print("Connecting to: ", g_ws_url);
   
   // Connect to WebSocket
   g_ws_handle = WebSocketConnect(g_ws_url, 5000);
   
   if(g_ws_handle == INVALID_HANDLE)
   {
      Print("Failed to connect to server");
      return INIT_FAILED;
   }
   
   Print("Connected! Waiting for commands...");
   
   // Send registration
   WebSocketSend(g_ws_handle, "{\"type\":\"register\",\"magic\":" + 
                 IntegerToString(MagicNumber) + "}");
   
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Script tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   // Send heartbeat every 5 seconds
   if(TimeCurrent() - g_last_heartbeat > 5)
   {
      g_last_heartbeat = TimeCurrent();
      WebSocketSend(g_ws_handle, "{\"type\":\"heartbeat\"}");
   }
   
   // Check for incoming messages
   checkWebSocketMessages();
}

//+------------------------------------------------------------------+
//| Handle WebSocket messages                                        |
//+------------------------------------------------------------------+
void checkWebSocketMessages()
{
   string response = "";
   
   if(WebSocketRead(g_ws_handle, response))
   {
      parseMessage(response);
   }
}

//+------------------------------------------------------------------+
//| Parse incoming message                                           |
//+------------------------------------------------------------------+
void parseMessage(string json)
{
   // Simple parsing (in production, use proper JSON parser)
   
   // Check for TRADE command
   if(StringFind(json, "\"action\":\"trade\"") >= 0)
   {
      string tradeType = StringFind(json, "\"type\":\"BUY\"") >= 0 ? "BUY" : "SELL";
      executeTrade(tradeType);
   }
   
   // Check for CLOSE command
   if(StringFind(json, "\"action\":\"closePosition\"") >= 0)
   {
      closePosition();
   }
   
   // Check for STATUS update request
   if(StringFind(json, "\"action\":\"getStatus\"") >= 0)
   {
      sendStatus();
   }
}

//+------------------------------------------------------------------+
//| Execute trade                                                    |
//+------------------------------------------------------------------+
void executeTrade(string type)
{
   if(!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
   {
      Print("Trading not allowed");
      return;
   }
   
   CTrade trade;
   trade.SetExpertMagicNumber(MagicNumber);
   
   double price = (type == "BUY") ? SymbolInfoDouble(_Symbol, SYMBOL_ASK) 
                                   : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double sl = (type == "BUY") ? price - 100 * _Point 
                                : price + 100 * _Point;
   double tp = (type == "BUY") ? price + 100 * _Point * RewardRisk
                                : price - 100 * _Point * RewardRisk;
   
   double lot = CalculateLotSize(100 * _Point);
   if(lot <= 0)
   {
      Print("Cannot calculate lot size");
      return;
   }
   
   bool success = false;
   if(type == "BUY")
      success = trade.Buy(lot, _Symbol, price, sl, tp, "Web_Bridge");
   else
      success = trade.Sell(lot, _Symbol, price, sl, tp, "Web_Bridge");
   
   if(success)
   {
      Print(">>> TRADE EXECUTED: ", type, " ", lot, " lots at ", price);
      
      // Send confirmation to server
      WebSocketSend(g_ws_handle, "{\"type\":\"trade_confirmed\",\"" + 
                    "type\":\"" + type + "\",\"price\":" + 
                    DoubleToString(price, _Digits) + "}");
   }
   else
   {
      Print("Trade failed: ", trade.ResultRetcode());
      WebSocketSend(g_ws_handle, "{\"type\":\"trade_failed\",\"error\":\"" + 
                    IntegerToString(trade.ResultRetcode()) + "\"}");
   }
}

//+------------------------------------------------------------------+
//| Close position                                                   |
//+------------------------------------------------------------------+
void closePosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0) continue;
      
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == MagicNumber)
      {
         CTrade trade;
         trade.PositionClose(ticket);
         Print("Position closed");
         
         WebSocketSend(g_ws_handle, "{\"type\":\"position_closed\"}");
         break;
      }
   }
}

//+------------------------------------------------------------------+
//| Calculate lot size                                               |
//+------------------------------------------------------------------+
double CalculateLotSize(double stopDistance)
{
   double riskMoney = AccountInfoDouble(ACCOUNT_EQUITY) * RiskPercent / 100.0;
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   double lotSize = riskMoney / (stopDistance * tickValue / tickSize);
   
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   
   lotSize = MathMax(lotSize, minLot);
   lotSize = MathMin(lotSize, maxLot);
   
   return NormalizeDouble(lotSize, 2);
}

//+------------------------------------------------------------------+
//| Send status to server                                            |
//+------------------------------------------------------------------+
void sendStatus()
{
   int total = PositionsTotal();
   bool hasPos = false;
   string posType = "";
   double posPnL = 0;
   
   for(int i = 0; i < total; i++)
   {
      if(PositionGetTicket(i) > 0 &&
         PositionGetString(POSITION_SYMBOL) == _Symbol &&
         (ulong)PositionGetInteger(POSITION_MAGIC) == MagicNumber)
      {
         hasPos = true;
         posType = IntegerToString(PositionGetInteger(POSITION_TYPE));
         posPnL = PositionGetDouble(POSITION_PROFIT);
         break;
      }
   }
   
   string json = "{\"type\":\"status\",\"hasPosition\":" + 
                 (hasPos ? "true" : "false") + 
                 ",\"positionType\":\"" + posType + 
                 "\",\"pnl\":" + DoubleToString(posPnL, 2) + 
                 ",\"equity\":" + DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2) + "}";
   
   WebSocketSend(g_ws_handle, json);
}

//+------------------------------------------------------------------+
//| Script deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(g_ws_handle != INVALID_HANDLE)
   {
      WebSocketDisconnect(g_ws_handle);
   }
   Print("MT5 Bridge stopped");
}

//+------------------------------------------------------------------+
//| WebSocket wrapper functions (simulated)                          |
//+------------------------------------------------------------------+
/*
   NOTE: These are placeholder functions. In MT5, you need to:
   
   1. Use WebSocketTerminal via DLL, OR
   2. Use Python bridge, OR
   3. Use HTTP requests to REST API
   
   For production, use one of these methods:
   
   Method 1: Python Bridge (Recommended)
   - Run python script alongside MT5
   - MT5 sends data via GlobalVariable or named pipes
   - Python forwards to web server
   
   Method 2: HTTP REST API
   - Server exposes REST endpoints
   - MT5 uses WebRequest to call endpoints
   - Set "Allow WebRequest" in MT5 options
*/

// Simplified HTTP version instead:
/*
   For simpler integration, replace WebSocket with HTTP:
*/

// Send status via HTTP (alternative to WebSocket)
bool SendStatusToServer(bool hasPosition, double pnl, double equity)
{
   string url = "http://" + ServerHost + ":" + IntegerToString(ServerPort) + "/api/status";
   string postData = "hasPosition=" + (hasPosition ? "true" : "false") + 
                     "&pnl=" + DoubleToString(pnl, 2) + 
                     "&equity=" + DoubleToString(equity, 2);
   
   char postArray[];
   StringToCharArray(postData, postArray);
   
   string headers = "Content-Type: application/x-www-form-urlencoded\r\n";
   
   int res = WebRequest("POST", url, headers, 5000, postArray, postArray, res);
   
   return res == 200;
}

//+------------------------------------------------------------------+
//| Use this simpler HTTP-based approach instead                     |
//+------------------------------------------------------------------+
/*
   HOW TO USE HTTP BRIDGE:
   
   1. In OnInit(), register with server:
      WebRequest("POST", "http://localhost:8766/api/register", 
                 "", 5000, "magic=" + IntegerToString(MagicNumber), 
                 result, headers);
   
   2. In OnTick(), periodically send status:
      SendStatusToServer(hasPosition, pnl, equity);
   
   3. Check for commands:
      string response = "";
      WebRequest("GET", "http://localhost:8766/api/commands", 
                 "", 5000, "", result, headers, response);
      if(StringFind(response, "BUY") >= 0) executeTrade("BUY");
      if(StringFind(response, "SELL") >= 0) executeTrade("SELL");
   
   4. Enable WebRequest in MT5:
      Tools -> Options -> Expert Advisors
      -> Allow WebRequest for listed URL
      -> Add "http://localhost:8766"
*/