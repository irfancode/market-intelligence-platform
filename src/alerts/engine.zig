const std = @import("std");
const types = @import("../types.zig");
const Db = @import("../db.zig").Db;
const time = @import("../time.zig");

allocator: std.mem.Allocator,
db: *Db,

pub const AlertEngine = @This();

pub fn init(allocator: std.mem.Allocator, db: *Db) AlertEngine {
    return AlertEngine{ .allocator = allocator, .db = db };
}

pub fn checkPriceAlert(self: *AlertEngine, quote: *const types.Quote, threshold_percent: f64) !?types.Alert {
    const abs_change = @abs(quote.change_percent);
    if (abs_change >= threshold_percent) {
        const alert = types.Alert{
            .id = try std.fmt.allocPrint(self.allocator, "alert_{d}", .{time.now()}),
            .alert_type = .price_target,
            .symbol = try self.allocator.dupe(u8, quote.symbol),
            .message = try std.fmt.allocPrint(self.allocator, "{s} moved {d:.2}% — exceeds {d:.1}% threshold", .{ quote.symbol, @as(f64, @floatCast(quote.change_percent)), threshold_percent }),
            .severity = if (abs_change >= 5.0) .high else if (abs_change >= 2.0) .medium else .low,
            .triggered_at = time.now(),
            .is_read = false,
            .ai_explanation = null,
        };
        try self.db.saveAlert(&alert);
        return alert;
    }
    return null;
}

pub fn checkVolumeSpike(self: *AlertEngine, quote: *const types.Quote, volume_multiplier: f64) !?types.Alert {
    if (quote.avg_volume == 0) return null;
    const ratio = @as(f64, @floatFromInt(quote.volume)) / @as(f64, @floatFromInt(quote.avg_volume));
    if (ratio >= volume_multiplier) {
        const alert = types.Alert{
            .id = try std.fmt.allocPrint(self.allocator, "vol_{d}", .{time.now()}),
            .alert_type = .volume_spike,
            .symbol = try self.allocator.dupe(u8, quote.symbol),
            .message = try std.fmt.allocPrint(self.allocator, "{s} volume {d:.1}x average — unusual activity detected", .{ quote.symbol, ratio }),
            .severity = if (ratio >= 5.0) .high else .medium,
            .triggered_at = time.now(),
            .is_read = false,
            .ai_explanation = null,
        };
        try self.db.saveAlert(&alert);
        return alert;
    }
    return null;
}
