# frozen_string_literal: true
# Pure-Ruby publication-grade SVG chart generator (zero external dependencies)
# Deep Navy & Gold institutional financial styling

module SvgCharts
  BG       = "#0b1220"
  PANEL    = "#111a2e"
  GRID     = "#1e2d4a"
  TEXT     = "#e6edf7"
  MUTED    = "#8fa3c4"
  GOLD     = "#eab308"
  GOLD_DIM = "rgba(234, 179, 8, 0.16)"
  CYAN     = "#38bdf8"
  RED      = "#f87171"
  GREEN    = "#34d399"
  AMBER    = "#fb923c"
  PURPLE   = "#a78bfa"
  FONT     = "-apple-system, BlinkMacSystemFont, 'PingFang TC', 'Noto Sans TC', 'Helvetica Neue', Arial, sans-serif"

  def self.esc(str)
    str.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;").gsub('"', "&quot;")
  end

  def self.svg_wrap(w, h, title, subtitle, footer, body)
    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 #{w} #{h}" width="#{w}" height="#{h}" style="background:#{BG};font-family:#{FONT};">
        <defs>
          <linearGradient id="goldFill" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#{GOLD}" stop-opacity="0.28"/>
            <stop offset="100%" stop-color="#{GOLD}" stop-opacity="0.01"/>
          </linearGradient>
          <linearGradient id="cyanFill" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#{CYAN}" stop-opacity="0.22"/>
            <stop offset="100%" stop-color="#{CYAN}" stop-opacity="0.01"/>
          </linearGradient>
          <linearGradient id="redFill" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" stop-color="#{RED}" stop-opacity="0.24"/>
            <stop offset="100%" stop-color="#{RED}" stop-opacity="0.02"/>
          </linearGradient>
        </defs>
        <rect x="0" y="0" width="#{w}" height="#{h}" rx="12" fill="#{BG}"/>
        <rect x="14" y="14" width="#{w - 28}" height="#{h - 28}" rx="10" fill="#{PANEL}" stroke="#{GRID}" stroke-width="1"/>
        <text x="36" y="48" fill="#{TEXT}" font-size="19" font-weight="700">#{esc(title)}</text>
        <text x="36" y="70" fill="#{MUTED}" font-size="12.5">#{esc(subtitle)}</text>
        #{body}
        <text x="36" y="#{h - 24}" fill="#{MUTED}" font-size="11">#{esc(footer)}</text>
      </svg>
    SVG
  end

  def self.nice_bounds(vals, pad: 0.08)
    clean = vals.compact.map(&:to_f)
    return [0.0, 1.0] if clean.empty?
    mn = clean.min
    mx = clean.max
    span = mx - mn
    span = (mx.abs * 0.1 + 1.0) if span < 1e-9
    [mn - span * pad, mx + span * pad]
  end

  def self.scale_y(v, ymin, ymax, top, bot)
    return (top + bot) / 2.0 if (ymax - ymin).abs < 1e-9
    bot - ((v - ymin) / (ymax - ymin)) * (bot - top)
  end

  def self.polyline_points(dates, series_map, x0, x1, ymin, ymax, top, bot)
    n = dates.length
    return "" if n < 2
    pts = []
    dates.each_with_index do |d, idx|
      v = series_map[d]
      next if v.nil?
      x = x0 + (idx.to_f / (n - 1)) * (x1 - x0)
      y = scale_y(v, ymin, ymax, top, bot)
      pts << format("%.1f,%.1f", x, y)
    end
    pts.join(" ")
  end

  def self.x_axis_labels(dates, x0, x1, y_pos, count: 6)
    return "" if dates.empty?
    n = dates.length
    step = [(n - 1).to_f / [count - 1, 1].max, 1.0].max
    out = []
    (0...count).each do |k|
      idx = [(k * step).round, n - 1].min
      x = x0 + (idx.to_f / [n - 1, 1].max) * (x1 - x0)
      lbl = dates[idx].to_s[0, 7]
      out << %(<line x1="#{x.round(1)}" y1="#{y_pos - 16}" x2="#{x.round(1)}" y2="#{y_pos - 10}" stroke="#{GRID}" stroke-width="1"/>)
      out << %(<text x="#{x.round(1)}" y="#{y_pos + 4}" fill="#{MUTED}" font-size="11" text-anchor="middle">#{esc(lbl)}</text>)
    end
    out.join("\n")
  end

  # Chart 1: Macro Regime — Gold vs. 10Y TIPS Real Yield & DXY (2Y dual panel)
  def self.chart_macro(data)
    w = 960
    h = 520
    series = data[:charts][:macro_2y]
    dates = series.map { |r| r[:date] }
    gc_map   = series.each_with_object({}) { |r, m| m[r[:date]] = r[:gc] if r[:gc] }
    tips_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:tips] if r[:tips] }
    dxy_map  = series.each_with_object({}) { |r, m| m[r[:date]] = r[:dxy] if r[:dxy] }

    x0 = 78.0; x1 = 880.0
    # Top panel: Gold vs 10Y TIPS
    t1 = 104.0; b1 = 305.0
    gc_min, gc_max = nice_bounds(gc_map.values, pad: 0.08)
    tp_min, tp_max = nice_bounds(tips_map.values + [2.5], pad: 0.12)

    body = []
    # Legend top
    body << %(<rect x="36" y="82" width="14" height="4" fill="#{GOLD}" rx="2"/><text x="56" y="88" fill="#{TEXT}" font-size="12">COMEX 黃金 GC=F（左軸，美元/盎司）</text>)
    body << %(<rect x="305" y="82" width="14" height="4" fill="#{RED}" rx="2"/><text x="325" y="88" fill="#{TEXT}" font-size="12">10Y TIPS 實質利率（右軸，%）</text>)
    body << %(<line x1="535" y1="84" x2="555" y2="84" stroke="#{AMBER}" stroke-width="1.5" stroke-dasharray="4,3"/><text x="562" y="88" fill="#{AMBER}" font-size="12">2.50% 高利率逆風門檻</text>)

    # Grid & Y axes (top panel)
    5.times do |k|
      frac = k / 4.0
      y = b1 - frac * (b1 - t1)
      gval = gc_min + frac * (gc_max - gc_min)
      tval = tp_min + frac * (tp_max - tp_min)
      body << %(<line x1="#{x0}" y1="#{y.round(1)}" x2="#{x1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 8}" y="#{(y + 4).round(1)}" fill="#{GOLD}" font-size="11" text-anchor="end">$#{gval.round(0)}</text>)
      body << %(<text x="#{x1 + 8}" y="#{(y + 4).round(1)}" fill="#{RED}" font-size="11" text-anchor="start">#{format('%.2f%%', tval)}</text>)
    end

    # 2.50% TIPS threshold line
    y_thr = scale_y(2.5, tp_min, tp_max, t1, b1)
    body << %(<line x1="#{x0}" y1="#{y_thr.round(1)}" x2="#{x1}" y2="#{y_thr.round(1)}" stroke="#{AMBER}" stroke-width="1.3" stroke-dasharray="5,4"/>)

    gc_pts = polyline_points(dates, gc_map, x0, x1, gc_min, gc_max, t1, b1)
    if !gc_pts.empty?
      first_x = gc_pts.split.first.split(",").first
      last_x  = gc_pts.split.last.split(",").first
      body << %(<polygon points="#{first_x},#{b1} #{gc_pts} #{last_x},#{b1}" fill="url(#goldFill)"/>)
      body << %(<polyline points="#{gc_pts}" fill="none" stroke="#{GOLD}" stroke-width="2.3"/>)
    end
    tp_pts = polyline_points(dates, tips_map, x0, x1, tp_min, tp_max, t1, b1)
    body << %(<polyline points="#{tp_pts}" fill="none" stroke="#{RED}" stroke-width="1.9"/>) unless tp_pts.empty?

    # Bottom panel: DXY
    t2 = 345.0; b2 = 450.0
    dx_min, dx_max = nice_bounds(dxy_map.values, pad: 0.1)
    body << %(<text x="#{x0}" y="334" fill="#{CYAN}" font-size="12" font-weight="600">美元指數（DXY）近 2 年走勢（最新：#{format('%.2f', data[:model1][:dxy][:latest])}｜52週區間分位 #{data[:model1][:dxy][:pct_52w]}%）</text>)
    4.times do |k|
      frac = k / 3.0
      y = b2 - frac * (b2 - t2)
      dval = dx_min + frac * (dx_max - dx_min)
      body << %(<line x1="#{x0}" y1="#{y.round(1)}" x2="#{x1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 8}" y="#{(y + 4).round(1)}" fill="#{CYAN}" font-size="11" text-anchor="end">#{format('%.1f', dval)}</text>)
    end
    dx_pts = polyline_points(dates, dxy_map, x0, x1, dx_min, dx_max, t2, b2)
    if !dx_pts.empty?
      fx = dx_pts.split.first.split(",").first
      lx = dx_pts.split.last.split(",").first
      body << %(<polygon points="#{fx},#{b2} #{dx_pts} #{lx},#{b2}" fill="url(#cyanFill)"/>)
      body << %(<polyline points="#{dx_pts}" fill="none" stroke="#{CYAN}" stroke-width="2"/>)
    end

    body << x_axis_labels(dates, x0, x1, b2 + 16, count: 7)

    m1 = data[:model1]
    sub = "GLD 12M #{format('%+.1f%%', m1[:gld_12m_ret])}｜IEF 12M #{format('%+.1f%%', m1[:ief_12m_ret])}｜10Y TIPS #{format('%.2f%%', m1[:tips_10y][:latest])}｜狀態：#{m1[:monthly_regime][:label]}"
    svg_wrap(w, h, "圖 1｜模型一（月頻宏觀）：黃金 vs. 10Y TIPS 實質利率與美元指數", sub, "資料來源：Yahoo Finance (GC=F, GLD, IEF, DX-Y.NYB)、FRED (DFII10)｜更新時間：#{data[:meta][:as_of_hkt]}", body.join("\n"))
  end

  # Chart 2: Gold/Silver Ratio 5Y History + 1Y Rolling Mean & ±2σ Bands
  def self.chart_gsr(data)
    w = 960
    h = 460
    series = data[:charts][:gsr_5y]
    dates = series.map { |r| r[:date] }
    gsr_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:gsr] if r[:gsr] }
    ma_map  = series.each_with_object({}) { |r, m| m[r[:date]] = r[:ma252] if r[:ma252] }
    up_map  = series.each_with_object({}) { |r, m| m[r[:date]] = r[:upper2] if r[:upper2] }
    dn_map  = series.each_with_object({}) { |r, m| m[r[:date]] = r[:lower2] if r[:lower2] }

    x0 = 76.0; x1 = 895.0; t1 = 108.0; b1 = 385.0
    all_vals = gsr_map.values + up_map.values + dn_map.values
    ymin, ymax = nice_bounds(all_vals, pad: 0.08)

    body = []
    body << %(<rect x="36" y="82" width="14" height="4" fill="#{GOLD}" rx="2"/><text x="56" y="88" fill="#{TEXT}" font-size="12">金銀比率 GSR（GC=F / SI=F）</text>)
    body << %(<line x1="250" y1="84" x2="270" y2="84" stroke="#{CYAN}" stroke-width="2"/><text x="278" y="88" fill="#{TEXT}" font-size="12">252 日滾動均值</text>)
    body << %(<line x1="400" y1="84" x2="420" y2="84" stroke="#{RED}" stroke-width="1.5" stroke-dasharray="4,3"/><text x="428" y="88" fill="#{RED}" font-size="12">+2σ（做多白銀／空黃金門檻）</text>)
    body << %(<line x1="630" y1="84" x2="650" y2="84" stroke="#{GREEN}" stroke-width="1.5" stroke-dasharray="4,3"/><text x="658" y="88" fill="#{GREEN}" font-size="12">-2σ（做多黃金／空白銀門檻）</text>)

    6.times do |k|
      frac = k / 5.0
      y = b1 - frac * (b1 - t1)
      v = ymin + frac * (ymax - ymin)
      body << %(<line x1="#{x0}" y1="#{y.round(1)}" x2="#{x1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 10}" y="#{(y + 4).round(1)}" fill="#{MUTED}" font-size="11" text-anchor="end">#{format('%.1f', v)}</text>)
    end

    # 5Y median line
    med5 = data[:model2][:median_5y]
    ymed = scale_y(med5, ymin, ymax, t1, b1)
    body << %(<line x1="#{x0}" y1="#{ymed.round(1)}" x2="#{x1}" y2="#{ymed.round(1)}" stroke="#{MUTED}" stroke-width="1" stroke-dasharray="2,4"/>)
    body << %(<text x="#{x1 - 4}" y="#{(ymed - 5).round(1)}" fill="#{MUTED}" font-size="10.5" text-anchor="end">5年中位數 #{format('%.1f', med5)}</text>)

    up_pts  = polyline_points(dates, up_map, x0, x1, ymin, ymax, t1, b1)
    dn_pts  = polyline_points(dates, dn_map, x0, x1, ymin, ymax, t1, b1)
    ma_pts  = polyline_points(dates, ma_map, x0, x1, ymin, ymax, t1, b1)
    gsr_pts = polyline_points(dates, gsr_map, x0, x1, ymin, ymax, t1, b1)

    body << %(<polyline points="#{up_pts}" fill="none" stroke="#{RED}" stroke-width="1.4" stroke-dasharray="5,4"/>) unless up_pts.empty?
    body << %(<polyline points="#{dn_pts}" fill="none" stroke="#{GREEN}" stroke-width="1.4" stroke-dasharray="5,4"/>) unless dn_pts.empty?
    body << %(<polyline points="#{ma_pts}" fill="none" stroke="#{CYAN}" stroke-width="1.8"/>) unless ma_pts.empty?
    body << %(<polyline points="#{gsr_pts}" fill="none" stroke="#{GOLD}" stroke-width="2.2"/>) unless gsr_pts.empty?

    # Latest point callout
    last_pt = gsr_pts.split.last
    if last_pt
      lx, ly = last_pt.split(",").map(&:to_f)
      body << %(<circle cx="#{lx}" cy="#{ly}" r="5" fill="#{GOLD}" stroke="#{BG}" stroke-width="2"/>)
      body << %(<rect x="#{(lx - 130).round(1)}" y="#{(ly - 34).round(1)}" width="124" height="24" rx="5" fill="#{BG}" stroke="#{GOLD}" stroke-width="1"/>)
      body << %(<text x="#{(lx - 68).round(1)}" y="#{(ly - 18).round(1)}" fill="#{GOLD}" font-size="11.5" font-weight="700" text-anchor="middle">#{format('%.2f (%+.2fσ)', data[:model2][:gsr_latest], data[:model2][:zscore_1y])}</text>)
    end

    body << x_axis_labels(dates, x0, x1, b1 + 18, count: 6)

    m2 = data[:model2]
    hl_txt = m2[:ou_half_life_days] ? "OU半衰期 #{m2[:ou_half_life_days]} 日" : "OU檢定：非定態發散"
    sub = "現時 GSR #{format('%.2f', m2[:gsr_latest])}｜1Y Z-Score #{format('%+.2fσ', m2[:zscore_1y])}｜5Y 分位 #{m2[:pct_5y]}%｜#{hl_txt}｜風險平價白銀名義配比 #{format('%.2f', m2[:risk_parity_silver_per_gold])}"
    svg_wrap(w, h, "圖 2｜模型二（統計套利）：金銀比率（GSR）5 年走勢與 ±2σ 回歸通道", sub, "資料來源：Yahoo Finance (GC=F, SI=F)｜更新時間：#{data[:meta][:as_of_hkt]}", body.join("\n"))
  end

  # Chart 3: Weekly Signals — GLD vs IBIT 4/8/12W Momentum Bars + CFTC COT Managed Money (3Y)
  def self.chart_weekly_momentum_cot(data)
    w = 960
    h = 490
    body = []

    # Left half: GLD vs IBIT 4W / 8W / 12W grouped bar chart
    wm = data[:model1][:weekly_gld_ibit]
    bars = [
      { label: "4 週", gld: wm[:ret_4w][:gld], ibit: wm[:ret_4w][:ibit] },
      { label: "8 週", gld: wm[:ret_8w][:gld], ibit: wm[:ret_8w][:ibit] },
      { label: "12 週", gld: wm[:ret_12w][:gld], ibit: wm[:ret_12w][:ibit] }
    ]
    all_r = bars.flat_map { |b| [b[:gld], b[:ibit], 0.0] }.compact
    rmin, rmax = nice_bounds(all_r, pad: 0.18)
    rmin = [rmin, -5.0].min
    rmax = [rmax, 5.0].max

    lx0 = 72.0; lx1 = 440.0; lt = 128.0; lb = 415.0
    body << %(<text x="#{lx0}" y="102" fill="#{TEXT}" font-size="13.5" font-weight="700">週頻雙動能：GLD vs. IBIT 回報對比</text>)
    body << %(<rect x="#{lx0}" y="110" width="12" height="8" fill="#{GOLD}" rx="2"/><text x="#{lx0 + 18}" y="118" fill="#{MUTED}" font-size="11">GLD（實體黃金）</text>)
    body << %(<rect x="#{lx0 + 125}" y="110" width="12" height="8" fill="#{PURPLE}" rx="2"/><text x="#{lx0 + 143}" y="118" fill="#{MUTED}" font-size="11">IBIT（比特幣）</text>)

    5.times do |k|
      frac = k / 4.0
      y = lb - frac * (lb - lt)
      v = rmin + frac * (rmax - rmin)
      body << %(<line x1="#{lx0}" y1="#{y.round(1)}" x2="#{lx1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{lx0 - 8}" y="#{(y + 4).round(1)}" fill="#{MUTED}" font-size="10.5" text-anchor="end">#{format('%+.0f%%', v)}</text>)
    end
    y0 = scale_y(0.0, rmin, rmax, lt, lb)
    body << %(<line x1="#{lx0}" y1="#{y0.round(1)}" x2="#{lx1}" y2="#{y0.round(1)}" stroke="#{TEXT}" stroke-width="1.2" stroke-opacity="0.7"/>)

    group_w = (lx1 - lx0) / 3.0
    bars.each_with_index do |b, idx|
      cx = lx0 + group_w * (idx + 0.5)
      [[:gld, GOLD, -24], [:ibit, PURPLE, 2]].each do |key, col, dx|
        val = b[key].to_f
        yv = scale_y(val, rmin, rmax, lt, lb)
        top_y = [y0, yv].min
        bh = [(y0 - yv).abs, 2.0].max
        body << %(<rect x="#{(cx + dx).round(1)}" y="#{top_y.round(1)}" width="22" height="#{bh.round(1)}" fill="#{col}" rx="3"/>)
        lbl_y = val >= 0 ? top_y - 6 : top_y + bh + 13
        body << %(<text x="#{(cx + dx + 11).round(1)}" y="#{lbl_y.round(1)}" fill="#{col}" font-size="10.5" font-weight="600" text-anchor="middle">#{format('%+.1f%%', val)}</text>)
      end
      body << %(<text x="#{cx.round(1)}" y="#{lb + 18}" fill="#{TEXT}" font-size="12" text-anchor="middle">#{b[:label]}</text>)
    end

    # Right half: CFTC COT Managed Money Net Long (3Y)
    cot_series = data[:charts][:cot_3y]
    cdates = cot_series.map { |r| r[:date] }
    cnet   = cot_series.each_with_object({}) { |r, m| m[r[:date]] = r[:net_long] / 1000.0 } # in k contracts
    rx0 = 515.0; rx1 = 910.0; rt = 128.0; rb = 415.0
    cmin, cmax = nice_bounds(cnet.values, pad: 0.1)

    cot = data[:model1][:cftc_cot]
    body << %(<text x="#{rx0}" y="102" fill="#{TEXT}" font-size="13.5" font-weight="700">CFTC 管理基金黃金淨多單（千口，近 3 年）</text>)
    body << %(<text x="#{rx0}" y="118" fill="#{MUTED}" font-size="11">最新 #{cot[:report_date]}：#{(cot[:net_long] / 1000.0).round(1)}k 口（佔 OI #{cot[:net_pct_oi]}%｜52W 指數 #{cot[:cot_index_52w]}/100）</text>)

    5.times do |k|
      frac = k / 4.0
      y = rb - frac * (rb - rt)
      v = cmin + frac * (cmax - cmin)
      body << %(<line x1="#{rx0}" y1="#{y.round(1)}" x2="#{rx1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{rx0 - 8}" y="#{(y + 4).round(1)}" fill="#{MUTED}" font-size="10.5" text-anchor="end">#{v.round(0)}k</text>)
    end

    cpts = polyline_points(cdates, cnet, rx0, rx1, cmin, cmax, rt, rb)
    if !cpts.empty?
      fx = cpts.split.first.split(",").first
      lx = cpts.split.last.split(",").first
      body << %(<polygon points="#{fx},#{rb} #{cpts} #{lx},#{rb}" fill="url(#cyanFill)"/>)
      body << %(<polyline points="#{cpts}" fill="none" stroke="#{CYAN}" stroke-width="2.2"/>)
      lx_p, ly_p = cpts.split.last.split(",").map(&:to_f)
      body << %(<circle cx="#{lx_p}" cy="#{ly_p}" r="4.5" fill="#{CYAN}" stroke="#{BG}" stroke-width="2"/>)
    end
    body << x_axis_labels(cdates, rx0, rx1, rb + 18, count: 4)

    sub = "週頻配置建議：GLD #{wm[:allocation][:gld_pct]}% / IBIT #{wm[:allocation][:ibit_pct]}% / 現金 #{wm[:allocation][:cash_pct]}%｜COT 籌碼：#{cot[:regime]}（3Y 指數 #{cot[:cot_index_3y]}/100）"
    svg_wrap(w, h, "圖 3｜週頻訊號總覽：黃金／比特幣雙動能輪動與 CFTC 機構籌碼", sub, "資料來源：Yahoo Finance (GLD, IBIT)、CFTC Socrata 公開數據 (COMEX Gold 088691)｜更新時間：#{data[:meta][:as_of_hkt]}", body.join("\n"))
  end

  # Chart 4: Model 3 — Daily Structure (90D), Moving Averages, Key S/R Levels & Asian Range
  def self.chart_structure(data)
    w = 960
    h = 480
    series = data[:charts][:gc_90d]
    dates = series.map { |r| r[:date] }
    close_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:close] }
    ema20_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:ema20] if r[:ema20] }
    sma50_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:sma50] if r[:sma50] }
    sma200_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:sma200] if r[:sma200] }
    rsi_map   = series.each_with_object({}) { |r, m| m[r[:date]] = r[:rsi14] if r[:rsi14] }

    x0 = 78.0; x1 = 835.0; t1 = 104.0; b1 = 315.0
    m3 = data[:model3]
    key_prices = close_map.values + ema20_map.values + sma50_map.values + [m3[:levels][:s1], m3[:levels][:r1]].compact
    ymin, ymax = nice_bounds(key_prices, pad: 0.08)

    body = []
    body << %(<rect x="36" y="82" width="14" height="4" fill="#{GOLD}" rx="2"/><text x="56" y="88" fill="#{TEXT}" font-size="12">COMEX 黃金 GC=F</text>)
    body << %(<rect x="195" y="82" width="14" height="4" fill="#{CYAN}" rx="2"/><text x="215" y="88" fill="#{TEXT}" font-size="12">20 EMA</text>)
    body << %(<rect x="285" y="82" width="14" height="4" fill="#{AMBER}" rx="2"/><text x="305" y="88" fill="#{TEXT}" font-size="12">50 SMA</text>)
    body << %(<rect x="375" y="82" width="14" height="4" fill="#{PURPLE}" rx="2"/><text x="395" y="88" fill="#{TEXT}" font-size="12">200 SMA</text>)

    5.times do |k|
      frac = k / 4.0
      y = b1 - frac * (b1 - t1)
      v = ymin + frac * (ymax - ymin)
      body << %(<line x1="#{x0}" y1="#{y.round(1)}" x2="#{x1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 8}" y="#{(y + 4).round(1)}" fill="#{MUTED}" font-size="11" text-anchor="end">$#{v.round(0)}</text>)
    end

    # Key S/R horizontal reference lines
    [
      { lbl: "R1 $#{m3[:levels][:r1].round(0)}", val: m3[:levels][:r1], col: RED },
      { lbl: "Pivot $#{m3[:levels][:pivot].round(0)}", val: m3[:levels][:pivot], col: MUTED },
      { lbl: "S1 $#{m3[:levels][:s1].round(0)}", val: m3[:levels][:s1], col: GREEN }
    ].each do |lv|
      next unless lv[:val] && lv[:val] >= ymin && lv[:val] <= ymax
      yl = scale_y(lv[:val], ymin, ymax, t1, b1)
      body << %(<line x1="#{x0}" y1="#{yl.round(1)}" x2="#{x1}" y2="#{yl.round(1)}" stroke="#{lv[:col]}" stroke-width="1.2" stroke-dasharray="4,4"/>)
      body << %(<text x="#{x1 + 8}" y="#{(yl + 4).round(1)}" fill="#{lv[:col]}" font-size="11" font-weight="600">#{lv[:lbl]}</text>)
    end

    # Lines
    body << %(<polyline points="#{polyline_points(dates, sma200_map, x0, x1, ymin, ymax, t1, b1)}" fill="none" stroke="#{PURPLE}" stroke-width="1.5" stroke-dasharray="3,2"/>) unless sma200_map.empty?
    body << %(<polyline points="#{polyline_points(dates, sma50_map, x0, x1, ymin, ymax, t1, b1)}" fill="none" stroke="#{AMBER}" stroke-width="1.6"/>) unless sma50_map.empty?
    body << %(<polyline points="#{polyline_points(dates, ema20_map, x0, x1, ymin, ymax, t1, b1)}" fill="none" stroke="#{CYAN}" stroke-width="1.7"/>) unless ema20_map.empty?

    cpts = polyline_points(dates, close_map, x0, x1, ymin, ymax, t1, b1)
    if !cpts.empty?
      fx = cpts.split.first.split(",").first
      lx = cpts.split.last.split(",").first
      body << %(<polygon points="#{fx},#{b1} #{cpts} #{lx},#{b1}" fill="url(#goldFill)"/>)
      body << %(<polyline points="#{cpts}" fill="none" stroke="#{GOLD}" stroke-width="2.4"/>)
      lx_p, ly_p = cpts.split.last.split(",").map(&:to_f)
      body << %(<circle cx="#{lx_p}" cy="#{ly_p}" r="4.5" fill="#{GOLD}" stroke="#{BG}" stroke-width="2"/>)
    end

    # Bottom subpanel: RSI(14)
    t2 = 345.0; b2 = 425.0
    body << %(<text x="#{x0}" y="336" fill="#{TEXT}" font-size="11.5" font-weight="600">14 日 RSI（最新：#{format('%.1f', m3[:rsi14])}）</text>)
    [30, 50, 70].each do |rv|
      yr = scale_y(rv.to_f, 10.0, 90.0, t2, b2)
      col = rv == 50 ? GRID : (rv == 70 ? RED : GREEN)
      body << %(<line x1="#{x0}" y1="#{yr.round(1)}" x2="#{x1}" y2="#{yr.round(1)}" stroke="#{col}" stroke-width="1" stroke-dasharray="3,3"/>)
      body << %(<text x="#{x0 - 8}" y="#{(yr + 4).round(1)}" fill="#{MUTED}" font-size="10.5" text-anchor="end">#{rv}</text>)
    end
    rpts = polyline_points(dates, rsi_map, x0, x1, 10.0, 90.0, t2, b2)
    body << %(<polyline points="#{rpts}" fill="none" stroke="#{CYAN}" stroke-width="1.9"/>) unless rpts.empty?
    body << x_axis_labels(dates, x0, x1, b2 + 16, count: 6)

    asian = m3[:asian_session]
    asian_txt = asian[:high] ? "今日亞盤區間 $#{format('%.1f', asian[:low])}–$#{format('%.1f', asian[:high])}（#{asian[:status]}）" : "亞盤數據載入中"
    sub = "現價 $#{format('%.2f', m3[:price])}｜20EMA $#{format('%.1f', m3[:ema20])}｜50SMA $#{format('%.1f', m3[:sma50])}｜#{asian_txt}"
    svg_wrap(w, h, "圖 4｜模型三（日內與波段結構）：90 日價格結構、均線與關鍵支撐阻力地圖", sub, "資料來源：Yahoo Finance (GC=F 日線與 15m 分線)｜更新時間：#{data[:meta][:as_of_hkt]}", body.join("\n"))
  end

  # Chart 5: Model 4 — GVZ vs 20D Realized Volatility + Target Vol Position Cap
  def self.chart_volatility(data)
    w = 960
    h = 470
    series = data[:charts][:vol_1y]
    dates = series.map { |r| r[:date] }
    gvz_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:gvz] if r[:gvz] }
    rv_map  = series.each_with_object({}) { |r, m| m[r[:date]] = r[:rv20] if r[:rv20] }
    w15_map = series.each_with_object({}) { |r, m| m[r[:date]] = r[:w15] if r[:w15] }

    x0 = 76.0; x1 = 885.0
    # Top panel: GVZ & 20D RV
    t1 = 106.0; b1 = 290.0
    vmin, vmax = nice_bounds(gvz_map.values + rv_map.values + [15.0, 25.0], pad: 0.1)

    body = []
    body << %(<rect x="36" y="82" width="14" height="4" fill="#{RED}" rx="2"/><text x="56" y="88" fill="#{TEXT}" font-size="12">CBOE 黃金隱含波動率 GVZ（%）</text>)
    body << %(<rect x="275" y="82" width="14" height="4" fill="#{GOLD}" rx="2"/><text x="295" y="88" fill="#{TEXT}" font-size="12">20 日年化已實現波動率（%）</text>)
    body << %(<line x1="490" y1="84" x2="510" y2="84" stroke="#{AMBER}" stroke-width="1.5" stroke-dasharray="4,3"/><text x="518" y="88" fill="#{AMBER}" font-size="12">25% 高波動降速警戒線</text>)

    5.times do |k|
      frac = k / 4.0
      y = b1 - frac * (b1 - t1)
      v = vmin + frac * (vmax - vmin)
      body << %(<line x1="#{x0}" y1="#{y.round(1)}" x2="#{x1}" y2="#{y.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 8}" y="#{(y + 4).round(1)}" fill="#{MUTED}" font-size="11" text-anchor="end">#{v.round(0)}%</text>)
    end
    y25 = scale_y(25.0, vmin, vmax, t1, b1)
    body << %(<line x1="#{x0}" y1="#{y25.round(1)}" x2="#{x1}" y2="#{y25.round(1)}" stroke="#{AMBER}" stroke-width="1.3" stroke-dasharray="5,4"/>)

    gpts = polyline_points(dates, gvz_map, x0, x1, vmin, vmax, t1, b1)
    rpts = polyline_points(dates, rv_map, x0, x1, vmin, vmax, t1, b1)
    if !gpts.empty?
      fx = gpts.split.first.split(",").first
      lx = gpts.split.last.split(",").first
      body << %(<polygon points="#{fx},#{b1} #{gpts} #{lx},#{b1}" fill="url(#redFill)"/>)
      body << %(<polyline points="#{gpts}" fill="none" stroke="#{RED}" stroke-width="2.1"/>)
    end
    body << %(<polyline points="#{rpts}" fill="none" stroke="#{GOLD}" stroke-width="1.9"/>) unless rpts.empty?

    # Bottom panel: Volatility-Target Position Cap (15% target)
    t2 = 330.0; b2 = 415.0
    m4 = data[:model4]
    body << %(<text x="#{x0}" y="320" fill="#{GREEN}" font-size="12" font-weight="600">動態波動率目標倉位上限（目標 15% 波動率｜最新建議上限：#{format('%.1f%%', m4[:pos_cap_15_pct])}｜20% 進取上限：#{format('%.1f%%', m4[:pos_cap_20_pct])}）</text>)
    [25, 50, 75, 100].each do |pv|
      yp = scale_y(pv.to_f, 20.0, 105.0, t2, b2)
      body << %(<line x1="#{x0}" y1="#{yp.round(1)}" x2="#{x1}" y2="#{yp.round(1)}" stroke="#{GRID}" stroke-width="1"/>)
      body << %(<text x="#{x0 - 8}" y="#{(yp + 4).round(1)}" fill="#{MUTED}" font-size="10.5" text-anchor="end">#{pv}%</text>)
    end
    wpts = polyline_points(dates, w15_map, x0, x1, 20.0, 105.0, t2, b2)
    body << %(<polyline points="#{wpts}" fill="none" stroke="#{GREEN}" stroke-width="2.2"/>) unless wpts.empty?
    body << x_axis_labels(dates, x0, x1, b2 + 16, count: 6)

    sub = "GVZ #{format('%.2f%%', m4[:gvz_latest])}（1Y 分位 #{m4[:gvz_pct_1y]}%）｜20D 波動 #{format('%.2f%%', m4[:rv20_gc_pct])}｜14D ATR $#{format('%.2f', m4[:atr14_usd])}/oz（1.5×止損 $#{format('%.0f', m4[:stop_1_5_atr])}）"
    svg_wrap(w, h, "圖 5｜模型四（波動率控倉引擎）：GVZ vs. 20 日已實現波動率與動態倉位上限", sub, "資料來源：FRED (GVZCLS)、Yahoo Finance (GC=F)｜更新時間：#{data[:meta][:as_of_hkt]}", body.join("\n"))
  end
end
