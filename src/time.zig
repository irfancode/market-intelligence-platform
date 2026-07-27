const std = @import("std");
const c = @cImport({
    @cInclude("time.h");
});

pub fn now() i64 {
    return @as(i64, @intCast(c.time(null)));
}
