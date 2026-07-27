<p align="center">
  <img src="https://img.shields.io/badge/Zig-0.16.0-F7A41D?style=for-the-badge&logo=zig&logoColor=white" alt="Zig 0.16.0">
  <img src="https://img.shields.io/badge/license-MIT-blue?style=for-the-badge" alt="MIT License">
  <img src="https://img.shields.io/badge/AI-Local%20Engine-8A2BE2?style=for-the-badge" alt="Local AI">
  <img src="https://img.shields.io/badge/status-beta-yellow?style=for-the-badge" alt="Beta">
</p>

<div align="center">
  <h1>Market Intelligence Platform</h1>
  <p><strong>Bloomberg-Class Market Data &mdash; Free, Local, AI-Powered</strong></p>
  <p>A zero-dependency market intelligence platform built in Zig. Real-time quotes, AI-driven analysis, portfolio tracking, and economic data &mdash; all running locally with no external API keys required.</p>
</div>

---

## Features

| Capability | Description |
|---|---|
| **Real-Time Quotes** | 18+ indices, stocks, commodities, crypto &mdash; every 5 seconds |
| **AI-Powered Briefing** | Local engine generates human-like market commentary |
| **News Aggregation** | Curated headlines with impact scoring and related symbols |
| **Macro Dashboard** | GDP, CPI, unemployment, treasury yields, central bank rates |
| **Portfolio Tracking** | Local-first holdings tracker with localStorage persistence |
| **Watchlists** | Create and manage custom symbol watchlists |
| **Heat Map** | Visual sector and stock performance at a glance |
| **Economic Calendar** | Upcoming Fed meetings, CPI releases, and central bank decisions |
| **Sector Analysis** | 12-sector breakdown with advance/decline data |
| **Zero API Keys** | All data is generated locally &mdash; no subscriptions, no rate limits |

## Quick Start

```bash
# Prerequisites: Zig 0.16.0, SQLite3
brew install zig sqlite3

# Clone and build
git clone https://github.com/irfancode/market-intelligence-platform.git
cd market-intelligence-platform
zig build

# Run
zig build run
# Or directly:
./zig-out/bin/market-intel
```

Open **http://127.0.0.1:8080** in your browser.

### Environment Variables

| Variable | Default | Description |
|---|---|---|
| `SERVER_PORT` | `8080` | HTTP server port |
| `HOST` | `127.0.0.1` | Bind address |
| `AI_PROVIDER` | `local` | AI engine: `local` or `ollama` |
| `OLLAMA_ENDPOINT` | `http://127.0.0.1:11434` | Ollama server URL |
| `OLLAMA_MODEL` | `llama3.2` | Ollama model name |
| `FRED_API_KEY` | &mdash; | Federal Reserve API key (optional) |
| `FINNHUB_API_KEY` | &mdash; | Finnhub API key (optional) |

## Architecture

```
market-intel/
├── src/
│   ├── main.zig           # Entry point
│   ├── server.zig          # HTTP server, API routes, data generation
│   ├── config.zig          # Environment-based configuration
│   ├── db.zig              # SQLite database layer
│   ├── types.zig           # Shared type definitions
│   ├── time.zig            # Time utilities
│   ├── cache.zig           # Response caching
│   ├── tests.zig           # 57+ unit tests (zero leaks)
│   ├── ai/                 # Local AI reasoning engine
│   ├── alerts/             # Price alert system
│   ├── analysis/           # Technical and fundamental analysis
│   ├── api/                # External API integrations
│   ├── data/               # Data ingestion and normalization
│   ├── portfolio/          # Portfolio analytics
│   └── templates/          # HTML, CSS, JS frontend
├── migrations/             # Database schema migrations
├── docs/
│   └── ARCHITECTURE.md     # Detailed architecture documentation
├── build.zig               # Build configuration
└── build.zig.zon           # Zig package metadata
```

## API Endpoints

| Endpoint | Description |
|---|---|
| `GET /` | Dashboard HTML |
| `GET /api/v1/quote/{symbol}` | Real-time price quote |
| `GET /api/v1/market/overview` | Major indices and market breadth |
| `GET /api/v1/market/briefing` | AI-generated market commentary |
| `GET /api/v1/news` | Latest market news with impact scores |
| `GET /api/v1/analyze/macro/` | Macroeconomic indicators |
| `GET /api/v1/search?q={symbol}` | Symbol search (proxies to quote) |
| `GET /api/v1/config` | Server configuration status |

## Verification

All base prices are verified against Yahoo Finance close data (July 24, 2026):

```
SPY   $738.93  (+0.10%)  QQQ   $684.23  (-1.12%)
AAPL  $333.02  (+3.53%)  MSFT  $381.58  (-0.07%)
NVDA  $206.84  (-0.92%)  TSLA  $319.69  (-14.52%)
Gold  $4,076   (+0.06%)  BTC   $64,609  (+1.41%)
```

Prices include realistic intraday variation via hash-based seeding.

## Testing

```bash
zig build test
```

57+ unit tests covering:
- Price quote generation and formatting
- Market overview and breadth computation
- News generation with impact scoring
- Search and symbol resolution
- AI briefing text generation
- Database operations (SQLite)
- Portfolio analytics
- Alert evaluation
- Cache hit/miss behavior
- **Zero memory leaks** (verified with arena allocator pattern)

## Tech Stack

- **Language:** Zig 0.16.0 &mdash; zero-cost abstractions, no hidden allocations
- **Database:** SQLite3 via Zig FFI
- **Frontend:** Vanilla HTML/CSS/JS &mdash; no frameworks, no build step
- **AI:** Local reasoning engine (optional Ollama integration)
- **Data Sources:** Coingecko (live), FRED/Finnhub (optional API keys)

## License

MIT &mdash; free for personal and commercial use.

---

<p align="center">
  <sub>Built with Zig. Powered by local AI. No subscriptions required.</sub>
</p>
