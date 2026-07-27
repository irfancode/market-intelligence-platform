# Market Intelligence Platform — Architecture

## System Overview

```
┌─────────────────────────────────────────────────────────┐
│                   Web Browser (Frontend)                  │
│  ┌──────────┬──────────┬──────────┬──────────────────┐  │
│  │Dashboard │  Heatmap │   News    │  AI Briefing     │  │
│  │  Sectors │   Macro  │ Calendar │  Portfolio        │  │
│  └──────────┴──────────┴──────────┴──────────────────┘  │
│                      HTTP / JSON                         │
└────────────────────────┬────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────┐
│              Zig HTTP Server (Backend)                    │
│                                                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────┐  │
│  │  Router  │  │  WebSocket│  │  AI Reasoning Engine │  │
│  └────┬─────┘  └──────────┘  └──────────┬───────────┘  │
│       │                                  │              │
│  ┌────▼──────────────────────────────────▼───────────┐  │
│  │              Data Provider Layer                    │  │
│  │  ┌──────┐ ┌──────┐ ┌──────┐ ┌──────┐ ┌────────┐ │  │
│  │  │ FRED  │ │Finnhub│ │CG    │ │Yahoo │ │ BLS    │ │  │
│  │  │(Gov)  │ │(Mkt) │ │(Crypto)│ │(Fallback)│ │(Gov) │ │  │
│  │  └──────┘ └──────┘ └──────┘ └──────┘ └────────┘ │  │
│  └──────────────────────┬───────────────────────────┘  │
│                         │                              │
│  ┌──────────────────────▼───────────────────────────┐  │
│  │              Caching & Storage Layer               │  │
│  │  ┌──────────┐  ┌──────────┐  ┌────────────────┐  │  │
│  │  │  SQLite  │  │  Mem     │  │  Disk Cache    │  │  │
│  │  │  (Persist)│  │  Cache   │  │  (TTL-based)   │  │  │
│  │  └──────────┘  └──────────┘  └────────────────┘  │  │
│  └──────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

## Module Structure

```
src/
├── main.zig           # Entry point, init all systems
├── config.zig         # Environment-based configuration
├── types.zig          # All shared data types (40+ types)
├── server.zig         # HTTP server with routing
├── db.zig             # SQLite persistence layer
├── cache.zig          # TTL-based caching layer
├── data/
│   ├── mod.zig        # Data provider manager (priority routing)
│   ├── fred.zig       # FRED API integration (macro data)
│   ├── finnhub.zig    # Finnhub API (quotes, news)
│   ├── coingecko.zig  # CoinGecko API (crypto)
│   └── yahoo.zig      # Yahoo Finance (fallback)
├── ai/
│   ├── mod.zig        # AI engine manager
│   ├── reasoning.zig  # Market movement reasoning
│   ├── llm_client.zig # LLM API client (OpenAI/Anthropic/Ollama)
│   └── prompts.zig    # Prompt templates
├── analysis/
│   ├── impact.zig     # Market impact engine (1st/2nd order)
│   ├── macro.zig      # Macroeconomic analysis
│   └── technical.zig  # Technical indicators
├── portfolio/
│   └── analytics.zig  # Portfolio intelligence
├── alerts/
│   └── engine.zig     # Alert system
└── templates/
    ├── index.html     # Single-page application
    ├── styles.css     # Bloomberg-terminal theme
    └── app.js         # Frontend application
```

## Data Flow

### Price Data Flow
```
User Request → Server Router → DataManager.fetchQuote()
  → Try Finnhub (if API key configured)
    → On success: return quote with .finnhub source
    → On failure: fall back to Yahoo Finance
  → Quote returned to client as JSON
  → SQLite caches quote with timestamp
  → Cache is used for repeat requests within TTL
```

### AI Reasoning Flow
```
Price Movement Detected → ReasoningEngine.explainPriceMovement()
  → Check if AI enabled (LLM_API_KEY present)
  → Gather context: news, sector data, macro indicators
  → Build prompt from template
  → Call LLM API (OpenAI / Anthropic / Ollama)
  → Parse response into AIInsight struct
  → Return to client with confidence score
  → Cache insight for 5 minutes
  → If LLM unavailable: return fallback explanation
```

### Market Impact Flow
```
Event Detected → ImpactEngine.analyze[EventType]()
  → Rate hike → check: banks↑, tech↓, bonds↓, USD↑, gold↓, EM↓
  → Oil disruption → check: oil↑, airlines↓, shipping↑, energy↑
  → China stimulus → check: CN equities↑, AU mining↑, iron ore↑
  → Geopolitical → check: defense↑, safe havens↑, local markets↓
  → Return ordered list of Effect structs with confidence scores
  → AI generates narrative explanation
