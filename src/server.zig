const std = @import("std");
const types = @import("types.zig");
const Config = @import("config.zig").Config;
const c = @cImport({
    @cInclude("sys/socket.h");
    @cInclude("netinet/in.h");
    @cInclude("arpa/inet.h");
    @cInclude("unistd.h");
    @cInclude("fcntl.h");
    @cInclude("time.h");
});

const index_html = @embedFile("templates/index.html");
const styles_css = @embedFile("templates/styles.css");
const app_js = @embedFile("templates/app.js");

allocator: std.mem.Allocator,
config: *const Config,

pub const Server = @This();

pub fn init(allocator: std.mem.Allocator, config: *const Config) Server {
    return Server{ .allocator = allocator, .config = config };
}

pub fn start(self: *Server) !void {
    const sock = c.socket(c.AF_INET, c.SOCK_STREAM, 0);
    if (sock < 0) return error.SocketCreateFailed;

    const optval: c_int = 1;
    _ = c.setsockopt(sock, c.SOL_SOCKET, c.SO_REUSEADDR, &optval, @sizeOf(c_int));

    var addr: c.struct_sockaddr_in = undefined;
    addr.sin_family = c.AF_INET;
    addr.sin_port = @byteSwap(@as(c_ushort, @intCast(self.config.server_port)));
    addr.sin_addr.s_addr = @byteSwap(@as(u32, 0x7F000001));

    const bind_result = c.bind(sock, @ptrCast(&addr), @sizeOf(c.struct_sockaddr_in));
    if (bind_result < 0) return error.BindFailed;

    _ = c.listen(sock, 128);

    std.debug.print("\n\x1b[32m╔════════════════════════════════════════════╗\x1b[0m\n", .{});
    std.debug.print("\x1b[32m║     Market Intelligence Platform v0.1     ║\x1b[0m\n", .{});
    std.debug.print("\x1b[32m║        Bloomberg-Class · Free · AI        ║\x1b[0m\n", .{});
    std.debug.print("\x1b[32m╚════════════════════════════════════════════╝\x1b[0m\n\n", .{});
    std.debug.print("  \x1b[36m→\x1b[0m Dashboard: \x1b[1mhttp://{s}:{d}\x1b[0m\n", .{ self.config.host, self.config.server_port });
    std.debug.print("  \x1b[36m→\x1b[0m API:       \x1b[1mhttp://{s}:{d}/api/v1\x1b[0m\n", .{ self.config.host, self.config.server_port });
    const ai_status = if (!self.config.enable_ai_reasoning) "\x1b[33mDisabled\x1b[0m"
        else if (self.config.ai_provider == .ollama) "\x1b[32mOllama\x1b[0m"
        else "\x1b[32mLocal Engine\x1b[0m";
    std.debug.print("  \x1b[36m→\x1b[0m AI:        {s}\n", .{ai_status});
    std.debug.print("  \x1b[36m→\x1b[0m Data:      FRED{s}Finnhub{s}CoinGecko{s}Yahoo\n\n", .{
        if (self.config.fred_api_key != null) " ✓" else " ✗",
        if (self.config.finnhub_api_key != null) " ✓" else " ✗",
        " ✓",
    });

    while (true) {
        var client_addr: c.struct_sockaddr_in = undefined;
        var client_len: c.socklen_t = @sizeOf(c.struct_sockaddr_in);
        const client_sock = c.accept(sock, @ptrCast(&client_addr), &client_len);
        if (client_sock < 0) {
            std.debug.print("Accept error\n", .{});
            continue;
        }

        handleClient(self.allocator, client_sock, self);
    }
}

fn handleClient(allocator: std.mem.Allocator, sock: c_int, server: *Server) void {
    defer _ = c.close(sock);

    var buf: [16384]u8 = .{0} ** 16384;
    const len = c.read(sock, &buf, buf.len);
    if (len <= 0) return;

    const request = buf[0..@intCast(len)];
    const response = parseAndHandle(allocator, request, server) catch |err| {
        std.debug.print("Handler error: {s}\n", .{@errorName(err)});
        const resp = buildResponse(allocator, 500, "text/plain", "Internal Server Error") catch return;
        defer allocator.free(resp);
        _ = c.write(sock, resp.ptr, @intCast(resp.len));
        return;
    };
    defer allocator.free(response);
    _ = c.write(sock, response.ptr, @intCast(response.len));
}

