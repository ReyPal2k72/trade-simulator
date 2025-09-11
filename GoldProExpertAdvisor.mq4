//+------------------------------------------------------------------+
//|                                           GoldProExpertAdvisor.mq4 |
//|                        Copyright 2024, Gold Trading Expert System |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024, Gold Trading Expert System"
#property link      "https://www.mql5.com"
#property version   "1.00"
#property strict

//--- Input Parameters
input group "=== GENERAL SETTINGS ==="
input bool EnableTrading = true;                    // Enable/Disable Trading
input double LotSize = 0.01;                       // Lot Size
input int MagicNumber = 123456;                    // Magic Number
input int Slippage = 3;                           // Slippage

input group "=== RISK MANAGEMENT ==="
input double RiskPercent = 2.0;                    // Risk per trade (% of account)
input double MaxSpread = 30.0;                     // Maximum spread (points)
input int MaxTrades = 3;                          // Maximum concurrent trades
input bool UseTrailingStop = true;                 // Use Trailing Stop
input double TrailingStopDistance = 200;           // Trailing Stop Distance (points)
input double TrailingStep = 50;                    // Trailing Step (points)

input group "=== STRATEGY 1: TREND FOLLOWING ==="
input bool EnableTrendStrategy = true;             // Enable Trend Following Strategy
input int FastMA_Period = 21;                      // Fast MA Period
input int SlowMA_Period = 55;                      // Slow MA Period
input int RSI_Period = 14;                         // RSI Period
input double RSI_Overbought = 70.0;                // RSI Overbought Level
input double RSI_Oversold = 30.0;                  // RSI Oversold Level

input group "=== STRATEGY 2: MOMENTUM ==="
input bool EnableMomentumStrategy = true;          // Enable Momentum Strategy
input int MACD_Fast = 12;                          // MACD Fast EMA
input int MACD_Slow = 26;                          // MACD Slow EMA
input int MACD_Signal = 9;                         // MACD Signal Period
input int Stochastic_K = 14;                       // Stochastic %K Period
input int Stochastic_D = 3;                        // Stochastic %D Period
input int Stochastic_Slowing = 3;                  // Stochastic Slowing

input group "=== STRATEGY 3: BOLLINGER BANDS ==="
input bool EnableBollingerStrategy = true;         // Enable Bollinger Bands Strategy
input int BB_Period = 20;                          // Bollinger Bands Period
input double BB_Deviation = 2.0;                   // Bollinger Bands Deviation
input int BB_Shift = 0;                            // Bollinger Bands Shift

input group "=== STRATEGY 4: FIBONACCI ==="
input bool EnableFibonacciStrategy = true;         // Enable Fibonacci Strategy
input int Fib_Lookback = 100;                      // Fibonacci Lookback Period
input double Fib_Retracement = 0.618;              // Fibonacci Retracement Level

input group "=== TIME FILTERS ==="
input bool UseTimeFilter = true;                   // Use Time Filter
input int StartHour = 8;                           // Start Trading Hour
input int EndHour = 18;                            // End Trading Hour
input bool TradeOnMonday = true;                   // Trade on Monday
input bool TradeOnFriday = true;                   // Trade on Friday

input group "=== ADVANCED SETTINGS ==="
input int StopLoss = 300;                          // Stop Loss (points)
input int TakeProfit = 600;                        // Take Profit (points)
input int MaxDailyTrades = 10;                     // Maximum Daily Trades
input double MinProfit = 50.0;                     // Minimum Profit to Close (points)

//--- Global Variables
double AccountBalance;
double AccountEquity;
int DailyTradeCount = 0;
datetime LastTradeTime = 0;
datetime LastBarTime = 0;

