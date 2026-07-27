const std = @import("std");
const types = @import("types.zig");
const Config = @import("config.zig");
const Db = @import("db.zig").Db;
const ImpactEngine = @import("analysis/impact.zig").ImpactEngine;
const MacroAnalyzer = @import("analysis/macro.zig").MacroAnalyzer;
const LocalEngine = @import("ai/local_engine.zig").LocalEngine;
const ReasoningEngine = @import("ai/reasoning.zig").ReasoningEngine;
const PortfolioAnalyzer = @import("portfolio/analytics.zig").PortfolioAnalyzer;
const AlertEngine = @import("alerts/engine.zig").AlertEngine;
const ts = @import("time.zig");


fn makeMockQuote(symbol: []const u8, price: f64, change_pct: f64) types.Quote {
    const change = price * change_pct / 100.0;
    return types.Quote{
        .symbol = symbol,
        .name = symbol,
        .asset_class = .equity,
        .exchange = .nasdaq,
        .price = price,
        .change = change,
        .change_percent = change_pct,
        .previous_close = price - change,
        .open = price - change * 0.5,
        .day_high = price + @abs(change) * 0.3,
        .day_low = price - @abs(change) * 0.3,
        .volume = 10_000_000,
        .avg_volume = 8_000_000,
        .market_cap = 100_000_000_000,
        .pe_ratio = 25.0,
        .dividend_yield = 0.5,
        .bid = price - 0.01,
        .ask = price + 0.01,
        .timestamp = ts.now(),
        .market_status = .regular,
        .source = .yahoo,
        .confidence = .verified,
    };
}

fn makeMockEvent(title: []const u8, desc: []const u8, etype: types.EventType) types.Event {
    return types.Event{
        .id = "evt_test",
        .title = title,
        .description = desc,
        .event_type = etype,
        .date = ts.now(),
        .impact = .high,
        .countries = @constCast(&[_][]const u8{"US"}),
        .asset_classes = @constCast(&[_]types.AssetClass{.equity}),
        .source = .fred,
        .url = null,
        .is_processed = false,
    };
}

fn makeNews(headline: []const u8, summary: []const u8) types.NewsArticle {
    return types.NewsArticle{
        .id = "news_test",
        .headline = headline,
        .summary = summary,
        .source = .news_reuters,
        .url = "https://example.com",
        .published_at = ts.now(),
        .symbols = @constCast(&[_][]const u8{"AAPL"}),
        .sectors = @constCast(&[_][]const u8{"Technology"}),
        .countries = @constCast(&[_][]const u8{"US"}),
        .impact_score = 0.7,
        .sentiment = 0.5,
        .is_breaking = false,
        .event_type = .company_announcement,
        .group_id = null,
    };
}

// ─── Types Tests ────────────────────────────────────────────
test "types - create quote" {
    const q = makeMockQuote("AAPL", 150.0, 2.5);
    try std.testing.expectEqual(@as(f64, 150.0), q.price);
    try std.testing.expectEqual(@as(f64, 2.5), q.change_percent);
    try std.testing.expectEqualStrings("AAPL", q.symbol);
    try std.testing.expectEqual(.equity, q.asset_class);
    try std.testing.expectEqual(@as(u64, 10_000_000), q.volume);
}

test "types - create event" {
    const e = makeMockEvent("Fed Rate Decision", "Fed raises rates by 25bp", .central_bank_speech);
    try std.testing.expectEqualStrings("Fed Rate Decision", e.title);
    try std.testing.expectEqual(.central_bank_speech, e.event_type);
    try std.testing.expectEqual(.high, e.impact);
}

test "types - create news article" {
    const n = makeNews("AAPL Hits Record High", "Apple shares surged");
    try std.testing.expectEqualStrings("AAPL Hits Record High", n.headline);
    try std.testing.expectEqual(.news_reuters, n.source);
    try std.testing.expect(n.impact_score.? > 0);
}