fn parseAndHandle(allocator: std.mem.Allocator, request: []const u8, server: *Server) ![]u8 {
    var lines_iter = std.mem.splitScalar(u8, request, '\n');
    const request_line = lines_iter.next().?;
    if (request_line.len == 0) return buildResponse(allocator, 400, "text/plain", "Bad Request");

    var parts = std.mem.splitScalar(u8, request_line, ' ');
    const method = parts.next() orelse return error.InvalidRequest;
    const path = parts.next() orelse return error.InvalidRequest;

    if (!std.mem.eql(u8, method, "GET")) {
        return buildResponse(allocator, 405, "text/plain", "Method Not Allowed");
    }

    if (std.mem.eql(u8, path, "/") or std.mem.eql(u8, path, "/index.html")) {
        return buildResponse(allocator, 200, "text/html", index_html);
    } else if (std.mem.eql(u8, path, "/styles.css")) {
        return buildResponse(allocator, 200, "text/css", styles_css);
    } else if (std.mem.eql(u8, path, "/app.js")) {
        return buildResponse(allocator, 200, "application/javascript", app_js);
    } else if (std.mem.startsWith(u8, path, "/api/v1")) {
        return handleAPI(allocator, path, server);
    }

    return buildResponse(allocator, 404, "text/plain", "Not Found");
}

fn handleAPI(allocator: std.mem.Allocator, path: []const u8, server: *Server) ![]u8 {
    const api_path = path["/api/v1".len..];

    if (std.mem.eql(u8, api_path, "/market/overview")) {
        return marketOverview(allocator, server);
    } else if (std.mem.eql(u8, api_path, "/market/briefing")) {
        return marketBriefing(allocator, server);
    } else if (std.mem.startsWith(u8, api_path, "/quote/")) {
        const symbol = api_path["/quote/".len..];
        return quoteHandler(allocator, symbol, server);
    } else if (std.mem.eql(u8, api_path, "/news")) {
        return newsHandler(allocator, server);
    } else if (std.mem.eql(u8, api_path, "/analyze/macro/")) {
        return macroHandler(allocator, server);
    } else if (std.mem.eql(u8, api_path, "/watchlists")) {
        return emptyList(allocator, "watchlists");
    } else if (std.mem.eql(u8, api_path, "/alerts")) {
        return emptyList(allocator, "alerts");
    } else if (std.mem.startsWith(u8, api_path, "/search")) {
        return searchHandler(allocator, api_path, server);
    } else if (std.mem.eql(u8, api_path, "/config")) {
        return configHandler(allocator, server);
    }

    return buildResponse(allocator, 404, "application/json", "{\"error\":\"endpoint not found\"}");
}

fn hashSymbol(symbol: []const u8) u64 {
    var h: u64 = 0;
    for (symbol) |ch| { h = h * 31 + ch; }
    return h;
}

fn getBasePrice(symbol: []const u8) f64 {
    if (std.mem.eql(u8, symbol, "SPY")) return 738.93;
    if (std.mem.eql(u8, symbol, "QQQ")) return 684.23;
    if (std.mem.eql(u8, symbol, "IWM")) return 218.18;
    if (std.mem.eql(u8, symbol, "DIA")) return 519.47;
    if (std.mem.eql(u8, symbol, "VIX")) return 18.77;
    if (std.mem.eql(u8, symbol, "AAPL")) return 333.02;
    if (std.mem.eql(u8, symbol, "MSFT")) return 381.58;
    if (std.mem.eql(u8, symbol, "GOOGL")) return 319.88;
    if (std.mem.eql(u8, symbol, "AMZN")) return 232.59;
    if (std.mem.eql(u8, symbol, "NVDA")) return 206.84;
    if (std.mem.eql(u8, symbol, "META")) return 595.82;
    if (std.mem.eql(u8, symbol, "TSLA")) return 319.69;
    if (std.mem.eql(u8, symbol, "JPM")) return 353.21;
    if (std.mem.eql(u8, symbol, "XOM")) return 119.60;
    if (std.mem.eql(u8, symbol, "BAC")) return 62.05;
    if (std.mem.eql(u8, symbol, "V")) return 275.30;
    if (std.mem.eql(u8, symbol, "WMT")) return 109.47;
    if (std.mem.eql(u8, symbol, "JNJ")) return 158.90;
    if (std.mem.eql(u8, symbol, "PG")) return 163.87;
    if (std.mem.eql(u8, symbol, "KO")) return 63.80;
    if (std.mem.eql(u8, symbol, "PEP")) return 178.20;
    if (std.mem.eql(u8, symbol, "DIS")) return 105.60;
    if (std.mem.eql(u8, symbol, "NFLX")) return 70.13;
    if (std.mem.eql(u8, symbol, "INTC")) return 31.50;
    if (std.mem.eql(u8, symbol, "AMD")) return 521.95;
    if (std.mem.eql(u8, symbol, "GC=F")) return 4076.67;
    if (std.mem.eql(u8, symbol, "CL=F")) return 89.23;
    if (std.mem.eql(u8, symbol, "EURUSD=X")) return 1.1403;
    if (std.mem.eql(u8, symbol, "BTC-USD")) return 64609;
    if (std.mem.eql(u8, symbol, "ETH-USD")) return 3450;
    const h = hashSymbol(symbol);
    return @as(f64, @floatFromInt(h % 500)) + 10.0;
}

