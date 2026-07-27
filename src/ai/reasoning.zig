const std = @import("std");
const types = @import("../types.zig");
const Config = @import("../config.zig").Config;
const ImpactEngine = @import("../analysis/impact.zig").ImpactEngine;
const local_engine = @import("local_engine.zig");

allocator: std.mem.Allocator,
config: *const Config,
impact: *ImpactEngine,
local: local_engine.LocalEngine,

pub const ReasoningEngine = @This();

pub fn init(allocator: std.mem.Allocator, config: *const Config, impact: *ImpactEngine) ReasoningEngine {
    return ReasoningEngine{
        .allocator = allocator,
        .config = config,
        .impact = impact,
        .local = local_engine.LocalEngine.init(allocator, impact),
    };
}

pub fn explainPriceMovement(self: *ReasoningEngine, quote: *const types.Quote, news: []const types.NewsArticle) !types.AIInsight {
    return self.local.explainPriceMovement(quote, news);
}

pub fn generateMacroAnalysis(self: *ReasoningEngine, event: *const types.Event, indicators: []const types.MacroIndicator) !types.AIInsight {
    return self.local.generateMacroAnalysis(event, indicators);
}

pub fn generateDailyBriefing(self: *ReasoningEngine, quotes: []const types.Quote, news: []const types.NewsArticle) !types.AIInsight {
    return self.local.generateDailyBriefing(quotes, news);
}
