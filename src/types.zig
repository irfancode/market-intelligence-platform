const std = @import("std");

pub const AssetClass = enum {
    equity,
    etf,
    index,
    future,
    forex,
    commodity,
    bond,
    treasury,
    crypto,
    reit,
    adr,
};

pub const Exchange = enum {
    nyse,
    nasdaq,
    lse,
    tse,
    hkex,
    jpx,
    shse,
    szse,
    asx,
    nse,
    euronext,
    xetra,
    six,
    tsx,
    b3,
    krx,
    sgx,
    twse,
    set,
    idx,
    pse,
    nzx,
    ise,
    wse,
};

pub const MarketStatus = enum {
    pre_market,
    regular,
    after_hours,
    closed,
};

pub const Timeframe = enum {
    intraday_1min,
    intraday_5min,
    intraday_15min,
    intraday_30min,
    intraday_1hour,
    daily,
    weekly,
    monthly,
    yearly,
};

pub const Direction = enum {
    up,
    down,
    flat,
};

pub const DataSource = enum {
    fred,
    finnhub,
    alpha_vantage,
    twelve_data,
    fmp,
    stooq,
    coingecko,
    cryptocompare,
    yahoo,
    bls,
    bea,
    treasury,
    sec_edgar,
    ecb,
    boe,
    boj,
    rba,
    rbi,
    pboc,
    boc,
    snb,
    imf,
    world_bank,
    oecd,
    eurostat,
    un_data,
    news_reuters,
    news_ap,
    news_cnbc,
    news_ft,
    news_wsj,
    news_marketwatch,
    news_investing,
};

pub const DataConfidence = enum {
    official,
    verified,
    aggregated,
    estimated,
    unavailable,
};

pub const PriceBar = struct {
    symbol: []const u8,
    timestamp: i64,
    open: f64,
    high: f64,
    low: f64,
    close: f64,
    volume: u64,
    timeframe: Timeframe,
};

pub const Quote = struct {
    symbol: []const u8,
    name: []const u8,
    asset_class: AssetClass,
    exchange: Exchange,
    price: f64,
    change: f64,
    change_percent: f64,
    previous_close: f64,
    open: f64,
    day_high: f64,
    day_low: f64,
    volume: u64,
    avg_volume: u64,
    sector: ?[]const u8 = null,
    market_cap: u64,
    pe_ratio: ?f64,
    dividend_yield: ?f64,
    bid: ?f64,
    ask: ?f64,
    timestamp: i64,
    market_status: MarketStatus,
    source: DataSource,
    confidence: DataConfidence,
};

pub const AssetDetail = struct {
    symbol: []const u8,
    name: []const u8,
    description: []const u8,
    asset_class: AssetClass,
    exchange: Exchange,
    currency: []const u8,
    sector: ?[]const u8,
    industry: ?[]const u8,
    country: []const u8,
    employees: ?u64,
    founded: ?i32,
    website: ?[]const u8,
    source: DataSource,
};

pub const SectorPerformance = struct {
    sector_name: []const u8,
    change_percent: f64,
    total_volume: u64,
    advancing: u32,
    declining: u32,
    unchanged: u32,
    top_performer: ?[]const u8,
    worst_performer: ?[]const u8,
};

pub const MarketBreadth = struct {
    advancing: u32,
    declining: u32,
    unchanged: u32,
    new_highs: u32,
    new_lows: u32,
    adv_decline_ratio: f64,
};

pub const MacroIndicator = struct {
    name: []const u8,
    country: []const u8,
    value: f64,
    previous: ?f64,
    forecast: ?f64,
    unit: []const u8,
    timestamp: i64,
    frequency: []const u8,
    source: DataSource,
};

pub const CentralBankRate = struct {
    bank_name: []const u8,
    country: []const u8,
    current_rate: f64,
    previous_rate: f64,
    next_meeting: i64,
    change_direction: Direction,
    source: DataSource,
};

pub const Event = struct {
    id: []const u8,
    title: []const u8,
    description: []const u8,
    event_type: EventType,
    date: i64,
    impact: ImpactLevel,
    countries: [][]const u8,
    asset_classes: []AssetClass,
    source: DataSource,
    url: ?[]const u8,
    is_processed: bool,
};

pub const EventType = enum {
    earnings,
    analyst_rating,
    sec_filing,
    central_bank_speech,
    economic_release,
    company_announcement,
    geopolitical,
    natural_disaster,
    regulatory,
    election,
    sanctions,
    trade_dispute,
    military_conflict,
    government_policy,
    dividend,
    ipo,
    stock_split,
    buyback,
};

pub const ImpactLevel = enum {
    critical,
    high,
    medium,
    low,
    negligible,
};

