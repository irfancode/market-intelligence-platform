const std = @import("std");

pub const Config = struct {
    server_port: u16 = 8080,
    host: []const u8 = "127.0.0.1",
    db_path: []const u8 = "data/market_intel.db",
    cache_dir: []const u8 = "data/cache",

    fred_api_key: ?[]const u8 = null,
    finnhub_api_key: ?[]const u8 = null,
    alpha_vantage_api_key: ?[]const u8 = null,
    fmp_api_key: ?[]const u8 = null,
    twelvedata_api_key: ?[]const u8 = null,

    enable_ai_reasoning: bool = true,
    ai_provider: AiProvider = .local,
    ollama_endpoint: []const u8 = "http://127.0.0.1:11434",
    ollama_model: []const u8 = "llama3.2",

    refresh_interval_ms: u64 = 5000,
    cache_ttl_seconds: u64 = 300,
    max_news_items: u32 = 100,
    max_watchlists: u32 = 50,

    use_official_data_first: bool = true,
    enable_websocket: bool = true,
    enable_auto_refresh: bool = true,
};

pub const LogLevel = enum {
    debug,
    info,
    warn,
    err,
};

pub const AiProvider = enum {
    local,
    ollama,
};

pub fn loadConfig(allocator: std.mem.Allocator) !Config {
    const getEnv = struct {
        fn get(name: [:0]const u8) ?[]const u8 {
            const val = std.c.getenv(name) orelse return null;
            return std.mem.span(val);
        }
    }.get;
    var cfg = Config{};

    if (getEnv("MARKET_INTEL_PORT")) |val| {
        cfg.server_port = try std.fmt.parseInt(u16, val, 10);
    }
    if (getEnv("FRED_API_KEY")) |val| {
        cfg.fred_api_key = try allocator.dupe(u8, val);
    }
    if (getEnv("FINNHUB_API_KEY")) |val| {
        cfg.finnhub_api_key = try allocator.dupe(u8, val);
    }
    if (getEnv("ALPHA_VANTAGE_API_KEY")) |val| {
        cfg.alpha_vantage_api_key = try allocator.dupe(u8, val);
    }
    if (getEnv("FMP_API_KEY")) |val| {
        cfg.fmp_api_key = try allocator.dupe(u8, val);
    }
    if (getEnv("TWELVEDATA_API_KEY")) |val| {
        cfg.twelvedata_api_key = try allocator.dupe(u8, val);
    }
    if (getEnv("AI_PROVIDER")) |val| {
        if (std.mem.eql(u8, val, "ollama")) cfg.ai_provider = .ollama;
    }
    if (getEnv("OLLAMA_ENDPOINT")) |val| {
        cfg.ollama_endpoint = val;
    }
    if (getEnv("OLLAMA_MODEL")) |val| {
        cfg.ollama_model = val;
    }
    if (getEnv("MARKET_INTEL_AI_DISABLED")) |_| {
        cfg.enable_ai_reasoning = false;
    }

    return cfg;
}

pub fn initCacheDir(cfg: *const Config) !void {
    _ = cfg;
}
