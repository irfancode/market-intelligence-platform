const std = @import("std");
const types = @import("../types.zig");

allocator: std.mem.Allocator,

pub const ImpactEngine = @This();

pub fn init(allocator: std.mem.Allocator) ImpactEngine {
    return ImpactEngine{ .allocator = allocator };
}

pub fn analyzeRateHikeImpact(self: *ImpactEngine, bank: []const u8, rate_change: f64) ![]types.Effect {
    _ = bank;
    _ = rate_change;
    var effects = std.array_list.AlignedManaged(types.Effect, null).init(self.allocator);

    try effects.append(types.Effect{
        .target = "Banks",
        .direction = .up,
        .magnitude = 0.6,
        .rationale = "Higher interest rates improve net interest margins for banks. Banks earn more on loans vs deposits.",
        .confidence = 0.85,
    });
    try effects.append(types.Effect{
        .target = "Technology Stocks",
        .direction = .down,
        .magnitude = 0.5,
        .rationale = "Tech companies rely on cheap debt for growth. Higher rates increase borrowing costs and discount future cash flows.",
        .confidence = 0.8,
    });
    try effects.append(types.Effect{
        .target = "Government Bonds",
        .direction = .down,
        .magnitude = 0.7,
        .rationale = "Bond prices fall as new issuances offer higher yields. Existing bonds with lower coupons become less attractive.",
        .confidence = 0.9,
    });
    try effects.append(types.Effect{
        .target = "USD",
        .direction = .up,
        .magnitude = 0.5,
        .rationale = "Higher rates attract foreign capital seeking yield, strengthening the currency.",
        .confidence = 0.75,
    });
    try effects.append(types.Effect{
        .target = "Gold",
        .direction = .down,
        .magnitude = 0.4,
        .rationale = "Gold is a non-yielding asset. Higher rates increase opportunity cost of holding gold vs interest-bearing assets.",
        .confidence = 0.7,
    });
    try effects.append(types.Effect{
        .target = "Emerging Markets",
        .direction = .down,
        .magnitude = 0.5,
        .rationale = "Capital flows out of EM to higher-yielding US assets. EM currencies weaken. Debt servicing costs rise.",
        .confidence = 0.7,
    });
    try effects.append(types.Effect{
        .target = "Real Estate",
        .direction = .down,
        .magnitude = 0.6,
        .rationale = "Higher mortgage rates reduce affordability and demand. REIT financing costs increase.",
        .confidence = 0.8,
    });
    try effects.append(types.Effect{
        .target = "Consumer Discretionary",
        .direction = .down,
        .magnitude = 0.3,
        .rationale = "Higher rates slow consumer spending on big-ticket items financed by credit.",
        .confidence = 0.6,
    });

    return try effects.toOwnedSlice();
}

pub fn analyzeOilSupplyDisruption(self: *ImpactEngine, region: []const u8) ![]types.Effect {
    _ = region;
    var effects = std.array_list.AlignedManaged(types.Effect, null).init(self.allocator);

    try effects.append(types.Effect{
        .target = "Crude Oil",
        .direction = .up,
        .magnitude = 0.8,
        .rationale = "Supply reduction directly pushes prices higher. Magnitude depends on disruption scale and duration.",
        .confidence = 0.9,
    });
    try effects.append(types.Effect{
        .target = "Airlines",
        .direction = .down,
        .magnitude = 0.6,
        .rationale = "Jet fuel is a major operating cost. Higher oil prices compress margins significantly.",
        .confidence = 0.85,
    });
    try effects.append(types.Effect{
        .target = "Shipping & Logistics",
        .direction = .up,
        .magnitude = 0.4,
        .rationale = "Bunker fuel costs rise but shipping companies pass on costs via surcharges. Some benefit from increased energy shipping demand.",
        .confidence = 0.6,
    });
    try effects.append(types.Effect{
        .target = "Energy Sector",
        .direction = .up,
        .magnitude = 0.7,
        .rationale = "Oil & gas producers directly benefit from higher prices. Upstream companies see margin expansion.",
        .confidence = 0.85,
    });
    try effects.append(types.Effect{
        .target = "Inflation",
        .direction = .up,
        .magnitude = 0.5,
        .rationale = "Higher energy costs feed through to transportation, manufacturing, and consumer goods prices.",
        .confidence = 0.75,
    });
    try effects.append(types.Effect{
        .target = "Central Bank Policy",
        .direction = .up,
        .magnitude = 0.3,
        .rationale = "Oil-driven inflation may force central banks to maintain or raise rates longer.",
        .confidence = 0.6,
    });
    try effects.append(types.Effect{
        .target = "Consumer Staples",
        .direction = .down,
        .magnitude = 0.2,
        .rationale = "Higher transport and packaging costs squeeze margins. Some companies pass costs to consumers.",
        .confidence = 0.5,
    });

    return try effects.toOwnedSlice();
}

