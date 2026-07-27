const std = @import("std");
const types = @import("../types.zig");
const ImpactEngine = @import("../analysis/impact.zig").ImpactEngine;
const time = @import("../time.zig");

allocator: std.mem.Allocator,
impact: *ImpactEngine,

pub const LocalEngine = @This();

pub fn init(allocator: std.mem.Allocator, impact: *ImpactEngine) LocalEngine {
    return LocalEngine{ .allocator = allocator, .impact = impact };
}

pub fn explainPriceMovement(self: *LocalEngine, quote: *const types.Quote, news: []const types.NewsArticle) !types.AIInsight {
    const direction = if (quote.change > 0) "rose" else if (quote.change < 0) "fell" else "was flat";
    const direction_upper = if (quote.change > 0) "up" else if (quote.change < 0) "down" else "flat";
    const abs_change = @abs(quote.change_percent);
    const magnitude = if (abs_change >= 5.0) "sharply"
        else if (abs_change >= 2.0) "significantly"
        else if (abs_change >= 1.0) "moderately"
        else "slightly";

    var explanation = std.array_list.AlignedManaged(u8, null).init(self.allocator);
    try explanation.print("{s} {s} {s} today, trading at ${d:.2}. ", .{ quote.symbol, direction, magnitude, quote.price });

    if (news.len > 0) {
        try explanation.print("The move follows: ", .{});
        for (news, 0..) |article, i| {
            if (i > 0) try explanation.print("; ", .{});
            try explanation.print("{s}", .{article.headline});
            if (i >= 2) { try explanation.print(".", .{}); break; }
        }
        try explanation.print(". ", .{});
    }

    try explanation.print("Trading volume was {s} at {d} shares. ", .{
        if (        @as(f64, @floatFromInt(quote.volume)) > @as(f64, @floatFromInt(quote.avg_volume)) * 1.5) "elevated" else "normal",
        quote.volume,
    });

    try explanation.print("Confidence in this analysis: {d:.0}%.", .{
        if (news.len > 0) @as(u8, 75) else @as(u8, 40),
    });

    return types.AIInsight{
        .id = try std.fmt.allocPrint(self.allocator, "local_{d}", .{time.now()}),
        .topic = try std.fmt.allocPrint(self.allocator, "Why {s} moved {s} {d:.2}%", .{ quote.symbol, direction_upper, abs_change }),
        .explanation = try explanation.toOwnedSlice(),
        .confidence = if (news.len > 0) 0.75 else 0.40,
        .affected_symbols = try self.allocator.dupe([]const u8, &[_][]const u8{quote.symbol}),
        .affected_sectors = &[_][]const u8{},
        .affected_regions = &[_][]const u8{},
        .first_order_effects = &[_]types.Effect{},
        .second_order_effects = &[_]types.Effect{},
        .historical_analogues = &[_]types.HistoricalAnalogue{},
        .supporting_sources = @constCast(&[_]types.DataSource{.yahoo}),
        .generated_at = time.now(),
        .category = .price_movement,
    };
}

pub fn generateMacroAnalysis(self: *LocalEngine, event: *const types.Event, indicators: []const types.MacroIndicator) !types.AIInsight {
    var explanation = std.array_list.AlignedManaged(u8, null).init(self.allocator);
    try explanation.print("Event: {s}. {s}\n\n", .{ event.title, event.description });

    if (indicators.len > 0) {
        try explanation.print("Economic Context:\n", .{});
        for (indicators) |ind| {
            try explanation.print("- {s} ({s}): {d}", .{ ind.name, ind.country, ind.value });
            if (ind.previous) |pv| {
                const trend = if (ind.value > pv) " (increasing)" else if (ind.value < pv) " (decreasing)" else " (unchanged)";
                try explanation.print("{s}", .{trend});
            }
            try explanation.print("\n", .{});
        }
    }

    var effects: []types.Effect = &[_]types.Effect{};
    if (std.mem.indexOf(u8, event.title, "Rate") != null or std.mem.indexOf(u8, event.title, "rate") != null) {
        effects = try self.impact.analyzeRateHikeImpact("Central Bank", 0.25);
    } else if (std.mem.indexOf(u8, event.title, "Oil") != null or std.mem.indexOf(u8, event.title, "oil") != null) {
        effects = try self.impact.analyzeOilSupplyDisruption("Global");
    } else if (std.mem.indexOf(u8, event.title, "China") != null or std.mem.indexOf(u8, event.title, "Stimulus") != null) {
        effects = try self.impact.analyzeChinaStimulusImpact();
    } else if (event.event_type == .sanctions or event.event_type == .election or event.event_type == .military_conflict) {
        const countries = &[_][]const u8{};
        effects = try self.impact.analyzeGeopoliticalRisk(event.event_type, countries);
    }

    if (effects.len > 0) {
        try explanation.print("\nMarket Impact:\n", .{});
        for (effects) |e| {
            const dir_str = if (e.direction == .up) "↑" else if (e.direction == .down) "↓" else "→";
            try explanation.print("{s} {s}: {s}\n", .{ dir_str, e.target, e.rationale });
        }
    }

    try explanation.print("\nData sources: FRED, BLS, ECB, IMF, World Bank", .{});

    return types.AIInsight{
        .id = try std.fmt.allocPrint(self.allocator, "macro_{d}", .{time.now()}),
        .topic = try self.allocator.dupe(u8, event.title),
        .explanation = try explanation.toOwnedSlice(),
        .confidence = if (effects.len > 0) 0.8 else 0.5,
        .affected_symbols = &[_][]const u8{},
        .affected_sectors = &[_][]const u8{},
        .affected_regions = &[_][]const u8{},
        .first_order_effects = effects,
        .second_order_effects = &[_]types.Effect{},
        .historical_analogues = &[_]types.HistoricalAnalogue{},
        .supporting_sources = @constCast(&[_]types.DataSource{.fred, .bls, .ecb, .imf, .world_bank}),
        .generated_at = time.now(),
        .category = .macro_event,
    };
}