//--- Indicator Handles
int FastMA_Handle;
int SlowMA_Handle;
int RSI_Handle;
int MACD_Handle;
int Stochastic_Handle;
int BB_Handle;

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
    // Initialize indicator handles
    FastMA_Handle = iMA(Symbol(), 0, FastMA_Period, 0, MODE_EMA, PRICE_CLOSE);
    SlowMA_Handle = iMA(Symbol(), 0, SlowMA_Period, 0, MODE_EMA, PRICE_CLOSE);
    RSI_Handle = iRSI(Symbol(), 0, RSI_Period, PRICE_CLOSE);
    MACD_Handle = iMACD(Symbol(), 0, MACD_Fast, MACD_Slow, MACD_Signal, PRICE_CLOSE);
    Stochastic_Handle = iStochastic(Symbol(), 0, Stochastic_K, Stochastic_D, Stochastic_Slowing, MODE_SMA, 0, MODE_MAIN);
    BB_Handle = iBands(Symbol(), 0, BB_Period, BB_Shift, BB_Deviation, PRICE_CLOSE);
    
    // Check if indicators are valid
    if(FastMA_Handle == INVALID_HANDLE || SlowMA_Handle == INVALID_HANDLE || 
       RSI_Handle == INVALID_HANDLE || MACD_Handle == INVALID_HANDLE || 
       Stochastic_Handle == INVALID_HANDLE || BB_Handle == INVALID_HANDLE)
    {
        Print("Error: Failed to initialize indicators");
        return INIT_FAILED;
    }
    
    Print("Gold Pro Expert Advisor initialized successfully");
    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
    // Release indicator handles
    IndicatorRelease(FastMA_Handle);
    IndicatorRelease(SlowMA_Handle);
    IndicatorRelease(RSI_Handle);
    IndicatorRelease(MACD_Handle);
    IndicatorRelease(Stochastic_Handle);
    IndicatorRelease(BB_Handle);
    
    Print("Gold Pro Expert Advisor deinitialized");
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
    if(!EnableTrading) return;
    
    // Check for new bar
    if(LastBarTime == iTime(Symbol(), 0, 0)) return;
    LastBarTime = iTime(Symbol(), 0, 0);
    
    // Update account information
    AccountBalance = AccountBalance();
    AccountEquity = AccountEquity();
    
    // Reset daily trade count at midnight
    if(TimeDay(TimeCurrent()) != TimeDay(LastTradeTime))
    {
        DailyTradeCount = 0;
    }
    
    // Check trading conditions
    if(!IsTradingAllowed()) return;
    
    // Check spread
    if(GetSpread() > MaxSpread) return;
    
    // Check maximum trades
    if(CountOpenTrades() >= MaxTrades) return;
    
    // Check daily trade limit
    if(DailyTradeCount >= MaxDailyTrades) return;
    
    // Manage existing trades
    ManageTrades();
    
    // Check for new trading opportunities
    CheckTradingSignals();
}

//+------------------------------------------------------------------+
//| Check if trading is allowed                                      |
//+------------------------------------------------------------------+
bool IsTradingAllowed()
{
    // Check time filter
    if(UseTimeFilter)
    {
        int currentHour = TimeHour(TimeCurrent());
        if(currentHour < StartHour || currentHour > EndHour)
            return false;
    }
    
    // Check day filter
    int dayOfWeek = TimeDayOfWeek(TimeCurrent());
    if(dayOfWeek == 1 && !TradeOnMonday) return false;  // Monday
    if(dayOfWeek == 5 && !TradeOnFriday) return false;  // Friday
    
    return true;
}

//+------------------------------------------------------------------+
//| Get current spread in points                                     |
//+------------------------------------------------------------------+
double GetSpread()
{
    return (Ask - Bid) / Point;
}

//+------------------------------------------------------------------+
//| Count open trades for this EA                                    |
//+------------------------------------------------------------------+
int CountOpenTrades()
{
    int count = 0;
    for(int i = 0; i < OrdersTotal(); i++)
    {
        if(OrderSelect(i, SELECT_BY_POS) && OrderMagicNumber() == MagicNumber)
            count++;
    }
    return count;
}

//+------------------------------------------------------------------+
//| Manage existing trades                                           |
//+------------------------------------------------------------------+
void ManageTrades()
{
    for(int i = OrdersTotal() - 1; i >= 0; i--)
    {
        if(!OrderSelect(i, SELECT_BY_POS) || OrderMagicNumber() != MagicNumber)
            continue;
            
        // Trailing stop
        if(UseTrailingStop)
            TrailingStop(OrderTicket());
            
        // Check for early exit conditions
        CheckEarlyExit(OrderTicket());
    }
}

//+------------------------------------------------------------------+
//| Trailing stop function                                           |
//+------------------------------------------------------------------+
void TrailingStop(int ticket)
{
    if(!OrderSelect(ticket, SELECT_BY_TICKET)) return;
    
    double newStopLoss = 0;
    bool modify = false;
    
    if(OrderType() == OP_BUY)
    {
        if(Bid - OrderOpenPrice() > TrailingStopDistance * Point)
        {
            newStopLoss = Bid - TrailingStopDistance * Point;
            if(OrderStopLoss() == 0 || newStopLoss > OrderStopLoss() + TrailingStep * Point)
            {
                modify = true;
            }
        }
    }
    else if(OrderType() == OP_SELL)
    {
        if(OrderOpenPrice() - Ask > TrailingStopDistance * Point)
        {
            newStopLoss = Ask + TrailingStopDistance * Point;
            if(OrderStopLoss() == 0 || newStopLoss < OrderStopLoss() - TrailingStep * Point)
            {
                modify = true;
            }
        }
    }
    
    if(modify)
    {
        bool result = OrderModify(ticket, OrderOpenPrice(), newStopLoss, OrderTakeProfit(), 0, clrNONE);
        if(result)
            Print("Trailing stop updated for ticket ", ticket);
    }
}