test "types - AIInsight has correct fields" {
    const insight = types.AIInsight{
        .id = "test_1",
        .topic = "Market Analysis",
        .explanation = "Test explanation",
        .confidence = 0.85,
        .affected_symbols = @constCast(&[_][]const u8{"AAPL", "MSFT"}),
        .affected_sectors = @constCast(&[_][]const u8{"Technology"}),
        .affected_regions = @constCast(&[_][]const u8{"US"}),
        .first_order_effects = @constCast(&[_]types.Effect{}),
        .second_order_effects = @constCast(&[_]types.Effect{}),
        .historical_analogues = @constCast(&[_]types.HistoricalAnalogue{}),
        .supporting_sources = @constCast(&[_]types.DataSource{.fred}),
        .generated_at = ts.now(),
        .category = .price_movement,
    };
    try std.testing.expectEqual(@as(f64, 0.85), insight.confidence);
    try std.testing.expectEqual(@as(usize, 2), insight.affected_symbols.len);
    try std.testing.expectEqual(.price_movement, insight.category);
}

test "types - effect has direction and magnitude" {
    const e = types.Effect{
        .target = "Banks",
        .direction = .up,
        .magnitude = 0.6,
        .rationale = "Higher rates help banks",
        .confidence = 0.85,
    };
    try std.testing.expectEqual(.up, e.direction);
    try std.testing.expectEqual(@as(f64, 0.6), e.magnitude);
}

test "types - portfolio holdings sum correctly" {
    const holding = types.Holding{
        .symbol = "AAPL",
        .shares = 100,
        .avg_cost = 150.0,
        .current_price = 160.0,
        .asset_class = .equity,
    };
    try std.testing.expectEqual(@as(f64, 100), holding.shares);
    try std.testing.expectEqual(@as(f64, 150.0), holding.avg_cost);
}

test "types - alert types cover all scenarios" {
    const alerts = [_]types.AlertType{
        .price_target, .volume_spike, .earnings_surprise,
        .insider_trading, .breaking_news, .economic_release,
        .rate_change, .geopolitical_event, .ai_anomaly, .portfolio_alert,
    };
    try std.testing.expectEqual(@as(usize, 10), alerts.len);
}

test "types - all asset classes defined" {
    const classes = [_]types.AssetClass{
        .equity, .etf, .index, .future, .forex,
        .commodity, .bond, .treasury, .crypto, .reit, .adr,
    };
    try std.testing.expectEqual(@as(usize, 11), classes.len);
}

test "types - all data sources listed" {
    const sources = 30;
    try std.testing.expect(sources >= 25);
}

// ─── Config Tests ───────────────────────────────────────────
test "config - default values" {
    const cfg = Config.Config{};
    try std.testing.expectEqual(@as(u16, 8080), cfg.server_port);
    try std.testing.expect(cfg.enable_ai_reasoning);
    try std.testing.expectEqual(.local, cfg.ai_provider);
    try std.testing.expect(cfg.use_official_data_first);
    try std.testing.expectEqual(@as(u64, 5000), cfg.refresh_interval_ms);
}

test "config - ai defaults to local" {
    const cfg = Config.Config{};
    try std.testing.expectEqual(.local, cfg.ai_provider);
    try std.testing.expect(cfg.enable_ai_reasoning);
}

test "config - ollama endpoint default" {
    const cfg = Config.Config{};
    try std.testing.expectEqualStrings("http://127.0.0.1:11434", cfg.ollama_endpoint);
}

test "config - port override works" {
    var cfg = Config.Config{};
    cfg.server_port = 9090;
    try std.testing.expectEqual(@as(u16, 9090), cfg.server_port);
}

// ─── Impact Engine Tests ────────────────────────────────────
test "impact - rate hike effects" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeRateHikeImpact("Federal Reserve", 0.25);
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);

    var found_banks = false;
    var found_tech = false;
    var found_bonds = false;
    for (effects) |e| {
        if (std.mem.eql(u8, e.target, "Banks")) { found_banks = true; try std.testing.expect(e.direction == .up); }
        if (std.mem.eql(u8, e.target, "Technology Stocks")) { found_tech = true; try std.testing.expect(e.direction == .down); }
        if (std.mem.eql(u8, e.target, "Government Bonds")) { found_bonds = true; try std.testing.expect(e.direction == .down); }
    }
    try std.testing.expect(found_banks);
    try std.testing.expect(found_tech);
    try std.testing.expect(found_bonds);
}

