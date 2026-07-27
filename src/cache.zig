const std = @import("std");
const Config = @import("config.zig").Config;
const types = @import("types.zig");
const Db = @import("db.zig").Db;

allocator: std.mem.Allocator,
db: *Db,
config: *const Config,

pub const Cache = @This();

pub fn init(allocator: std.mem.Allocator, db: *Db, config: *const Config) Cache {
    return Cache{ .allocator = allocator, .db = db, .config = config };
}

pub fn getQuotes(self: *Cache) !std.ArrayList(types.Quote) {
    return std.ArrayList(types.Quote).init(self.allocator);
}

pub fn cacheQuote(self: *Cache, quote: *const types.Quote) !void {
    _ = self;
    _ = quote;
}

pub fn isStale(self: *Cache, timestamp: i64) bool {
    const now = std.time.timestamp();
    return (now - timestamp) > @as(i64, @intCast(self.config.cache_ttl_seconds));
}