//+------------------------------------------------------------------+
//| Check for early exit conditions                                  |
//+------------------------------------------------------------------+
void CheckEarlyExit(int ticket)
{
    if(!OrderSelect(ticket, SELECT_BY_TICKET)) return;
    
    double profit = OrderProfit() + OrderSwap() + OrderCommission();
    
    // Close if minimum profit reached
    if(profit >= MinProfit * Point * OrderLots() * 100000)
    {
        if(OrderType() == OP_BUY)
            OrderClose(ticket, OrderLots(), Bid, Slippage, clrNONE);
        else if(OrderType() == OP_SELL)
            OrderClose(ticket, OrderLots(), Ask, Slippage, clrNONE);
            
        Print("Early exit: Minimum profit reached for ticket ", ticket);
    }
}

//+------------------------------------------------------------------+
//| Check for trading signals                                        |
//+------------------------------------------------------------------+
void CheckTradingSignals()
{
    // Get indicator values
    double fastMA[], slowMA[], rsi[], macd[], signal[], stoch[], bbUpper[], bbLower[], bbMiddle[];
    
    if(!GetIndicatorValues(fastMA, slowMA, rsi, macd, signal, stoch, bbUpper, bbLower, bbMiddle))
        return;
    
    // Strategy 1: Trend Following
    if(EnableTrendStrategy)
    {
        CheckTrendSignals(fastMA, slowMA, rsi);
    }
    
    // Strategy 2: Momentum
    if(EnableMomentumStrategy)
    {
        CheckMomentumSignals(macd, signal, stoch);
    }
    
    // Strategy 3: Bollinger Bands
    if(EnableBollingerStrategy)
    {
        CheckBollingerSignals(bbUpper, bbLower, bbMiddle, rsi);
    }
    
    // Strategy 4: Fibonacci
    if(EnableFibonacciStrategy)
    {
        CheckFibonacciSignals();
    }
}

//+------------------------------------------------------------------+
//| Get indicator values                                             |
//+------------------------------------------------------------------+
bool GetIndicatorValues(double &fastMA[], double &slowMA[], double &rsi[], double &macd[], 
                       double &signal[], double &stoch[], double &bbUpper[], double &bbLower[], 
                       double &bbMiddle[])
{
    // Resize arrays
    ArrayResize(fastMA, 3);
    ArrayResize(slowMA, 3);
    ArrayResize(rsi, 3);
    ArrayResize(macd, 3);
    ArrayResize(signal, 3);
    ArrayResize(stoch, 3);
    ArrayResize(bbUpper, 3);
    ArrayResize(bbLower, 3);
    ArrayResize(bbMiddle, 3);
    
    // Get MA values
    if(CopyBuffer(FastMA_Handle, 0, 0, 3, fastMA) <= 0) return false;
    if(CopyBuffer(SlowMA_Handle, 0, 0, 3, slowMA) <= 0) return false;
    
    // Get RSI values
    if(CopyBuffer(RSI_Handle, 0, 0, 3, rsi) <= 0) return false;
    
    // Get MACD values
    if(CopyBuffer(MACD_Handle, 0, 0, 3, macd) <= 0) return false;
    if(CopyBuffer(MACD_Handle, 1, 0, 3, signal) <= 0) return false;
    
    // Get Stochastic values
    if(CopyBuffer(Stochastic_Handle, 0, 0, 3, stoch) <= 0) return false;
    
    // Get Bollinger Bands values
    if(CopyBuffer(BB_Handle, 1, 0, 3, bbUpper) <= 0) return false;
    if(CopyBuffer(BB_Handle, 2, 0, 3, bbLower) <= 0) return false;
    if(CopyBuffer(BB_Handle, 0, 0, 3, bbMiddle) <= 0) return false;
    
    return true;
}

//+------------------------------------------------------------------+
//| Check trend following signals                                    |
//+------------------------------------------------------------------+
void CheckTrendSignals(double &fastMA[], double &slowMA[], double &rsi[])
{
    // Buy signal: Fast MA crosses above Slow MA, RSI not overbought
    if(fastMA[0] > slowMA[0] && fastMA[1] <= slowMA[1] && rsi[0] < RSI_Overbought)
    {
        OpenTrade(OP_BUY, "Trend Following Buy");
    }
    
    // Sell signal: Fast MA crosses below Slow MA, RSI not oversold
    if(fastMA[0] < slowMA[0] && fastMA[1] >= slowMA[1] && rsi[0] > RSI_Oversold)
    {
        OpenTrade(OP_SELL, "Trend Following Sell");
    }
}

