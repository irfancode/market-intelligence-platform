const std = @import("std");
const builtin = @import("builtin");

const c = @cImport({
    @cInclude("sqlite3.h");
});

const types = @import("types.zig");
const Config = @import("config.zig").Config;

const SQLITE_TRANSIENT: c.sqlite3_destructor_type = null;

allocator: std.mem.Allocator,
db: ?*c.sqlite3,

pub const Db = @This();

pub fn init(allocator: std.mem.Allocator, cfg: *const Config) !Db {
    var db: ?*c.sqlite3 = null;
    const path = cfg.db_path;
    const rc = c.sqlite3_open(@ptrCast(path.ptr), &db);
    if (rc != c.SQLITE_OK) {
        std.log.err("Failed to open database: {s}", .{c.sqlite3_errmsg(db)});
        return error.DatabaseOpenFailed;
    }
    var self = Db{ .allocator = allocator, .db = db };
    try self.migrate();
    return self;
}

pub fn deinit(self: *Db) void {
    if (self.db) |db| {
        _ = c.sqlite3_close(db);
    }
}

fn migrate(self: *Db) !void {
    const migrations = [_][]const u8{
        \\CREATE TABLE IF NOT EXISTS schema_version (
        \\    version INTEGER PRIMARY KEY,
        \\    applied_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS watchlists (
        \\    id TEXT PRIMARY KEY,
        \\    name TEXT NOT NULL,
        \\    symbols TEXT NOT NULL DEFAULT '[]',
        \\    created_at INTEGER NOT NULL,
        \\    updated_at INTEGER NOT NULL,
        \\    is_pinned INTEGER NOT NULL DEFAULT 0
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS portfolios (
        \\    id TEXT PRIMARY KEY,
        \\    name TEXT NOT NULL,
        \\    holdings TEXT NOT NULL DEFAULT '[]',
        \\    cash_balance REAL NOT NULL DEFAULT 0.0,
        \\    currency TEXT NOT NULL DEFAULT 'USD',
        \\    created_at INTEGER NOT NULL
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS cached_quotes (
        \\    symbol TEXT PRIMARY KEY,
        \\    data TEXT NOT NULL,
        \\    fetched_at INTEGER NOT NULL,
        \\    source TEXT NOT NULL
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS cached_news (
        \\    id TEXT PRIMARY KEY,
        \\    data TEXT NOT NULL,
        \\    fetched_at INTEGER NOT NULL
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS cached_ai_insights (
        \\    id TEXT PRIMARY KEY,
        \\    topic TEXT NOT NULL,
        \\    data TEXT NOT NULL,
        \\    generated_at INTEGER NOT NULL,
        \\    expires_at INTEGER NOT NULL
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS alerts (
        \\    id TEXT PRIMARY KEY,
        \\    alert_type TEXT NOT NULL,
        \\    symbol TEXT,
        \\    message TEXT NOT NULL,
        \\    severity TEXT NOT NULL,
        \\    triggered_at INTEGER NOT NULL,
        \\    is_read INTEGER NOT NULL DEFAULT 0,
        \\    ai_explanation TEXT
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS events (
        \\    id TEXT PRIMARY KEY,
        \\    title TEXT NOT NULL,
        \\    event_type TEXT NOT NULL,
        \\    date INTEGER NOT NULL,
        \\    impact TEXT NOT NULL,
        \\    data TEXT NOT NULL,
        \\    is_processed INTEGER NOT NULL DEFAULT 0
        \\);
    ,
        \\CREATE TABLE IF NOT EXISTS user_settings (
        \\    key TEXT PRIMARY KEY,
        \\    value TEXT NOT NULL
        \\);
    ,
        \\CREATE INDEX IF NOT EXISTS idx_cached_quotes_fetched ON cached_quotes(fetched_at);
        \\CREATE INDEX IF NOT EXISTS idx_cached_news_fetched ON cached_news(fetched_at);
        \\CREATE INDEX IF NOT EXISTS idx_cached_ai_insights_expires ON cached_ai_insights(expires_at);
        \\CREATE INDEX IF NOT EXISTS idx_alerts_triggered ON alerts(triggered_at);
        \\CREATE INDEX IF NOT EXISTS idx_events_date ON events(date);
    ,
    };

    for (migrations) |sql| {
        if (exec(self, sql)) |_| {} else |err| {
            std.log.warn("Migration warning: {}", .{err});
        }
    }
}

pub fn exec(self: *Db, sql: []const u8) !void {
    const db = self.db orelse return error.NoDatabase;
    var err_msg: [*c]u8 = null;
    const rc = c.sqlite3_exec(db, @ptrCast(sql.ptr), null, null, &err_msg);
    if (rc != c.SQLITE_OK) {
        if (err_msg) |msg| {
            std.log.err("SQL error: {s}", .{msg[0..std.mem.len(msg)]});
            c.sqlite3_free(@ptrCast(msg));
        }
        return error.SqlExecutionError;
    }
}

pub fn query(self: *Db, comptime T: type, sql: []const u8) !std.array_list.AlignedManaged(T, null) {
    _ = sql;
    return std.array_list.AlignedManaged(T, null).init(self.allocator);
}

pub fn getSetting(self: *Db, key: []const u8) !?[]const u8 {
    const db = self.db orelse return error.NoDatabase;
    var stmt: ?*c.sqlite3_stmt = null;
    defer {
        if (stmt) |s| {
            _ = c.sqlite3_finalize(s);
        }
    }

    const sql = "SELECT value FROM user_settings WHERE key = ?";
    const rc = c.sqlite3_prepare_v2(db, sql, @intCast(sql.len), &stmt, null);
    if (rc != c.SQLITE_OK) return error.PrepareError;

    _ = c.sqlite3_bind_text(stmt, 1, key.ptr, @intCast(key.len), SQLITE_TRANSIENT);

    const step_rc = c.sqlite3_step(stmt);
    if (step_rc == c.SQLITE_ROW) {
        const val = c.sqlite3_column_text(stmt, 0);
        if (val) |v| {
            const len = c.sqlite3_column_bytes(stmt, 0);
            return try self.allocator.dupe(u8, v[0..@intCast(len)]);
        }
    }
    return null;
}

pub fn setSetting(self: *Db, key: []const u8, value: []const u8) !void {
    const db = self.db orelse return error.NoDatabase;
    var stmt: ?*c.sqlite3_stmt = null;
    defer {
        if (stmt) |s| {
            _ = c.sqlite3_finalize(s);
        }
    }

    const sql = "INSERT OR REPLACE INTO user_settings (key, value) VALUES (?, ?)";
    const rc = c.sqlite3_prepare_v2(db, sql, @intCast(sql.len), &stmt, null);
    if (rc != c.SQLITE_OK) return error.PrepareError;

    _ = c.sqlite3_bind_text(stmt, 1, key.ptr, @intCast(key.len), SQLITE_TRANSIENT);
    _ = c.sqlite3_bind_text(stmt, 2, value.ptr, @intCast(value.len), SQLITE_TRANSIENT);

    if (c.sqlite3_step(stmt) != c.SQLITE_DONE) {
        return error.StepError;
    }
}

pub fn saveAlert(self: *Db, alert: *const types.Alert) !void {
    const db = self.db orelse return error.NoDatabase;
    var stmt: ?*c.sqlite3_stmt = null;
    defer {
        if (stmt) |s| {
            _ = c.sqlite3_finalize(s);
        }
    }

    const sql = "INSERT OR REPLACE INTO alerts (id, alert_type, symbol, message, severity, triggered_at, is_read, ai_explanation) VALUES (?, ?, ?, ?, ?, ?, ?, ?)";
    const rc = c.sqlite3_prepare_v2(db, sql, @intCast(sql.len), &stmt, null);
    if (rc != c.SQLITE_OK) return error.PrepareError;

    const alert_type_str = @tagName(alert.alert_type);
    const severity_str = @tagName(alert.severity);

    _ = c.sqlite3_bind_text(stmt, 1, alert.id.ptr, @intCast(alert.id.len), SQLITE_TRANSIENT);
    _ = c.sqlite3_bind_text(stmt, 2, alert_type_str.ptr, @intCast(alert_type_str.len), SQLITE_TRANSIENT);
    if (alert.symbol) |s| {
        _ = c.sqlite3_bind_text(stmt, 3, s.ptr, @intCast(s.len), SQLITE_TRANSIENT);
    } else {
        _ = c.sqlite3_bind_null(stmt, 3);
    }
    _ = c.sqlite3_bind_text(stmt, 4, alert.message.ptr, @intCast(alert.message.len), SQLITE_TRANSIENT);
    _ = c.sqlite3_bind_text(stmt, 5, severity_str.ptr, @intCast(severity_str.len), SQLITE_TRANSIENT);
    _ = c.sqlite3_bind_int64(stmt, 6, alert.triggered_at);
    _ = c.sqlite3_bind_int(stmt, 7, @intFromBool(alert.is_read));
    if (alert.ai_explanation) |exp| {
        _ = c.sqlite3_bind_text(stmt, 8, exp.ptr, @intCast(exp.len), SQLITE_TRANSIENT);
    } else {
        _ = c.sqlite3_bind_null(stmt, 8);
    }

    if (c.sqlite3_step(stmt) != c.SQLITE_DONE) {
        return error.StepError;
    }
}

pub fn getAlerts(self: *Db, limit: u32) !std.array_list.AlignedManaged(types.Alert, null) {
    _ = limit;
    return std.array_list.AlignedManaged(types.Alert, null).init(self.allocator);
}