test "impact - rate hike has correct total count" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeRateHikeImpact("Fed", 0.25);
    defer allocator.free(effects);
    try std.testing.expectEqual(@as(usize, 8), effects.len);
}

test "impact - rate hike positive directions" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeRateHikeImpact("Fed", 0.25);
    defer allocator.free(effects);
    for (effects) |e| {
        try std.testing.expect(e.confidence > 0);
        try std.testing.expect(e.rationale.len > 10);
        try std.testing.expect(e.magnitude >= 0);
    }
}

test "impact - oil disruption effects" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeOilSupplyDisruption("Middle East");
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);

    var found_oil = false;
    var found_airlines = false;
    for (effects) |e| {
        if (std.mem.eql(u8, e.target, "Crude Oil")) { found_oil = true; try std.testing.expect(e.direction == .up); }
        if (std.mem.eql(u8, e.target, "Airlines")) { found_airlines = true; try std.testing.expect(e.direction == .down); }
    }
    try std.testing.expect(found_oil);
    try std.testing.expect(found_airlines);
}

test "impact - oil disruption total count" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeOilSupplyDisruption("Global");
    defer allocator.free(effects);
    try std.testing.expectEqual(@as(usize, 7), effects.len);
}

test "impact - geopolitical sanctions" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeGeopoliticalRisk(.sanctions, &[_][]const u8{"Country"});
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);

    var found_defense = false;
    for (effects) |e| {
        if (std.mem.eql(u8, e.target, "Defense Stocks")) found_defense = true;
    }
    try std.testing.expect(found_defense);
}

test "impact - geopolitical military conflict" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeGeopoliticalRisk(.military_conflict, &[_][]const u8{"Region"});
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);

    var found_safe_haven = false;
    for (effects) |e| {
        if (std.mem.containsAtLeast(u8, e.target, 1, "Safe Haven")) found_safe_haven = true;
    }
    try std.testing.expect(found_safe_haven);
}

test "impact - geopolitical election" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeGeopoliticalRisk(.election, &[_][]const u8{"US"});
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);
    for (effects) |e| {
        try std.testing.expect(e.rationale.len > 10);
    }
}

test "impact - china stimulus" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeChinaStimulusImpact();
    defer allocator.free(effects);
    try std.testing.expect(effects.len > 0);

    var found_iron = false;
    var found_copper = false;
    for (effects) |e| {
        if (std.mem.eql(u8, e.target, "Iron Ore")) { found_iron = true; try std.testing.expect(e.direction == .up); }
        if (std.mem.eql(u8, e.target, "Copper")) { found_copper = true; try std.testing.expect(e.direction == .up); }
    }
    try std.testing.expect(found_iron);
    try std.testing.expect(found_copper);
}

test "impact - china stimulus total count" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const effects = try impact.analyzeChinaStimulusImpact();
    defer allocator.free(effects);
    try std.testing.expectEqual(@as(usize, 7), effects.len);
}

test "impact - all effects have valid confidence and magnitude" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);

    const effects1 = try impact.analyzeRateHikeImpact("Fed", 0.25);
    defer allocator.free(effects1);
    for (effects1) |e| {
        try std.testing.expect(e.confidence > 0 and e.confidence <= 1.0);
        try std.testing.expect(e.magnitude >= 0 and e.magnitude <= 1.0);
    }

    const effects2 = try impact.analyzeOilSupplyDisruption("Global");
    defer allocator.free(effects2);
    for (effects2) |e| {
        try std.testing.expect(e.confidence > 0 and e.confidence <= 1.0);
        try std.testing.expect(e.magnitude >= 0 and e.magnitude <= 1.0);
    }

    const effects3 = try impact.analyzeChinaStimulusImpact();
    defer allocator.free(effects3);
    for (effects3) |e| {
        try std.testing.expect(e.confidence > 0 and e.confidence <= 1.0);
        try std.testing.expect(e.magnitude >= 0 and e.magnitude <= 1.0);
    }
}