//+------------------------------------------------------------------+
//| Check momentum signals                                           |
//+------------------------------------------------------------------+
void CheckMomentumSignals(double &macd[], double &signal[], double &stoch[])
{
    // Buy signal: MACD crosses above signal, Stochastic oversold
    if(macd[0] > signal[0] && macd[1] <= signal[1] && stoch[0] < 20)
    {
        OpenTrade(OP_BUY, "Momentum Buy");
    }
    
    // Sell signal: MACD crosses below signal, Stochastic overbought
    if(macd[0] < signal[0] && macd[1] >= signal[1] && stoch[0] > 80)
    {
        OpenTrade(OP_SELL, "Momentum Sell");
    }
}

//+------------------------------------------------------------------+
//| Check Bollinger Bands signals                                    |
//+------------------------------------------------------------------+
void CheckBollingerSignals(double &bbUpper[], double &bbLower[], double &bbMiddle[], double &rsi[])
{
    double currentPrice = Close[0];
    
    // Buy signal: Price touches lower band, RSI oversold
    if(currentPrice <= bbLower[0] && rsi[0] < RSI_Oversold)
    {
        OpenTrade(OP_BUY, "Bollinger Bands Buy");
    }
    
    // Sell signal: Price touches upper band, RSI overbought
    if(currentPrice >= bbUpper[0] && rsi[0] > RSI_Overbought)
    {
        OpenTrade(OP_SELL, "Bollinger Bands Sell");
    }
}

//+------------------------------------------------------------------+
//| Check Fibonacci signals                                          |
//+------------------------------------------------------------------+
void CheckFibonacciSignals()
{
    // Find recent high and low
    double high = High[iHighest(Symbol(), 0, MODE_HIGH, Fib_Lookback, 0)];
    double low = Low[iLowest(Symbol(), 0, MODE_LOW, Fib_Lookback, 0)];
    
    double fibLevel = low + (high - low) * Fib_Retracement;
    double currentPrice = Close[0];
    
    // Buy signal: Price near Fibonacci retracement level
    if(MathAbs(currentPrice - fibLevel) < 10 * Point)
    {
        OpenTrade(OP_BUY, "Fibonacci Buy");
    }
}

//+------------------------------------------------------------------+
//| Open a new trade                                                 |
//+------------------------------------------------------------------+
void OpenTrade(int orderType, string comment)
{
    double price, stopLoss, takeProfit;
    double lotSize = CalculateLotSize();
    
    if(orderType == OP_BUY)
    {
        price = Ask;
        stopLoss = price - StopLoss * Point;
        takeProfit = price + TakeProfit * Point;
    }
    else
    {
        price = Bid;
        stopLoss = price + StopLoss * Point;
        takeProfit = price - TakeProfit * Point;
    }
    
    int ticket = OrderSend(Symbol(), orderType, lotSize, price, Slippage, stopLoss, takeProfit, comment, MagicNumber, 0, clrNONE);
    
    if(ticket > 0)
    {
        Print("Trade opened: ", comment, " Ticket: ", ticket);
        DailyTradeCount++;
        LastTradeTime = TimeCurrent();
    }
    else
    {
        Print("Failed to open trade: ", GetLastError());
    }
}

//+------------------------------------------------------------------+
//| Calculate lot size based on risk                                |
//+------------------------------------------------------------------+
double CalculateLotSize()
{
    double riskAmount = AccountBalance * RiskPercent / 100.0;
    double tickValue = MarketInfo(Symbol(), MODE_TICKVALUE);
    double lotSize = riskAmount / (StopLoss * tickValue);
    
    // Normalize lot size
    double minLot = MarketInfo(Symbol(), MODE_MINLOT);
    double maxLot = MarketInfo(Symbol(), MODE_MAXLOT);
    double lotStep = MarketInfo(Symbol(), MODE_LOTSTEP);
    
    lotSize = MathMax(minLot, MathMin(maxLot, lotSize));
    lotSize = NormalizeDouble(lotSize / lotStep, 0) * lotStep;
    
    return lotSize;
}

//+------------------------------------------------------------------+
//| Expert comment function                                          |
//+------------------------------------------------------------------+
string OnComment()
{
    string comment = "\n=== GOLD PRO EXPERT ADVISOR ===\n";
    comment += "Account Balance: " + DoubleToString(AccountBalance, 2) + "\n";
    comment += "Account Equity: " + DoubleToString(AccountEquity, 2) + "\n";
    comment += "Open Trades: " + IntegerToString(CountOpenTrades()) + "/" + IntegerToString(MaxTrades) + "\n";
    comment += "Daily Trades: " + IntegerToString(DailyTradeCount) + "/" + IntegerToString(MaxDailyTrades) + "\n";
    comment += "Current Spread: " + DoubleToString(GetSpread(), 1) + " points\n";
    comment += "Trading Enabled: " + (EnableTrading ? "Yes" : "No") + "\n";
    
    return comment;
}