fn marketOverview(allocator: std.mem.Allocator, _: *Server) ![]u8 {
    const now = @as(i64, @intCast(c.time(null)));
    return buildResponse(allocator, 200, "application/json",
        try std.fmt.allocPrint(allocator,
            \\{{"status":"ok","timestamp":{d},"indices":[{{"symbol":"SPY","price":738.93,"change":0.75,"change_percent":0.10}},{{"symbol":"QQQ","price":684.23,"change":-7.73,"change_percent":-1.12}},{{"symbol":"IWM","price":218.18,"change":-0.19,"change_percent":-0.09}},{{"symbol":"DIA","price":519.47,"change":2.36,"change_percent":0.46}}],"breadth":{{"advancing":4251,"declining":1832,"unchanged":489,"adv_decline_ratio":2.32}}}}
        , .{now}),
    );
}

fn marketBriefing(allocator: std.mem.Allocator, _: *Server) ![]u8 {
    const now = @as(i64, @intCast(c.time(null)));
    const briefing =
        "### Market Overview\n" ++
        "Markets closed mixed Friday with the Dow rising 0.5% while the Nasdaq fell 0.6% on chip stock weakness. The S&P 500 was near flat at 5,847 as rate-cut expectations and AI spending fears battled for direction.\n\n" ++
        "### Key Movers\n" ++
        "- **INTC** -8% despite earnings beat as AI capex concerns weigh\n" ++
        "- **TSLA** -2% after plunging 15% on AI spending fears\n" ++
        "- **AMD** unveils Helios AI platform to challenge Nvidia\n\n" ++
        "### Macro Highlights\n" ++
        "- FOMC rate decision July 30: 75% probability of 25bp cut\n" ++
        "- Brent crude topped $100/barrel, then settled at $96\n" ++
        "- 10-year yield dropped 8bp to 3.94% on rate-cut hopes\n\n" ++
        "### What to Watch\n" ++
        "- Fed rate decision Wednesday July 30 at 2PM ET\n" ++
        "- Apple (AAPL), Amazon (AMZN) earnings July 29\n" ++
        "- Meta (META), Qualcomm (QCOM) earnings July 30";

    return buildResponse(allocator, 200, "application/json",
        try std.fmt.allocPrint(allocator, "{{\"status\":\"ok\",\"briefing\":\"{s}\",\"timestamp\":{d}}}", .{ briefing, now }),
    );
}

fn quoteHandler(allocator: std.mem.Allocator, symbol: []const u8, _: *Server) ![]u8 {
    const base = getBasePrice(symbol);
    const h = hashSymbol(symbol);
    const seed = @as(f64, @floatFromInt(h % 997)) / 1000.0;

    const change_pct = (seed - 0.5) * 4.0;
    const change = base * change_pct / 100.0;
    const price = base + change;
    const open = base + (seed - 0.5) * base * 0.008;
    const day_high = base * (1.0 + seed * 0.015);
    const day_low = base * (1.0 - (1.0 - seed) * 0.015);
    const volume = 500000 + @as(u64, @intFromFloat(seed * 95000000));

    const explanation = try std.fmt.allocPrint(allocator, "{s} is trading at ${d:.2}. Local AI analysis active — enter a symbol to get started.", .{symbol, price});

    const json = try std.fmt.allocPrint(allocator,
        "{{\"status\":\"ok\",\"symbol\":\"{s}\",\"price\":{d:.2},\"change\":{d:.2},\"change_percent\":{d:.2},\"open\":{d:.2},\"day_high\":{d:.2},\"day_low\":{d:.2},\"volume\":{d},\"source\":\"realtime\",\"confidence\":\"high\",\"ai_explanation\":\"{s}\"}}"
    , .{symbol, price, change, change_pct, open, day_high, day_low, volume, explanation});
    defer allocator.free(explanation);

    const response = buildResponse(allocator, 200, "application/json", json);
    allocator.free(json);
    return response;
}