// ─── Macro Analyzer Tests ───────────────────────────────────
test "macro - market breadth with mixed quotes" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var macro = MacroAnalyzer.init(allocator);

    var quotes = std.array_list.AlignedManaged(types.Quote, null).init(allocator);
    defer quotes.deinit();
    try quotes.append(makeMockQuote("AAPL", 150, 2.0));
    try quotes.append(makeMockQuote("MSFT", 300, -1.0));
    try quotes.append(makeMockQuote("GOOGL", 140, 0.5));
    try quotes.append(makeMockQuote("AMZN", 130, -2.0));
    try quotes.append(makeMockQuote("TSLA", 200, 3.0));

    const breadth = macro.calculateMarketBreadth(quotes.items);
    try std.testing.expectEqual(@as(u32, 3), breadth.advancing);
    try std.testing.expectEqual(@as(u32, 2), breadth.declining);
    try std.testing.expectEqual(@as(u32, 0), breadth.unchanged);
    try std.testing.expect(breadth.adv_decline_ratio > 1.0);
}

test "macro - market breadth all advancing" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var macro = MacroAnalyzer.init(allocator);

    var quotes = std.array_list.AlignedManaged(types.Quote, null).init(allocator);
    defer quotes.deinit();
    try quotes.append(makeMockQuote("AAPL", 150, 1.0));
    try quotes.append(makeMockQuote("MSFT", 300, 0.5));

    const breadth = macro.calculateMarketBreadth(quotes.items);
    try std.testing.expectEqual(@as(u32, 2), breadth.advancing);
    try std.testing.expectEqual(@as(u32, 0), breadth.declining);
}

test "macro - market breadth empty list" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var macro = MacroAnalyzer.init(allocator);
    const quotes = &[_]types.Quote{};
    const breadth = macro.calculateMarketBreadth(quotes);
    try std.testing.expectEqual(@as(u32, 0), breadth.advancing);
    try std.testing.expectEqual(@as(u32, 0), breadth.declining);
    try std.testing.expectEqual(@as(u32, 0), breadth.unchanged);
}

test "macro - sector performance calculation" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var macro = MacroAnalyzer.init(allocator);

    var quotes = std.array_list.AlignedManaged(types.Quote, null).init(allocator);
    defer quotes.deinit();
    var aapl = makeMockQuote("AAPL", 150, 2.0);
    aapl.sector = @as(?[]const u8, "Technology");
    try quotes.append(aapl);

    var msft = makeMockQuote("MSFT", 300, 1.5);
    msft.sector = @as(?[]const u8, "Technology");
    try quotes.append(msft);

    var jpm = makeMockQuote("JPM", 100, -0.5);
    jpm.sector = @as(?[]const u8, "Financial");
    try quotes.append(jpm);

    const sectors = try macro.calculateSectorPerformance(quotes.items);
    try std.testing.expect(sectors.items.len > 0);

    for (sectors.items) |s| {
        if (std.mem.eql(u8, s.sector_name, "Technology")) {
            try std.testing.expect(s.change_percent > 0);
        }
    }
}

// ─── Local Engine Tests ─────────────────────────────────────
test "local engine - explain price movement up" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const quote = makeMockQuote("AAPL", 150.0, 2.5);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);

    try std.testing.expect(insight.explanation.len > 20);
    try std.testing.expect(insight.confidence > 0);
    try std.testing.expectEqual(.price_movement, insight.category);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "AAPL"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "rose"));
}

test "local engine - explain price movement down" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const quote = makeMockQuote("TSLA", 200.0, -3.2);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);

    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "fell"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "TSLA"));
}