pub const NewsArticle = struct {
    id: []const u8,
    headline: []const u8,
    summary: []const u8,
    source: DataSource,
    url: []const u8,
    published_at: i64,
    symbols: [][]const u8,
    sectors: [][]const u8,
    countries: [][]const u8,
    impact_score: ?f64,
    sentiment: ?f64,
    is_breaking: bool,
    event_type: ?EventType,
    group_id: ?[]const u8,
};

pub const NewsGroup = struct {
    id: []const u8,
    merged_headline: []const u8,
    merged_summary: []const u8,
    articles: []NewsArticle,
    primary_source: DataSource,
    estimated_impact: ImpactLevel,
    confidence: f64,
};

pub const AIInsight = struct {
    id: []const u8,
    topic: []const u8,
    explanation: []const u8,
    confidence: f64,
    affected_symbols: [][]const u8,
    affected_sectors: [][]const u8,
    affected_regions: [][]const u8,
    first_order_effects: []Effect,
    second_order_effects: []Effect,
    historical_analogues: []HistoricalAnalogue,
    supporting_sources: []DataSource,
    generated_at: i64,
    category: InsightCategory,
};

pub const InsightCategory = enum {
    price_movement,
    macro_event,
    geopolitical_event,
    earnings_impact,
    sector_rotation,
    market_briefing,
    portfolio_insight,
    alert,
};

pub const Effect = struct {
    target: []const u8,
    direction: Direction,
    magnitude: f64,
    rationale: []const u8,
    confidence: f64,
};

pub const HistoricalAnalogue = struct {
    event_description: []const u8,
    date: i64,
    outcome: []const u8,
    similarity_score: f64,
};

pub const Watchlist = struct {
    id: []const u8,
    name: []const u8,
    symbols: [][]const u8,
    created_at: i64,
    updated_at: i64,
    is_pinned: bool,
};

pub const Portfolio = struct {
    id: []const u8,
    name: []const u8,
    holdings: []Holding,
    cash_balance: f64,
    currency: []const u8,
    created_at: i64,
};

pub const Holding = struct {
    symbol: []const u8,
    shares: f64,
    avg_cost: f64,
    current_price: f64,
    asset_class: AssetClass,
};

pub const PortfolioAnalytics = struct {
    total_value: f64,
    total_return: f64,
    total_return_percent: f64,
    day_change: f64,
    day_change_percent: f64,
    sector_allocation: []Allocation,
    geographic_allocation: []Allocation,
    asset_class_allocation: []Allocation,
    dividend_yield: f64,
    beta: ?f64,
    sharpe_ratio: ?f64,
    volatility: ?f64,
};

pub const Allocation = struct {
    name: []const u8,
    percentage: f64,
    value: f64,
};

pub const Alert = struct {
    id: []const u8,
    alert_type: AlertType,
    symbol: ?[]const u8,
    message: []const u8,
    severity: ImpactLevel,
    triggered_at: i64,
    is_read: bool,
    ai_explanation: ?[]const u8,
};

pub const AlertType = enum {
    price_target,
    volume_spike,
    earnings_surprise,
    insider_trading,
    breaking_news,
    economic_release,
    rate_change,
    geopolitical_event,
    ai_anomaly,
    portfolio_alert,
};

pub const SearchResult = struct {
    symbol: ?[]const u8,
    name: []const u8,
    result_type: SearchResultType,
    relevance: f64,
    exchange: ?Exchange,
    country: ?[]const u8,
};

pub const SearchResultType = enum {
    company,
    etf,
    index,
    country,
    sector,
    commodity,
    currency,
    economic_indicator,
    news,
    earnings,
    government_agency,
    person,
};

pub const MarketSummary = struct {
    date: i64,
    overall_sentiment: Direction,
    gainers: []Quote,
    losers: []Quote,
    sector_performances: []SectorPerformance,
    key_events: []Event,
    ai_insight: ?AIInsight,
    briefing: []const u8,
};

pub const CorrelationMatrix = struct {
    symbols: [][]const u8,
    correlations: [][]f64,
    timeframe: Timeframe,
};

pub const HeatmapData = struct {
    name: []const u8,
    value: f64,
    change_percent: f64,
    weight: f64,
    children: []HeatmapData,
};

pub const EconomicCalendar = struct {
    events: []EconomicEvent,
};

pub const EconomicEvent = struct {
    name: []const u8,
    country: []const u8,
    date: i64,
    previous: ?f64,
    forecast: ?f64,
    actual: ?f64,
    importance: ImpactLevel,
    source: DataSource,
};

pub const EarningsCalendar = struct {
    events: []EarningsEvent,
};

pub const EarningsEvent = struct {
    symbol: []const u8,
    name: []const u8,
    date: i64,
    quarter: []const u8,
    estimated_eps: ?f64,
    actual_eps: ?f64,
    estimated_revenue: ?f64,
    actual_revenue: ?f64,
};
