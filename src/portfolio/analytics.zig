const std = @import("std");
const types = @import("../types.zig");

allocator: std.mem.Allocator,

pub const PortfolioAnalyzer = @This();

pub fn init(allocator: std.mem.Allocator) PortfolioAnalyzer {
    return PortfolioAnalyzer{ .allocator = allocator };
}

pub fn analyzePortfolio(self: *PortfolioAnalyzer, portfolio: *const types.Portfolio) !types.PortfolioAnalytics {
    var total_value: f64 = 0;
    var total_cost: f64 = 0;
    var day_change: f64 = 0;
    var total_dividend_yield: f64 = 0;
    var holding_count: f64 = 0;

    var sector_map = std.StringHashMap(f64).init(self.allocator);
    defer sector_map.deinit();
    var geo_map = std.StringHashMap(f64).init(self.allocator);
    defer geo_map.deinit();
    var class_map = std.StringHashMap(f64).init(self.allocator);
    defer class_map.deinit();

    for (portfolio.holdings) |h| {
        const value = h.shares * h.current_price;
        const cost = h.shares * h.avg_cost;
        total_value += value;
        total_cost += cost;
        day_change += 0; // would need previous day prices
        total_dividend_yield += 0; // would need div data
        holding_count += 1;

        const class_name = @tagName(h.asset_class);
        const entry = class_map.getOrPut(class_name) catch continue;
        if (entry.found_existing) entry.value_ptr.* += value else entry.value_ptr.* = value;
    }

    const total_return = total_value - total_cost;
    const total_return_pct = if (total_cost > 0) (total_return / total_cost) * 100 else 0;

    var sector_alloc = std.array_list.AlignedManaged(types.Allocation, null).init(self.allocator);
    var iter = sector_map.iterator();
    while (iter.next()) |entry| {
        sector_alloc.append(types.Allocation{
            .name = entry.key_ptr.*,
            .percentage = (entry.value_ptr.* / total_value) * 100,
            .value = entry.value_ptr.*,
        }) catch {};
    }

    var geo_alloc = std.array_list.AlignedManaged(types.Allocation, null).init(self.allocator);
    var giter = geo_map.iterator();
    while (giter.next()) |entry| {
        geo_alloc.append(types.Allocation{
            .name = entry.key_ptr.*,
            .percentage = (entry.value_ptr.* / total_value) * 100,
            .value = entry.value_ptr.*,
        }) catch {};
    }

    var class_alloc = std.array_list.AlignedManaged(types.Allocation, null).init(self.allocator);
    var citer = class_map.iterator();
    while (citer.next()) |entry| {
        class_alloc.append(types.Allocation{
            .name = entry.key_ptr.*,
            .percentage = (entry.value_ptr.* / total_value) * 100,
            .value = entry.value_ptr.*,
        }) catch {};
    }

    return types.PortfolioAnalytics{
        .total_value = total_value,
        .total_return = total_return,
        .total_return_percent = total_return_pct,
        .day_change = day_change,
        .day_change_percent = 0,
        .sector_allocation = try sector_alloc.toOwnedSlice(),
        .geographic_allocation = try geo_alloc.toOwnedSlice(),
        .asset_class_allocation = try class_alloc.toOwnedSlice(),
        .dividend_yield = total_dividend_yield / holding_count,
        .beta = null,
        .sharpe_ratio = null,
        .volatility = null,
    };
}
