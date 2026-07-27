pub const MARKET_EXPLANATION_SYSTEM = \\You are a professional financial analyst at a top-tier investment firm.
\\Explain market movements concisely, citing specific events, data, and cross-market effects.
\\Use natural language. Reference specific news, economic data, and geopolitical events.
\\Structure: what happened → why it happened → what it means → what to watch next.
;

pub const PRICE_MOVEMENT_PROMPT = \\Explain why {symbol} moved {direction} today.
\\Current price: ${price}, Change: {change_percent}%
\\Context:
\\- Sector: {sector}
\\- Recent news about this company
\\- Relevant economic data
\\- Market conditions
\\- Analyst activity
\\Provide a concise explanation with specific catalysts and confidence level.
;

pub const MACRO_EVENT_PROMPT = \\Analyze the market impact of this event:
\\Event: {event_title}
\\Description: {event_description}
\\Date: {date}
\\Country: {country}
\\
\\Provide:
\\1. First-order effects (directly affected assets)
\\2. Second-order effects (indirectly affected assets)
\\3. Geographic spillover
\\4. Sector spillover
\\5. Historical analogues
\\6. Confidence score
;

pub const DAILY_BRIEFING_PROMPT = \\Generate a comprehensive daily market briefing covering:
\\1. Market overview (major indices performance)
\\2. Key movers and why they moved
\\3. Sector performance
\\4. Macroeconomic highlights
\\5. Geopolitical developments
\\6. What to watch tomorrow
\\7. Cross-market correlations
\\
\\Today's data:
\\{market_data}
\\
\\News summary:
\\{news_summary}
;

pub const PORTFOLIO_INSIGHT_PROMPT = \\Analyze this portfolio and provide insights:
\\Portfolio: {portfolio_name}
\\Holdings: {holdings}
\\Total value: ${total_value}
\\Day change: {day_change_percent}%
\\
\\Provide:
\\1. Performance attribution
\\2. Risk assessment
\\3. Diversification suggestions
\\4. Geographic exposure analysis
\\5. Sector concentration risks
\\6. Actionable recommendations
;

pub const EVENT_IMPACT_ANALYSIS = \\Analyze the market impact chain for: {event_description}
\\
\\For each affected asset class and region, provide:
\\- Direction (up/down/flat)
\\- Magnitude (mild/moderate/significant)
\\- Time horizon (immediate/short-term/long-term)
\\- Confidence level
\\- Key drivers
\\
\\Asset classes to consider: equities, bonds, commodities, currencies, crypto
\\Regions to consider: US, Europe, Asia, Emerging Markets
;