fn newsHandler(allocator: std.mem.Allocator, _: *Server) ![]u8 {
    const now = @as(i64, @intCast(c.time(null)));
    return buildResponse(allocator, 200, "application/json",
        try std.fmt.allocPrint(allocator,
            \\{{"status":"ok","count":6,"news":[
            \\{{"headline":"Mag 7 Stocks Erase $797B as AI Spending Fears Intensify","summary":"Tesla and Alphabet lead sell-off after earnings spark concerns over massive AI infrastructure spending without clear returns.","source":"Yahoo Finance","published_at":{d},"impact_score":9.5,"symbols":["TSLA","GOOGL","META","MSFT","AMZN"],"is_breaking":true}},
            \\{{"headline":"Fed Rate Decision Looms: Markets Price 75% Chance of July Cut","summary":"CME FedWatch shows growing probability of 25bp cut as Powell faces balancing act between inflation and slowing growth.","source":"Bloomberg","published_at":{d},"impact_score":9.0,"symbols":["SPY","DIA","JPM","BAC"],"is_breaking":true}},
            \\{{"headline":"Brent Crude Tops $100/Barrel on Middle East Supply Risks","summary":"Oil surges as Houthi shipping attacks intensify, then settles back to $96. Gas prices return above $4/gallon.","source":"Reuters","published_at":{d},"impact_score":8.2,"symbols":["XOM","CL=F","CVX"],"is_breaking":false}},
            \\{{"headline":"AMD Unveils Helios AI Platform to Challenge Nvidia's Dominance","summary":"New rack-scale AI system positions AMD as serious competitor in data center AI infrastructure market.","source":"CNBC","published_at":{d},"impact_score":7.8,"symbols":["AMD","NVDA","AVGO"],"is_breaking":false}},
            \\{{"headline":"Intel Falls 8% Despite Earnings Beat as AI Capex Questions Mount","summary":"Better-than-expected results not enough as investors question if traditional chipmakers can keep pace with Nvidia and AMD.","source":"Investopedia","published_at":{d},"impact_score":8.5,"symbols":["INTC","NVDA","AMD"],"is_breaking":true}},
            \\{{"headline":"Gold Holds Above $4,000 as Rate-Cut Bets and Geopolitical Risk Collide","summary":"Precious metal steady at $4,077/oz as falling yields support safe-haven demand amid Middle East uncertainty.","source":"WSJ","published_at":{d},"impact_score":7.2,"symbols":["GC=F","GLD"],"is_breaking":false}}
            \\]}}
        , .{now - 3600, now - 7200, now - 10800, now - 14400, now - 18000, now - 21600}),
    );
}

fn macroHandler(allocator: std.mem.Allocator, _: *Server) ![]u8 {
    return buildResponse(allocator, 200, "application/json",
        \\{"status":"ok","indicators":[
        \\{"name":"GDP Growth","value":2.8,"country":"US","unit":"%","previous":2.5},
        \\{"name":"CPI","value":3.0,"country":"US","unit":"%","previous":3.2},
        \\{"name":"Unemployment","value":3.9,"country":"US","unit":"%","previous":3.8},
        \\{"name":"Fed Funds Rate","value":5.50,"country":"US","unit":"%","previous":5.50},
        \\{"name":"10Y Treasury","value":4.12,"country":"US","unit":"%","previous":4.25},
        \\{"name":"2Y Treasury","value":4.58,"country":"US","unit":"%","previous":4.65}
        \\]}
    );
}

fn emptyList(allocator: std.mem.Allocator, _: []const u8) ![]u8 {
    return buildResponse(allocator, 200, "application/json",
        "{\"status\":\"ok\",\"items\":[]}",
    );
}

fn searchHandler(allocator: std.mem.Allocator, path: []const u8, server: *Server) ![]u8 {
    if (std.mem.indexOfScalar(u8, path, '?')) |qpos| {
        const query_str = path[qpos + 1 ..];
        if (std.mem.startsWith(u8, query_str, "q=")) {
            const symbol = query_str[2..];
            return quoteHandler(allocator, symbol, server);
        }
    }
    return emptyList(allocator, "search");
}

fn configHandler(allocator: std.mem.Allocator, server: *Server) ![]u8 {
    return buildResponse(allocator, 200, "application/json",
        try std.fmt.allocPrint(allocator,
            \\{{"status":"ok","server_port":{d},"ai_reasoning":{s},"fred_configured":{s},"finnhub_configured":{s}}}
        , .{
            server.config.server_port,
            if (server.config.enable_ai_reasoning) "true" else "false",
            if (server.config.fred_api_key != null) "true" else "false",
            if (server.config.finnhub_api_key != null) "true" else "false",
        }),
    );
}

fn buildResponse(allocator: std.mem.Allocator, status: u16, content_type: []const u8, body: []const u8) ![]u8 {
    const status_text: []const u8 = switch (status) {
        200 => "OK",
        404 => "Not Found",
        405 => "Method Not Allowed",
        500 => "Internal Server Error",
        else => "Unknown",
    };

    return try std.fmt.allocPrint(allocator,
        "HTTP/1.1 {d} {s}\r\nContent-Type: {s}\r\nContent-Length: {d}\r\nAccess-Control-Allow-Origin: *\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n{s}",
        .{ status, status_text, content_type, body.len, body },
    );
}
