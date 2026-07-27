const std = @import("std");
const Config = @import("../config.zig").Config;

pub fn queryLLM(allocator: std.mem.Allocator, http_client: *std.http.Client, config: *const Config, prompt: []const u8) ![]const u8 {
    _ = allocator;
    _ = http_client;
    _ = config;
    _ = prompt;
    return error.NotSupported;
}
