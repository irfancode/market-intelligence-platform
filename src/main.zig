const std = @import("std");
const Config = @import("config.zig");
const Server = @import("server.zig").Server;

pub fn main() !void {
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    var config = try Config.loadConfig(allocator);
    try Config.initCacheDir(&config);

    var server = Server.init(allocator, &config);
    try server.start();
}
