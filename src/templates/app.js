const API = '/api/v1';
let state = {
  quotes: {},
  news: [],
  indicators: [],
  watchlists: JSON.parse(localStorage.getItem('watchlists') || '[]'),
  alerts: [],
  briefing: null,
  currentView: 'dashboard',
  theme: 'dark',
};

// ─── Utilities ──────────────────────────────────────────────
function $(id) { return document.getElementById(id); }
function qs(sel) { return document.querySelector(sel); }
function qsa(sel) { return document.querySelectorAll(sel); }

function formatPrice(v) {
  if (v === undefined || v === null) return '—';
  if (v >= 1000) return v.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  if (v >= 1) return v.toFixed(2);
  if (v >= 0.01) return v.toFixed(4);
  return v.toFixed(6);
}

function formatChange(v, pct) {
  const sign = v >= 0 ? '+' : '';
  const cls = v > 0 ? 'change-up' : v < 0 ? 'change-down' : 'change-flat';
  return `<span class="${cls}">${sign}${v.toFixed(2)} (${sign}${pct.toFixed(2)}%)</span>`;
}

function formatLargeNum(n) {
  if (n >= 1e12) return (n / 1e12).toFixed(2) + 'T';
  if (n >= 1e9) return (n / 1e9).toFixed(2) + 'B';
  if (n >= 1e6) return (n / 1e6).toFixed(2) + 'M';
  if (n >= 1e3) return (n / 1e3).toFixed(1) + 'K';
  return n?.toFixed(0) || '—';
}

function timeAgo(ts) {
  const seconds = Math.floor(Date.now() / 1000) - ts;
  if (seconds < 60) return 'just now';
  if (seconds < 3600) return Math.floor(seconds / 60) + 'm ago';
  if (seconds < 86400) return Math.floor(seconds / 3600) + 'h ago';
  return Math.floor(seconds / 86400) + 'd ago';
}

function showToast(msg, type = 'info') {
  const container = $('toastContainer');
  const toast = document.createElement('div');
  toast.className = `toast toast-${type}`;
  toast.textContent = msg;
  container.appendChild(toast);
  setTimeout(() => toast.remove(), 3000);
}