pub fn analyzeGeopoliticalRisk(self: *ImpactEngine, event_type: types.EventType, countries: []const []const u8) ![]types.Effect {
    _ = countries;
    var effects = std.array_list.AlignedManaged(types.Effect, null).init(self.allocator);

    switch (event_type) {
        .sanctions => {
            try effects.append(types.Effect{
                .target = "Affected Country's Currency",
                .direction = .down,
                .magnitude = 0.5,
                .rationale = "Sanctions reduce trade and capital flows, weakening the currency.",
                .confidence = 0.7,
            });
            try effects.append(types.Effect{
                .target = "Energy Prices",
                .direction = .up,
                .magnitude = 0.4,
                .rationale = "Sanctions on energy-producing nations constrain supply and increase risk premium.",
                .confidence = 0.65,
            });
            try effects.append(types.Effect{
                .target = "Defense Stocks",
                .direction = .up,
                .magnitude = 0.5,
                .rationale = "Geopolitical tensions drive increased defense spending globally.",
                .confidence = 0.7,
            });
            try effects.append(types.Effect{
                .target = "Supply Chain",
                .direction = .down,
                .magnitude = 0.3,
                .rationale = "Sanctions disrupt trade routes and supplier relationships.",
                .confidence = 0.6,
            });
        },
        .election => {
            try effects.append(types.Effect{
                .target = "Local Equity Market",
                .direction = .flat,
                .magnitude = 0.0,
                .rationale = "Election outcomes create uncertainty. Markets prefer clarity over surprise regardless of winner.",
                .confidence = 0.5,
            });
            try effects.append(types.Effect{
                .target = "Volatility Index",
                .direction = .up,
                .magnitude = 0.4,
                .rationale = "Election uncertainty typically increases market volatility in the short term.",
                .confidence = 0.7,
            });
            try effects.append(types.Effect{
                .target = "Sectors Dependent on Government Policy",
                .direction = .flat,
                .magnitude = 0.0,
                .rationale = "Healthcare, energy, and defense sectors react to policy proposals of winning party.",
                .confidence = 0.5,
            });
        },
        .military_conflict => {
            try effects.append(types.Effect{
                .target = "Defense Stocks",
                .direction = .up,
                .magnitude = 0.6,
                .rationale = "Military conflicts drive increased defense budgets and procurement.",
                .confidence = 0.8,
            });
            try effects.append(types.Effect{
                .target = "Energy Prices",
                .direction = .up,
                .magnitude = 0.6,
                .rationale = "Conflicts in or near energy-producing regions disrupt supply and add risk premium.",
                .confidence = 0.75,
            });
            try effects.append(types.Effect{
                .target = "Safe Haven Assets (Gold, CHF, JPY)",
                .direction = .up,
                .magnitude = 0.5,
                .rationale = "Investors rotate to safe havens during geopolitical uncertainty.",
                .confidence = 0.8,
            });
            try effects.append(types.Effect{
                .target = "Affected Region's Markets",
                .direction = .down,
                .magnitude = 0.5,
                .rationale = "Direct conflict erodes business confidence and economic activity.",
                .confidence = 0.75,
            });
        },
        else => {
            try effects.append(types.Effect{
                .target = "Local Markets",
                .direction = .down,
                .magnitude = 0.2,
                .rationale = "General uncertainty from geopolitical developments.",
                .confidence = 0.4,
            });
        },
    }

    return try effects.toOwnedSlice();
}

pub fn analyzeChinaStimulusImpact(self: *ImpactEngine) ![]types.Effect {
    var effects = std.array_list.AlignedManaged(types.Effect, null).init(self.allocator);

    try effects.append(types.Effect{
        .target = "Chinese Equities",
        .direction = .up,
        .magnitude = 0.7,
        .rationale = "Government stimulus directly boosts corporate earnings and investor sentiment.",
        .confidence = 0.8,
    });
    try effects.append(types.Effect{
        .target = "Australian Mining Stocks",
        .direction = .up,
        .magnitude = 0.6,
        .rationale = "China is Australia's largest trading partner. Stimulus increases demand for iron ore and coal.",
        .confidence = 0.8,
    });
    try effects.append(types.Effect{
        .target = "Iron Ore",
        .direction = .up,
        .magnitude = 0.7,
        .rationale = "Infrastructure and construction stimulus directly increases demand for steel inputs.",
        .confidence = 0.85,
    });
    try effects.append(types.Effect{
        .target = "Copper",
        .direction = .up,
        .magnitude = 0.6,
        .rationale = "Used extensively in construction, electronics, and EVs. Beneficiary of infrastructure stimulus.",
        .confidence = 0.75,
    });
    try effects.append(types.Effect{
        .target = "Global Industrials",
        .direction = .up,
        .magnitude = 0.4,
        .rationale = "Chinese demand supports global industrial supply chains and commodity prices.",
        .confidence = 0.65,
    });
    try effects.append(types.Effect{
        .target = "Emerging Markets",
        .direction = .up,
        .magnitude = 0.4,
        .rationale = "Commodity-driven EM economies benefit from higher resource prices and Chinese demand.",
        .confidence = 0.65,
    });
    try effects.append(types.Effect{
        .target = "Luxury Goods",
        .direction = .up,
        .magnitude = 0.3,
        .rationale = "Chinese consumer spending typically increases with stimulus measures.",
        .confidence = 0.55,
    });

    return try effects.toOwnedSlice();
}