```

## Data Source Priority

| Priority | Source | Type | Auth Required | Reliability |
|----------|--------|------|---------------|-------------|
| 1 | FRED (Federal Reserve) | Macro data | Free API key | Official |
| 2 | BLS (Labor Statistics) | Employment | Free API key | Official |
| 3 | ECB Statistical Data | EU macro | Free | Official |
| 4 | Finnhub | Market data | Free tier key | High |
| 5 | CoinGecko | Crypto | No key needed | High |
| 6 | Alpha Vantage | Market data | Free key | Medium |
| 7 | Twelve Data | Market data | Free key | Medium |
| 8 | Yahoo Finance | Fallback | No key | Low (unofficial) |

## Database Schema (SQLite)

### Tables
- **watchlists** — id, name, symbols (JSON), created_at, updated_at, is_pinned
- **portfolios** — id, name, holdings (JSON), cash_balance, currency
- **cached_quotes** — symbol, data (JSON), fetched_at, source
- **cached_news** — id, data (JSON), fetched_at
- **cached_ai_insights** — id, topic, data (JSON), generated_at, expires_at
- **alerts** — id, alert_type, symbol, message, severity, triggered_at, is_read
- **events** — id, title, event_type, date, impact, data, is_processed
- **user_settings** — key, value (key-value store)

## API Endpoints

```
GET  /                       → Dashboard HTML
GET  /styles.css             → CSS stylesheet
GET  /app.js                 → JavaScript application
GET  /api/v1/market/overview → Full market snapshot
GET  /api/v1/market/briefing → AI-generated market briefing
GET  /api/v1/quote/{symbol}  → Real-time quote + AI explanation
GET  /api/v1/news            → Latest market news
GET  /api/v1/analyze/macro/  → Macroeconomic indicators
GET  /api/v1/watchlists      → User watchlists
GET  /api/v1/alerts          → User alerts
GET  /api/v1/search          → Universal search
GET  /api/v1/config          → Server configuration
```

## AI Engine Architecture

### Components
1. **ReasoningEngine** — Coordinates analysis, manages prompt building
2. **LLMClient** — Communicates with OpenAI/Anthropic/Ollama APIs
3. **Prompt Templates** — Specialized prompts for different analysis types
4. **ImpactEngine** — Rule-based first/second order effect analysis
5. **Confidence Scoring** — Each insight has a confidence score (0-1)

### Analysis Types
- **Price Movement**: Why did X move? → cites news, earnings, macro
- **Macro Event**: Rate hike analysis → cross-asset class effects
- **Geopolitical**: Conflict/sanctions/election → regional spillover
- **Daily Briefing**: Comprehensive market summary
- **Portfolio Insight**: Performance attribution, risk analysis

## Security & Privacy

- All API keys stored in environment variables
- No PII stored in database
- All data cached locally — no external data sharing
- CORS disabled for local use (127.0.0.1 only)
- Keychain integration for credential storage (future)
- HTTPS support via reverse proxy (future)

## Performance Strategy

- **Caching**: TTL-based (5 min quotes, 1 hour macro data)
- **SQLite**: Local persistence for watchlists, portfolios, alerts
- **Lazy Loading**: Only fetch data for visible views
- **Connection Pooling**: Reuse HTTP connections
- **TTFB Optimization**: Stream responses, cache templates in memory
- **Frontend**: Virtual scrolling for large lists (future)
- **WebSocket**: Real-time updates for prices (future)

## Deployment

```bash
# Development
git clone <repo> market-intel
cd market-intel
export FRED_API_KEY=your_key
export FINNHUB_API_KEY=your_key
zig build run

# Open in browser
open http://127.0.0.1:8080

# Production
zig build -Doptimize=ReleaseSafe
./zig-out/bin/market-intel
```

## Feature Roadmap

### MVP (v0.1) ✓
- [x] Real-time quotes (Finnhub + Yahoo fallback)
- [x] AI market briefing (optional LLM integration)
- [x] Market dashboard with indices, movers, sectors
- [x] News aggregation
- [x] Macroeconomic data (FRED)
- [x] Market impact engine (rate hikes, oil, geopolitics)
- [x] Bloomberg-terminal UI (dark theme)
- [x] Watchlists (local storage)

### v0.2 — Enhanced Intelligence
- [ ] WebSocket for real-time price streaming
- [ ] Portfolio tracking with analytics
- [ ] Candlestick charts (TradingView widget)
- [ ] AI alert reasoning
- [ ] Correlation matrices
- [ ] Multi-language support

### v0.3 — Advanced Analytics
- [ ] Heat maps with sector drill-down
- [ ] Technical indicators (RSI, MACD, Moving Averages)
- [ ] Earnings calendar with AI preview
- [ ] Insider trading monitor
- [ ] SEC EDGAR integration
- [ ] Options flow analysis

### v0.4 — Institutional Features
- [ ] Multi-portfolio support
- [ ] Risk metrics (VaR, Beta, Sharpe)
- [ ] Custom indicator builder
- [ ] Backtesting engine
- [ ] Export to PDF/Excel
- [ ] API for external tools

### v1.0 — Enterprise Ready
- [ ] User authentication
- [ ] Team collaboration
- [ ] Custom data source integration
- [ ] Audit logging
- [ ] High-frequency data support
- [ ] Distributed architecture