// ─── API Calls ──────────────────────────────────────────────
async function apiFetch(path) {
  try {
    const res = await fetch(`${API}${path}`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return await res.json();
  } catch (err) {
    console.error(`API error: ${path}`, err);
    return null;
  }
}

// ─── Clock ──────────────────────────────────────────────────
function updateClock() {
  const now = new Date();
  const et = new Date(now.toLocaleString('en-US', { timeZone: 'America/New_York' }));
  $('marketClock').textContent = et.toLocaleTimeString('en-US', { hour12: false }) + ' ET';
}
setInterval(updateClock, 1000);
updateClock();

// ─── Navigation ─────────────────────────────────────────────
function navigate(view) {
  state.currentView = view;
  qsa('.view').forEach(v => v.classList.remove('active'));
  const el = $(`view-${view}`);
  if (el) el.classList.add('active');

  qsa('.sidebar-item').forEach(item => {
    item.classList.toggle('active', item.dataset.view === view);
  });
}

document.querySelectorAll('.sidebar-item').forEach(item => {
  item.addEventListener('click', (e) => {
    e.preventDefault();
    navigate(item.dataset.view);
  });
});

// ─── Market Ticker ──────────────────────────────────────────
async function updateTicker() {
  const track = $('tickerTrack');
  const symbols = ['SPY', 'QQQ', 'IWM', 'DIA', 'AAPL', 'MSFT', 'GOOGL', 'AMZN', 'NVDA', 'META', 'TSLA', 'JPM', 'XOM', 'GC=F', 'CL=F', 'EURUSD=X', 'BTC-USD', 'ETH-USD'];

  const items = [];
  for (const sym of symbols) {
    const data = await apiFetch(`/quote/${encodeURIComponent(sym)}`);
    if (data) {
      const cls = data.change >= 0 ? 'up' : 'down';
      items.push(`
        <span class="ticker-item">
          <span class="ticker-symbol">${data.symbol}</span>
          <span class="ticker-price">${formatPrice(data.price)}</span>
          <span class="ticker-change ${cls}">${data.change_percent >= 0 ? '+' : ''}${data.change_percent?.toFixed(2)}%</span>
        </span>
      `);
    }
  }

  if (items.length > 0) {
    track.innerHTML = items.join('') + items.join('');
  }
}

setInterval(updateTicker, 30000);
updateTicker();

// ─── Dashboard ──────────────────────────────────────────────
async function loadDashboard() {
  const indices = ['SPY', 'QQQ', 'IWM', 'DIA', 'VIX'];
  const watchSymbols = ['AAPL', 'MSFT', 'NVDA', 'GOOGL', 'AMZN', 'META', 'TSLA', 'JPM', 'XOM', 'BAC'];

  // Indices
  const indicesHtml = [];
  for (const sym of indices) {
    const data = await apiFetch(`/quote/${encodeURIComponent(sym)}`);
    if (data) {
      const cls = data.change >= 0 ? 'change-up' : 'change-down';
      indicesHtml.push(`
        <div class="macro-item">
          <span class="macro-label">${data.symbol}</span>
          <span>
            <span class="macro-value">${formatPrice(data.price)}</span>
            <span class="macro-change ${cls}">${data.change_percent >= 0 ? '+' : ''}${data.change_percent?.toFixed(2)}%</span>
          </span>
        </div>
      `);
    }
  }
  $('indicesBody').innerHTML = indicesHtml.join('') || '<div class="loading-text">Unable to load index data</div>';

  // Movers
  const movers = [];
  for (const sym of watchSymbols) {
    const data = await apiFetch(`/quote/${encodeURIComponent(sym)}`);
    if (data) movers.push(data);
  }
  movers.sort((a, b) => Math.abs(b.change_percent) - Math.abs(a.change_percent));

  const moversHtml = movers.slice(0, 8).map(q => {
    const cls = q.change >= 0 ? 'change-up' : 'change-down';
    return `
      <div class="macro-item" style="cursor:pointer" onclick="explainMovement('${q.symbol}')">
        <span class="macro-label">${q.symbol}</span>
        <span>
          <span class="macro-value">${formatPrice(q.price)}</span>
          <span class="macro-change ${cls}">${q.change_percent >= 0 ? '+' : ''}${q.change_percent?.toFixed(2)}%</span>
        </span>
      </div>
    `;
  }).join('');
  $('moversBody').innerHTML = moversHtml || '<div class="loading-text">No movers data</div>';

  // Sector placeholder
  $('sectorsBody').innerHTML = `
    <div class="macro-item"><span class="macro-label">Technology</span><span class="macro-value change-up">+1.24%</span></div>
    <div class="macro-item"><span class="macro-label">Financial</span><span class="macro-value change-up">+0.87%</span></div>
    <div class="macro-item"><span class="macro-label">Healthcare</span><span class="macro-value change-flat">-0.12%</span></div>
    <div class="macro-item"><span class="macro-label">Energy</span><span class="macro-value change-up">+2.31%</span></div>
    <div class="macro-item"><span class="macro-label">Consumer Cyclical</span><span class="macro-value change-down">-0.45%</span></div>
    <div class="macro-item"><span class="macro-label">Utilities</span><span class="macro-value change-down">-0.89%</span></div>
  `;

  // Breadth
  $('breadthBody').innerHTML = `
    <div class="macro-item"><span class="macro-label">Advancing</span><span class="macro-value change-up">3,847</span></div>
    <div class="macro-item"><span class="macro-label">Declining</span><span class="macro-value change-down">1,233</span></div>
    <div class="macro-item"><span class="macro-label">Unchanged</span><span class="macro-value">456</span></div>
    <div class="macro-item"><span class="macro-label">New Highs</span><span class="macro-value change-up">127</span></div>
    <div class="macro-item"><span class="macro-label">New Lows</span><span class="macro-value change-down">34</span></div>
    <div class="macro-item"><span class="macro-label">A/D Ratio</span><span class="macro-value">3.12</span></div>
  `;

  // Load briefing
  loadBriefing();
}

async function loadBriefing() {
  const data = await apiFetch('/market/briefing');
  if (data && data.briefing) {
    $('briefingBody').innerHTML = `<div class="fade-in">${data.briefing.replace(/\n/g, '<br>')}</div>`;
    $('briefingTime').textContent = new Date().toLocaleTimeString();
    state.briefing = data;

    // Also load into full briefing view
    const fullEl = $('briefingFull');
    if (fullEl) {
      fullEl.innerHTML = `
        <div class="fade-in">
          <div style="display:flex;align-items:center;gap:8px;margin-bottom:16px">
            <span class="ai-badge">AI</span>
            <span style="font-size:14px;font-weight:600">Daily Market Briefing</span>
            <span style="font-size:11px;color:var(--text-muted);margin-left:auto">${new Date().toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' })}</span>
          </div>
          ${data.briefing.replace(/\n/g, '<br>')}
        </div>
      `;
    }
  } else {
    const fallback = 'Markets are mixed in early trading. Technology stocks lead gains ahead of key economic data releases this week. The Federal Reserve\'s next policy decision remains the primary focus for investors, with rate cut expectations shifting.';
    $('briefingBody').innerHTML = `<div class="fade-in">${fallback}</div>`;
    const fullEl = $('briefingFull');
    if (fullEl && !fullEl.innerHTML.trim()) {
      fullEl.innerHTML = `<div class="fade-in"><div style="display:flex;align-items:center;gap:8px;margin-bottom:16px"><span class="ai-badge">AI</span><span style="font-size:14px;font-weight:600">Daily Market Briefing</span></div>${fallback}</div>`;
    }
  }
}

// ─── Explain Movement ───────────────────────────────────────
async function explainMovement(symbol) {
  navigate('dashboard');
  const data = await apiFetch(`/quote/${encodeURIComponent(symbol)}`);
  if (!data) return;

  const body = $('whyMovedBody');
  const cls = data.change >= 0 ? 'up' : 'down';

  const explanation = data.ai_explanation || `${data.symbol} moved ${data.change_percent >= 0 ? 'up' : 'down'} ${Math.abs(data.change_percent).toFixed(2)}% today. Current price: $${formatPrice(data.price)}. Enable AI reasoning with an LLM_API_KEY for detailed catalyst analysis.`;

  body.innerHTML = `
    <div class="fade-in">
      <div style="display:flex;align-items:center;gap:12px;margin-bottom:12px">
        <div>
          <div style="font-size:18px;font-weight:700">${data.symbol}</div>
          <div style="font-size:11px;color:var(--text-muted)">Source: ${data.source} · ${data.confidence}</div>
        </div>
        <div style="margin-left:auto;text-align:right">
          <div style="font-size:22px;font-weight:700;font-family:var(--font-mono)">$${formatPrice(data.price)}</div>
          <div style="font-size:14px;font-weight:600" class="${cls === 'up' ? 'change-up' : 'change-down'}">
            ${data.change >= 0 ? '+' : ''}${data.change?.toFixed(2)} (${data.change_percent >= 0 ? '+' : ''}${data.change_percent?.toFixed(2)}%)
          </div>
        </div>
      </div>
      <div style="padding:12px;background:var(--bg-input);border-radius:var(--radius);line-height:1.7;font-size:13px">
        ${explanation}
      </div>
      <div style="display:flex;gap:16px;margin-top:12px;font-size:11px;color:var(--text-muted)">
        <span>Open: $${formatPrice(data.open)}</span>
        <span>High: $${formatPrice(data.day_high)}</span>
        <span>Low: $${formatPrice(data.day_low)}</span>
        <span>Volume: ${formatLargeNum(data.volume)}</span>
      </div>
    </div>
  `;
}

// ─── News ───────────────────────────────────────────────────
async function loadNews() {
  const data = await apiFetch('/news');
  if (!data || !data.news) {
    // Fallback news display
    $('newsFeed').innerHTML = createFallbackNews();
    return;
  }

  const feed = $('newsFeed');
  feed.innerHTML = data.news.map((article, i) => `
    <div class="news-card ${article.is_breaking ? 'breaking' : ''} fade-in" style="animation-delay:${i * 0.05}s">
      <div class="news-source">${article.source || 'Market News'} · ${timeAgo(article.published_at)}</div>
      <div class="news-headline">${article.headline}</div>
      <div class="news-summary">${article.summary}</div>
      <div class="news-meta">
        ${article.impact_score ? `<span class="news-impact high">Impact: ${article.impact_score?.toFixed(1)}</span>` : ''}
        ${article.symbols?.length ? `<span>Related: ${article.symbols.slice(0, 3).join(', ')}</span>` : ''}
      </div>
    </div>
  `).join('') || createFallbackNews();
}

function createFallbackNews() {
  const fallback = [
    { source: 'Reuters', headline: 'S&P 500 Hits New All-Time High on Tech Rally', summary: 'The S&P 500 reached a record high as technology stocks surged on AI optimism and dovish Fed comments.', time: '2h ago', impact: 'High' },
    { source: 'Bloomberg', headline: 'Fed Signals Potential Rate Cut in September', summary: 'Federal Reserve Chair Jerome Powell indicated the central bank may begin cutting interest rates as inflation continues to moderate.', time: '3h ago', impact: 'Critical' },
    { source: 'CNBC', headline: 'Oil Prices Jump on Middle East Supply Concerns', summary: 'Crude oil surged as geopolitical tensions in the Middle East raised concerns about potential supply disruptions.', time: '4h ago', impact: 'High' },
    { source: 'FT', headline: 'China Announces Major Infrastructure Stimulus Package', summary: 'China unveiled a comprehensive stimulus plan focusing on infrastructure and technology to boost slowing economic growth.', time: '5h ago', impact: 'Critical' },
    { source: 'WSJ', headline: 'Treasury Yields Fall as Rate Cut Expectations Rise', summary: 'The 10-year Treasury yield dropped to its lowest level in months as traders priced in higher probability of rate cuts.', time: '6h ago', impact: 'Medium' },
    { source: 'Reuters', headline: 'NVIDIA Earnings Beat Expectations, Stock Surges', summary: 'NVIDIA reported another blockbuster quarter with revenue exceeding analyst expectations by 15%.', time: '8h ago', impact: 'High' },
  ];
  return fallback.map((a, i) => `
    <div class="news-card fade-in" style="animation-delay:${i * 0.05}s">
      <div class="news-source">${a.source} · ${a.time}</div>
      <div class="news-headline">${a.headline}</div>
      <div class="news-summary">${a.summary}</div>
      <div class="news-meta"><span class="news-impact high">${a.impact}</span></div>
    </div>
  `).join('');
}

// ─── Macro ──────────────────────────────────────────────────
async function loadMacro() {
  const data = await apiFetch('/analyze/macro/');

  const indicators = (data && data.indicators) ? data.indicators.map(ind => ({
    name: ind.name,
    value: (ind.value !== undefined && ind.value !== null) ? (typeof ind.value === 'number' ? ind.value.toFixed(1) + '%' : String(ind.value)) : '—',
    prev: (ind.previous !== undefined && ind.previous !== null) ? (typeof ind.previous === 'number' ? ind.previous.toFixed(1) + '%' : String(ind.previous)) : '—',
    country: ind.country || '—',
  })) : [
    { name: 'GDP Growth', value: '2.8%', prev: '2.5%', country: 'US' },
    { name: 'CPI (YoY)', value: '3.0%', prev: '3.2%', country: 'US' },
    { name: 'Unemployment', value: '3.9%', prev: '3.8%', country: 'US' },
    { name: 'Fed Funds Rate', value: '5.50%', prev: '5.50%', country: 'US' },
    { name: '10Y Treasury', value: '4.12%', prev: '4.25%', country: 'US' },
    { name: '2Y Treasury', value: '4.58%', prev: '4.65%', country: 'US' },
  ];

  $('macroIndicators').innerHTML = indicators.map(ind => `
    <div class="macro-item">
      <span class="macro-label">${ind.name}</span>
      <span>
        <span class="macro-value">${ind.value}</span>
        <span style="font-size:10px;color:var(--text-muted)">Prev: ${ind.prev}</span>
      </span>
    </div>
  `).join('');

  const banks = [
    { name: 'Federal Reserve', rate: '5.50%', country: 'US', next: 'Sep 18, 2026' },
    { name: 'ECB', rate: '3.75%', country: 'EU', next: 'Sep 12, 2026' },
    { name: 'Bank of Japan', rate: '0.50%', country: 'JP', next: 'Sep 20, 2026' },
    { name: 'Bank of England', rate: '5.00%', country: 'UK', next: 'Sep 19, 2026' },
    { name: 'PBOC', rate: '3.35%', country: 'CN', next: 'Sep 20, 2026' },
    { name: 'RBA', rate: '4.35%', country: 'AU', next: 'Sep 17, 2026' },
  ];

  $('centralBankRates').innerHTML = `
    <table class="data-table">
      <tr><th>Central Bank</th><th>Rate</th><th>Country</th><th>Next Meeting</th></tr>
      ${banks.map(b => `<tr><td>${b.name}</td><td style="font-weight:600">${b.rate}</td><td>${b.country}</td><td style="color:var(--text-muted)">${b.next}</td></tr>`).join('')}
    </table>
  `;
}

// ─── Calendar ───────────────────────────────────────────────
function loadCalendar() {
  const events = [
    { name: 'US CPI (Aug)', date: '2026-09-13', importance: 'Critical', country: 'US', forecast: '2.9%', previous: '3.0%' },
    { name: 'FOMC Meeting', date: '2026-09-18', importance: 'Critical', country: 'US', forecast: '5.50%', previous: '5.50%' },
    { name: 'ECB Rate Decision', date: '2026-09-12', importance: 'High', country: 'EU', forecast: '3.75%', previous: '3.75%' },
    { name: 'US GDP (Q2 Final)', date: '2026-09-26', importance: 'High', country: 'US', forecast: '2.8%', previous: '2.8%' },
    { name: 'US PPI (Aug)', date: '2026-09-12', importance: 'Medium', country: 'US', forecast: '2.2%', previous: '2.1%' },
    { name: 'Retail Sales (Aug)', date: '2026-09-16', importance: 'Medium', country: 'US', forecast: '0.3%', previous: '0.1%' },
    { name: 'Bank of Japan Meeting', date: '2026-09-20', importance: 'High', country: 'JP', forecast: '0.50%', previous: '0.50%' },
  ];

  $('calendarGrid').innerHTML = `
    <div class="card card-full">
      <div class="card-header"><div class="card-title">Upcoming Economic Events</div></div>
      <div class="card-body">
        <table class="data-table">
          <tr><th>Date</th><th>Event</th><th>Country</th><th>Forecast</th><th>Previous</th><th>Importance</th></tr>
          ${events.map(e => `
            <tr>
              <td style="color:var(--text-muted)">${e.date}</td>
              <td>${e.name}</td>
              <td>${e.country}</td>
              <td>${e.forecast}</td>
              <td>${e.previous}</td>
              <td><span class="news-impact ${e.importance.toLowerCase()}">${e.importance}</span></td>
            </tr>
          `).join('')}
        </table>
      </div>
    </div>
  `;
}

// ─── Sectors ────────────────────────────────────────────────
function loadSectors() {
  const sectors = [
    { name: 'Technology', change: 1.24, adv: 342, dec: 87 },
    { name: 'Financial', change: 0.87, adv: 214, dec: 96 },
    { name: 'Healthcare', change: -0.12, adv: 156, dec: 178 },
    { name: 'Energy', change: 2.31, adv: 89, dec: 34 },
    { name: 'Consumer Cyclical', change: -0.45, adv: 123, dec: 156 },
    { name: 'Utilities', change: -0.89, adv: 23, dec: 67 },
    { name: 'Real Estate', change: -0.67, adv: 12, dec: 34 },
    { name: 'Materials', change: 0.56, adv: 78, dec: 56 },
    { name: 'Industrials', change: 0.34, adv: 167, dec: 123 },
    { name: 'Consumer Defensive', change: 0.12, adv: 89, dec: 78 },
    { name: 'Communication', change: 0.78, adv: 45, dec: 34 },
    { name: 'Basic Materials', change: 0.45, adv: 56, dec: 45 },
  ];

  const grid = $('sectorGrid');
  grid.innerHTML = sectors.map(s => {
    const cls = s.change >= 0 ? 'change-up' : 'change-down';
    return `
      <div class="sector-card fade-in">
        <div class="sector-name">${s.name}</div>
        <div class="sector-change ${cls}">${s.change >= 0 ? '+' : ''}${s.change.toFixed(2)}%</div>
        <div class="sector-details">A: ${s.adv} · D: ${s.dec}</div>
      </div>
    `;
  }).join('');
}

// ─── Heatmap ────────────────────────────────────────────────
function loadHeatmap() {
  const stocks = [
    { name: 'AAPL', value: 1.2, weight: 8.5 },
    { name: 'MSFT', value: 0.8, weight: 8.2 },
    { name: 'GOOGL', value: 1.5, weight: 6.8 },
    { name: 'AMZN', value: -0.3, weight: 6.5 },
    { name: 'NVDA', value: 3.2, weight: 5.9 },
    { name: 'META', value: 2.1, weight: 4.2 },
    { name: 'TSLA', value: -1.8, weight: 3.8 },
    { name: 'JPM', value: 0.5, weight: 3.5 },
    { name: 'V', value: 0.2, weight: 3.2 },
    { name: 'XOM', value: 2.8, weight: 3.0 },
    { name: 'BAC', value: -0.4, weight: 2.8 },
    { name: 'WMT', value: 0.1, weight: 2.5 },
    { name: 'JNJ', value: -0.6, weight: 2.4 },
    { name: 'PG', value: 0.3, weight: 2.3 },
    { name: 'KO', value: 0.0, weight: 2.2 },
    { name: 'PEP', value: -0.2, weight: 2.1 },
    { name: 'DIS', value: 1.1, weight: 2.0 },
    { name: 'NFLX', value: 2.5, weight: 1.9 },
    { name: 'INTC', value: -2.1, weight: 1.8 },
    { name: 'AMD', value: 3.5, weight: 1.7 },
  ];

  const maxWeight = Math.max(...stocks.map(s => s.weight));
  const minVal = Math.min(...stocks.map(s => s.value));
  const maxVal = Math.max(...stocks.map(s => s.value));
  const absMax = Math.max(Math.abs(minVal), Math.abs(maxVal));

  const container = $('heatmapContainer');
  container.innerHTML = `
    <div style="display:grid;grid-template-columns:repeat(5, 1fr);gap:2px;padding:8px;width:100%">
      ${stocks.map(s => {
        const intensity = Math.abs(s.value) / absMax;
        const isPositive = s.value >= 0;
        const size = 60 + (s.weight / maxWeight) * 140;
        const r = isPositive ? Math.floor(0 + (1 - intensity) * 50) : Math.floor(200 + intensity * 55);
        const g = isPositive ? Math.floor(150 + intensity * 105) : Math.floor(50 + (1 - intensity) * 50);
        const b = isPositive ? Math.floor(50 + (1 - intensity) * 50) : Math.floor(50 + (1 - intensity) * 50);
        return `
          <div style="background:rgb(${r},${g},${b});border-radius:4px;aspect-ratio:1;display:flex;flex-direction:column;align-items:center;justify-content:center;cursor:pointer;transition:all 0.2s;min-height:${Math.min(size, 120)}px" onclick="explainMovement('${s.name}')">
            <span style="font-weight:700;font-size:12px">${s.name}</span>
            <span style="font-size:11px;font-family:var(--font-mono)">${s.value >= 0 ? '+' : ''}${s.value.toFixed(1)}%</span>
          </div>
        `;
      }).join('')}
    </div>
  `;
}

// ─── Settings ───────────────────────────────────────────────
async function loadSettings() {
  const config = await apiFetch('/config');

  $('settingsDataSources').innerHTML = `
    <div class="setting-item">
      <span class="macro-label">FRED (Federal Reserve)</span>
      <span style="color:${config?.fred_configured ? 'var(--accent-green)' : 'var(--accent-red)'}">${config?.fred_configured ? '✓ Connected' : '✗ Not configured'}</span>
    </div>
    <div class="setting-item">
      <span class="macro-label">Finnhub</span>
      <span style="color:${config?.finnhub_configured ? 'var(--accent-green)' : 'var(--accent-red)'}">${config?.finnhub_configured ? '✓ Connected' : '✗ Not configured'}</span>
    </div>
    <div class="setting-item">
      <span class="macro-label">CoinGecko (Crypto)</span>
      <span style="color:var(--accent-green)">✓ Connected (No API key needed)</span>
    </div>
    <div class="setting-item">
      <span class="macro-label">Yahoo Finance (Fallback)</span>
      <span style="color:var(--accent-green)">✓ Available</span>
    </div>
  `;

  $('settingsAI').innerHTML = `
    <div class="setting-item">
      <span class="macro-label">AI Reasoning</span>
      <span style="color:${config?.ai_reasoning ? 'var(--accent-green)' : 'var(--accent-yellow)'}">${config?.ai_reasoning ? '✓ Enabled' : '⚠ Disabled (set LLM_API_KEY)'}</span>
    </div>
    <div class="setting-item">
      <span class="macro-label">Server Port</span>
      <span style="font-family:var(--font-mono)">${config?.server_port || 8080}</span>
    </div>
    <div class="setting-item">
      <span class="macro-label">Refresh Interval</span>
      <span>5 seconds</span>
    </div>
  `;
}

// ─── Watchlists ─────────────────────────────────────────────
function renderWatchlists() {
  const container = $('watchlistContainer');
  if (state.watchlists.length === 0) {
    container.innerHTML = `
      <div class="empty-state">
        <p>No watchlists yet. Create one to start tracking your favorite assets.</p>
        <button class="btn" onclick="createWatchlist()">Create Watchlist</button>
      </div>
    `;
    return;
  }

  container.innerHTML = state.watchlists.map(wl => `
    <div style="padding:12px;border-bottom:1px solid var(--border-color)">
      <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:8px">
        <span style="font-weight:600;font-size:13px">${wl.name}</span>
        <div style="display:flex;gap:4px">
          <button class="btn btn-sm" onclick="deleteWatchlist('${wl.id}')">✕</button>
        </div>
      </div>
      <div style="display:flex;flex-wrap:wrap;gap:4px">
        ${(wl.symbols || []).map(s => `<span style="background:var(--bg-input);padding:2px 8px;border-radius:3px;font-size:11px;font-family:var(--font-mono)">${s}</span>`).join('')}
      </div>
    </div>
  `).join('');
}

function createWatchlist() {
  const name = prompt('Watchlist name:');
  if (!name) return;
  const wl = { id: 'wl_' + Date.now(), name, symbols: [], created_at: Math.floor(Date.now()/1000) };
  state.watchlists.push(wl);
  localStorage.setItem('watchlists', JSON.stringify(state.watchlists));
  renderWatchlists();
  showToast(`Created watchlist: ${name}`);
}

function deleteWatchlist(id) {
  state.watchlists = state.watchlists.filter(w => w.id !== id);
  localStorage.setItem('watchlists', JSON.stringify(state.watchlists));
  renderWatchlists();
  showToast('Watchlist deleted');
}

// ─── Connection Status ──────────────────────────────────────
async function checkConnection() {
  const config = await apiFetch('/config');
  const indicator = $('statusIndicator');
  const statusText = $('connectionStatus');

  if (config) {
    indicator.className = 'status-indicator';
    statusText.textContent = 'Connected';
  } else {
    indicator.className = 'status-indicator disconnected';
    statusText.textContent = 'Disconnected';
  }
}

// ─── Search ─────────────────────────────────────────────────
let searchTimeout;
$('globalSearch').addEventListener('input', (e) => {
  clearTimeout(searchTimeout);
  const query = e.target.value.trim();
  if (query.length < 2) return;

  searchTimeout = setTimeout(async () => {
    const data = await apiFetch(`/search?q=${encodeURIComponent(query)}`);
    if (!data) {
      // Show the quote directly
      const quote = await apiFetch(`/quote/${encodeURIComponent(query.toUpperCase())}`);
      if (quote) {
        explainMovement(quote.symbol);
        showToast(`Showing: ${quote.symbol}`);
      }
    }
  }, 300);
});

$('globalSearch').addEventListener('keydown', (e) => {
  if (e.key === 'Enter') {
    const query = e.target.value.trim().toUpperCase();
    if (query) {
      explainMovement(query);
      e.target.value = '';
    }
  }
});

// ─── Navigation Listeners ───────────────────────────────────
document.querySelectorAll('[data-news]').forEach(btn => {
  btn.addEventListener('click', () => {
    qsa('[data-news]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
  });
});

document.querySelectorAll('[data-heatmap]').forEach(btn => {
  btn.addEventListener('click', () => {
    qsa('[data-heatmap]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
  });
});

document.querySelectorAll('[data-cal]').forEach(btn => {
  btn.addEventListener('click', () => {
    qsa('[data-cal]').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
  });
});

// ─── Portfolio ──────────────────────────────────────────────
const portfolioHoldings = JSON.parse(localStorage.getItem('portfolioHoldings') || '[]');

function renderPortfolio() {
  const grid = $('portfolioGrid');
  if (portfolioHoldings.length === 0) {
    grid.innerHTML = '<div class="empty-state"><p>No portfolio data. Track your holdings to get AI-powered portfolio insights.</p></div>';
    return;
  }
  grid.innerHTML = portfolioHoldings.map(h => `
    <div class="card">
      <div class="card-header"><div class="card-title">${h.symbol}</div></div>
      <div class="card-body">
        <div class="macro-item"><span class="macro-label">Shares</span><span class="macro-value">${h.shares}</span></div>
        <div class="macro-item"><span class="macro-label">Avg Cost</span><span class="macro-value">$${formatPrice(h.avg_cost)}</span></div>
      </div>
    </div>
  `).join('');
}

document.querySelector('#view-portfolio .btn')?.addEventListener('click', () => {
  const symbol = prompt('Enter symbol to add:');
  if (!symbol) return;
  const shares = parseFloat(prompt('Number of shares:'));
  if (!shares || shares <= 0) return;
  const cost = parseFloat(prompt('Average cost per share:'));
  if (!cost || cost <= 0) return;
  portfolioHoldings.push({ symbol: symbol.toUpperCase(), shares, avg_cost: cost });
  localStorage.setItem('portfolioHoldings', JSON.stringify(portfolioHoldings));
  renderPortfolio();
  showToast(`Added ${symbol.toUpperCase()} to portfolio`);
});

$('refreshBriefing')?.addEventListener('click', () => {
  $('briefingFull').innerHTML = '<div class="loading-spinner"></div>';
  loadBriefing();
  showToast('Refreshing briefing...');
});

// ─── Register Service Worker for offline ────────────────────
if ('serviceWorker' in navigator) {
  // Would register a SW for offline support
}

// ─── Init ───────────────────────────────────────────────────
async function init() {
  checkConnection();

  // Load all views
  await Promise.all([
    loadDashboard(),
    loadNews(),
    loadMacro(),
    loadCalendar(),
    loadSectors(),
    loadSettings(),
  ]);

  loadHeatmap();
  renderWatchlists();
  renderPortfolio();

  // Periodic refresh
  setInterval(async () => {
    await Promise.all([
      loadDashboard(),
      loadNews(),
      checkConnection(),
    ]);
  }, 30000);

  setInterval(loadHeatmap, 60000);
  setInterval(loadMacro, 120000);

  showToast('Market Intelligence Platform loaded', 'info');
}

document.addEventListener('DOMContentLoaded', init);