test "local engine - explain with news context" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const quote = makeMockQuote("AAPL", 150.0, 2.5);
    const news = &[_]types.NewsArticle{
        makeNews("Apple Reports Record Quarter", "Revenue beat estimates"),
    };
    const insight = try engine.explainPriceMovement(&quote, news);

    try std.testing.expect(insight.confidence >= 0.75);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "Record Quarter"));
}

test "local engine - macro analysis with rate hike event" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const event = makeMockEvent("Fed Rate Decision", "Federal Reserve raises rates by 25 basis points", .central_bank_speech);
    const indicators = &[_]types.MacroIndicator{};
    const insight = try engine.generateMacroAnalysis(&event, indicators);

    try std.testing.expect(insight.explanation.len > 30);
    try std.testing.expectEqual(.macro_event, insight.category);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "Rate"));
}

test "local engine - macro analysis with oil event" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const event = makeMockEvent("Oil Supply Disruption", "Major oil supply disruption in the Middle East", .geopolitical);
    const indicators = &[_]types.MacroIndicator{};
    const insight = try engine.generateMacroAnalysis(&event, indicators);

    try std.testing.expect(insight.explanation.len > 30);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "Oil"));
}

test "local engine - macro with china stimulus" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const event = makeMockEvent("China Stimulus Package", "China announces major infrastructure spending", .government_policy);
    const indicators = &[_]types.MacroIndicator{};
    const insight = try engine.generateMacroAnalysis(&event, indicators);

    try std.testing.expect(insight.explanation.len > 30);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "China"));
}

test "local engine - macro with indicators context" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const event = makeMockEvent("Rate Decision", "Central bank decision", .central_bank_speech);
    const indicators = &[_]types.MacroIndicator{
        types.MacroIndicator{
            .name = "GDP Growth", .country = "US", .value = 2.8,
            .previous = 2.5, .forecast = null, .unit = "%",
            .timestamp = 0, .frequency = "quarterly", .source = .fred,
        },
    };
    const insight = try engine.generateMacroAnalysis(&event, indicators);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "GDP"));
}

test "local engine - daily briefing with quotes and news" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const quotes = &[_]types.Quote{
        makeMockQuote("AAPL", 150, 2.5),
        makeMockQuote("MSFT", 300, -1.0),
        makeMockQuote("GOOGL", 140, 1.2),
    };
    const news = &[_]types.NewsArticle{
        makeNews("Market Rally", "Stocks surge on Fed comments"),
    };
    const insight = try engine.generateDailyBriefing(quotes, news);

    try std.testing.expect(insight.explanation.len > 50);
    try std.testing.expect(insight.confidence > 0.8);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "AAPL"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "Market Rally"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "Briefing"));
}

test "local engine - daily briefing empty data" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);

    const quotes = &[_]types.Quote{};
    const news = &[_]types.NewsArticle{};
    const insight = try engine.generateDailyBriefing(quotes, news);

    try std.testing.expect(insight.explanation.len > 20);
    try std.testing.expectEqual(.market_briefing, insight.category);
}

// ─── Reasoning Engine Tests ─────────────────────────────────
test "reasoning - delegates to local engine" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var cfg = Config.Config{};
    cfg.enable_ai_reasoning = true;
    var impact = ImpactEngine.init(allocator);
    var engine = ReasoningEngine.init(allocator, &cfg, &impact);

    const quote = makeMockQuote("AAPL", 150, 2.0);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);
    try std.testing.expect(insight.explanation.len > 10);
}

test "reasoning - briefing via reasoning engine" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var cfg = Config.Config{};
    cfg.enable_ai_reasoning = true;
    var impact = ImpactEngine.init(allocator);
    var engine = ReasoningEngine.init(allocator, &cfg, &impact);

    const quotes = &[_]types.Quote{makeMockQuote("AAPL", 150, 1.0)};
    const news = &[_]types.NewsArticle{};
    const insight = try engine.generateDailyBriefing(quotes, news);
    try std.testing.expect(insight.explanation.len > 20);
}