pub fn generateDailyBriefing(self: *LocalEngine, quotes: []const types.Quote, news: []const types.NewsArticle) !types.AIInsight {
    var briefing = std.array_list.AlignedManaged(u8, null).init(self.allocator);

    try briefing.print("Daily Market Briefing\n", .{});
    try briefing.print("=====================\n\n", .{});

    if (quotes.len > 0) {
        var advancing: u32 = 0;
        var declining: u32 = 0;
        var best: f64 = -999;
        var worst: f64 = 999;
        var best_sym: []const u8 = "";
        var worst_sym: []const u8 = "";

        for (quotes) |q| {
            if (q.change > 0) advancing += 1 else if (q.change < 0) declining += 1;
            if (q.change_percent > best) { best = q.change_percent; best_sym = q.symbol; }
            if (q.change_percent < worst) { worst = q.change_percent; worst_sym = q.symbol; }
        }

        try briefing.print("Market Overview: {d} advancing, {d} declining\n", .{ advancing, declining });
        try briefing.print("Top Performer: {s} ({d:.2}%)\n", .{ best_sym, best });
        try briefing.print("Worst Performer: {s} ({d:.2}%)\n\n", .{ worst_sym, worst });

        try briefing.print("Key Movers:\n", .{});
        for (quotes[0..@min(quotes.len, 8)]) |q| {
            const dir = if (q.change > 0) "▲" else if (q.change < 0) "▼" else "—";
            try briefing.print("{s} {s}: ${d:.2} ({d:.2}%)\n", .{ dir, q.symbol, q.price, q.change_percent });
        }
        try briefing.print("\n", .{});
    }

    if (news.len > 0) {
        try briefing.print("Top Stories:\n", .{});
        for (news[0..@min(news.len, 8)]) |a| {
            try briefing.print("- {s}\n", .{a.headline});
        }
        try briefing.print("\n", .{});
    }

    try briefing.print("What to Watch:\n", .{});
    try briefing.print("- Monitor upcoming economic data releases\n", .{});
    try briefing.print("- Track central bank commentary for policy direction\n", .{});
    try briefing.print("- Watch geopolitical developments for market impact\n", .{});
    try briefing.print("- Key earnings reports this week\n", .{});
    try briefing.print("\n--- Briefing generated by Market Intelligence Platform Local AI Engine ---\n", .{});

    return types.AIInsight{
        .id = try std.fmt.allocPrint(self.allocator, "briefing_{d}", .{time.now()}),
        .topic = "Daily Market Briefing",
        .explanation = try briefing.toOwnedSlice(),
        .confidence = 0.85,
        .affected_symbols = &[_][]const u8{},
        .affected_sectors = &[_][]const u8{},
        .affected_regions = &[_][]const u8{},
        .first_order_effects = &[_]types.Effect{},
        .second_order_effects = &[_]types.Effect{},
        .historical_analogues = &[_]types.HistoricalAnalogue{},
        .supporting_sources = @constCast(&[_]types.DataSource{.finnhub, .yahoo, .fred}),
        .generated_at = time.now(),
        .category = .market_briefing,
    };
}
