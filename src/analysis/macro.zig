const std = @import("std");
const types = @import("../types.zig");

allocator: std.mem.Allocator,

pub const MacroAnalyzer = @This();

pub fn init(allocator: std.mem.Allocator) MacroAnalyzer {
    return MacroAnalyzer{ .allocator = allocator };
}

pub fn calculateMarketBreadth(self: *MacroAnalyzer, quotes: []const types.Quote) types.MarketBreadth {
    _ = self;
    var advancing: u32 = 0;
    var declining: u32 = 0;
    var unchanged: u32 = 0;

    for (quotes) |q| {
        if (q.change > 0) advancing += 1
        else if (q.change < 0) declining += 1
        else unchanged += 1;
    }

    const ratio = if (declining > 0) @as(f64, @floatFromInt(advancing)) / @as(f64, @floatFromInt(declining)) else @as(f64, @floatFromInt(advancing));

    return types.MarketBreadth{
        .advancing = advancing,
        .declining = declining,
        .unchanged = unchanged,
        .new_highs = 0,
        .new_lows = 0,
        .adv_decline_ratio = ratio,
    };
}

pub fn calculateSectorPerformance(self: *MacroAnalyzer, quotes: []const types.Quote) !std.array_list.AlignedManaged(types.SectorPerformance, null) {
    var sector_map = std.StringHashMap(std.array_list.AlignedManaged(*const types.Quote, null)).init(self.allocator);
    defer {
        var iter = sector_map.iterator();
        while (iter.next()) |entry| {
            entry.value_ptr.deinit();
        }
        sector_map.deinit();
    }

    for (quotes) |*q| {
        const key = q.sector orelse "Unknown";
        if (!sector_map.contains(key)) {
            sector_map.put(try self.allocator.dupe(u8, key), std.array_list.AlignedManaged(*const types.Quote, null).init(self.allocator)) catch {};
        }
        if (sector_map.getPtr(key)) |list| {
            list.append(q) catch {};
        }
    }

    var sectors = std.array_list.AlignedManaged(types.SectorPerformance, null).init(self.allocator);
    var iter = sector_map.iterator();
    while (iter.next()) |entry| {
        const list = entry.value_ptr.*;
        var total_change: f64 = 0;
        var total_vol: u64 = 0;
        var adv: u32 = 0;
        var dec: u32 = 0;
        var unc: u32 = 0;
        var best: f64 = -999;
        var worst: f64 = 999;
        var best_sym: ?[]const u8 = null;
        var worst_sym: ?[]const u8 = null;

        for (list.items) |q| {
            total_change += q.change_percent;
            total_vol += q.volume;
            if (q.change > 0) adv += 1 else if (q.change < 0) dec += 1 else unc += 1;
            if (q.change_percent > best) { best = q.change_percent; best_sym = q.symbol; }
            if (q.change_percent < worst) { worst = q.change_percent; worst_sym = q.symbol; }
        }

        const avg_change = if (list.items.len > 0) total_change / @as(f64, @floatFromInt(list.items.len)) else 0;

        sectors.append(types.SectorPerformance{
            .sector_name = entry.key_ptr.*,
            .change_percent = avg_change,
            .total_volume = total_vol,
            .advancing = adv,
            .declining = dec,
            .unchanged = unc,
            .top_performer = best_sym,
            .worst_performer = worst_sym,
        }) catch {};
    }

    return sectors;
}