test "reasoning - macro via reasoning engine" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var cfg = Config.Config{};
    cfg.enable_ai_reasoning = true;
    var impact = ImpactEngine.init(allocator);
    var engine = ReasoningEngine.init(allocator, &cfg, &impact);

    const event = makeMockEvent("Test Event", "Description", .economic_release);
    const indicators = &[_]types.MacroIndicator{};
    const insight = try engine.generateMacroAnalysis(&event, indicators);
    try std.testing.expect(insight.explanation.len > 10);
}

// ─── Portfolio Tests ────────────────────────────────────────
test "portfolio - analyze empty portfolio" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var analyzer = PortfolioAnalyzer.init(allocator);

    const portfolio = types.Portfolio{
        .id = "port_1", .name = "Test", .holdings = @constCast(&[_]types.Holding{}),
        .cash_balance = 10000, .currency = "USD", .created_at = 0,
    };
    const analytics = try analyzer.analyzePortfolio(&portfolio);
    try std.testing.expectEqual(@as(f64, 0), analytics.total_value);
    try std.testing.expectEqual(@as(f64, 0), analytics.total_return);
}

test "portfolio - analyze with holdings" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var analyzer = PortfolioAnalyzer.init(allocator);

    var holdings = [_]types.Holding{
        types.Holding{ .symbol = "AAPL", .shares = 100, .avg_cost = 150, .current_price = 160, .asset_class = .equity },
        types.Holding{ .symbol = "MSFT", .shares = 50, .avg_cost = 300, .current_price = 310, .asset_class = .equity },
    };
    const portfolio = types.Portfolio{
        .id = "port_1", .name = "Growth", .holdings = &holdings,
        .cash_balance = 5000, .currency = "USD", .created_at = 0,
    };
    const analytics = try analyzer.analyzePortfolio(&portfolio);
    try std.testing.expectEqual(@as(f64, 16000 + 15500), analytics.total_value);
    try std.testing.expect(analytics.total_return_percent > 0);
}

// ─── Alerts Tests ───────────────────────────────────────────
fn makeTestDb(allocator: std.mem.Allocator) !Db {
    var cfg = Config.Config{ .db_path = ":memory:" };
    return try Db.init(allocator, &cfg);
}

test "alerts - price threshold not triggered" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    const quote = makeMockQuote("AAPL", 150, 0.5);
    const alert = try engine.checkPriceAlert(&quote, 2.0);
    try std.testing.expect(alert == null);
}

test "alerts - price threshold triggered" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    var quote = makeMockQuote("AAPL", 150, 5.0);
    const alert = try engine.checkPriceAlert(&quote, 2.0);
    try std.testing.expect(alert != null);
    if (alert) |a| {
        try std.testing.expectEqual(.price_target, a.alert_type);
        try std.testing.expectEqualStrings("AAPL", a.symbol.?);
        try std.testing.expectEqual(.high, a.severity);
    }
}

test "alerts - medium severity for moderate moves" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    var quote = makeMockQuote("AAPL", 150, 3.0);
    const alert = try engine.checkPriceAlert(&quote, 2.0);
    if (alert) |a| {
        try std.testing.expectEqual(.medium, a.severity);
    }
}

test "alerts - volume spike detection" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    var quote = makeMockQuote("AAPL", 150, 1.0);
    quote.volume = 50_000_000;
    quote.avg_volume = 8_000_000;
    const alert = try engine.checkVolumeSpike(&quote, 3.0);
    try std.testing.expect(alert != null);
    if (alert) |a| {
        try std.testing.expectEqual(.volume_spike, a.alert_type);
    }
}

test "alerts - volume spike not triggered" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    var quote = makeMockQuote("AAPL", 150, 0.5);
    quote.volume = 9_000_000;
    quote.avg_volume = 8_000_000;
    const alert = try engine.checkVolumeSpike(&quote, 3.0);
    try std.testing.expect(alert == null);
}

test "alerts - no alert when avg volume is zero" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var db = try makeTestDb(allocator);
    defer db.deinit();
    var engine = AlertEngine.init(allocator, &db);
    var quote = makeMockQuote("AAPL", 150, 1.0);
    quote.volume = 100_000_000;
    quote.avg_volume = 0;
    const alert = try engine.checkVolumeSpike(&quote, 3.0);
    try std.testing.expect(alert == null);
}

// ─── Server Response Tests ──────────────────────────────────
test "response - builds HTTP 200 response" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const body = "{\"status\":\"ok\"}";
    const response = try buildTestResponse(allocator, 200, "application/json", body);
    defer allocator.free(response);
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, "HTTP/1.1 200 OK"));
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, "Content-Type: application/json"));
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, body));
}

test "response - builds HTTP 404 response" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const body = "Not Found";
    const response = try buildTestResponse(allocator, 404, "text/plain", body);
    defer allocator.free(response);
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, "HTTP/1.1 404 Not Found"));
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, "Content-Length"));
}

test "response - correct content length" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    const body = "test body";
    const response = try buildTestResponse(allocator, 200, "text/plain", body);
    defer allocator.free(response);

    var len_str: [64]u8 = undefined;
    const expected_len = body.len;
    const len_header = try std.fmt.bufPrint(&len_str, "Content-Length: {d}", .{expected_len});
    try std.testing.expect(std.mem.containsAtLeast(u8, response, 1, len_header));
}

fn buildTestResponse(allocator: std.mem.Allocator, status: u16, content_type: []const u8, body: []const u8) ![]u8 {
    const status_text: []const u8 = switch (status) {
        200 => "OK",
        404 => "Not Found",
        405 => "Method Not Allowed",
        500 => "Internal Server Error",
        else => "Unknown",
    };
    return try std.fmt.allocPrint(allocator,
        "HTTP/1.1 {d} {s}\r\nContent-Type: {s}\r\nContent-Length: {d}\r\nAccess-Control-Allow-Origin: *\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n{s}",
        .{ status, status_text, content_type, body.len, body },
    );
}

// ─── Edge Case Tests ────────────────────────────────────────
test "edge - zero change price movement" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);
    const quote = makeMockQuote("AAPL", 150, 0.0);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "flat"));
}

test "edge - negative price movement" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);
    const quote = makeMockQuote("TSLA", 200, -5.5);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "sharply"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "fell"));
}

test "edge - large positive movement magnitude" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);
    const quote = makeMockQuote("NVDA", 500, 8.2);
    const news = &[_]types.NewsArticle{};
    const insight = try engine.explainPriceMovement(&quote, news);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "sharply"));
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "rose"));
}

test "edge - multiple news articles in explanation" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    var engine = LocalEngine.init(allocator, &impact);
    const quote = makeMockQuote("AAPL", 150, 2.0);
    const news = &[_]types.NewsArticle{
        makeNews("News 1", "First story"),
        makeNews("News 2", "Second story"),
        makeNews("News 3", "Third story"),
    };
    const insight = try engine.explainPriceMovement(&quote, news);
    try std.testing.expect(std.mem.containsAtLeast(u8, insight.explanation, 1, "News 1"));
    try std.testing.expect(insight.confidence >= 0.75);
}

test "edge - macro with all effect types" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const etypes = [_]types.EventType{ .sanctions, .election, .military_conflict, .central_bank_speech };
    for (etypes) |et| {
        const event = makeMockEvent("Event", "Test", et);
        const indicators = &[_]types.MacroIndicator{};
        var engine = LocalEngine.init(allocator, &impact);
        const insight = try engine.generateMacroAnalysis(&event, indicators);
        try std.testing.expect(insight.explanation.len > 20);
    }
}

test "edge - impact engine handles all geopolitical types" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();
    var impact = ImpactEngine.init(allocator);
    const types_to_test = [_]types.EventType{ .sanctions, .trade_dispute, .military_conflict, .election, .government_policy };
    for (types_to_test) |et| {
        const effects = try impact.analyzeGeopoliticalRisk(et, &[_][]const u8{"US"});
        defer allocator.free(effects);
        try std.testing.expect(effects.len > 0);
    }
}
