#!/usr/bin/env ruby
# frozen_string_literal: true
# Zero-Cost ($0/month) Gold Four-Model Daily / Weekly / Monthly Quantitative Signal Engine
# Data Sources: Yahoo Finance public JSON, FRED public CSV (no API key), CFTC Socrata public API (no API key)

require "json"
require "csv"
require "time"
require "date"
require "cgi"
require "fileutils"
require "open3"

require_relative "svg_charts"
require_relative "report_generator"
require_relative "whatsapp_generator"

ROOT = File.expand_path("..", __dir__)

module DataFetcher
  def self.http_get(url, retries: 3, user_agent: nil)
    retries.times do |attempt|
      cmd = ["curl", "-sS", "-L", "--max-time", "20"]
      cmd += ["-A", user_agent] if user_agent
      cmd << url
      stdout, _stderr, status = Open3.capture3(*cmd)
      return stdout if status.success? && !stdout.empty?
      sleep(1 + attempt)
    end
    raise "Failed to fetch #{url}"
  end

  def self.yahoo_daily(symbol, range: "5y")
    sleep(0.2)
    url = "https://query1.finance.yahoo.com/v8/finance/chart/#{CGI.escape(symbol)}?range=#{range}&interval=1d"
    res = nil
    3.times do |attempt|
      raw = JSON.parse(http_get(url, user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"))
      res = raw.dig("chart", "result", 0)
      break if res
      sleep(1 + attempt)
    end
    raise "Yahoo chart error for #{symbol}" unless res

    ts = res["timestamp"] || []
    q  = res.dig("indicators", "quote", 0) || {}
    adj = res.dig("indicators", "adjclose", 0, "adjclose")

    rows = []
    seen = {}
    ts.each_with_index do |t, i|
      c = q.dig("close", i)
      next if c.nil? || c.to_f <= 0.0
      c_f = c.to_f
      o_raw = q.dig("open", i)
      h_raw = q.dig("high", i)
      l_raw = q.dig("low", i)
      o_f = (!o_raw.nil? && o_raw.to_f > 0.0) ? o_raw.to_f : c_f
      h_f = (!h_raw.nil? && h_raw.to_f > 0.0) ? h_raw.to_f : [o_f, c_f].max
      l_f = (!l_raw.nil? && l_raw.to_f > 0.0) ? l_raw.to_f : [o_f, c_f].min
      h_f = [h_f, o_f, c_f].max
      l_f = [l_f, o_f, c_f].min
      d = Time.at(t).utc.strftime("%Y-%m-%d")
      ac_raw = adj ? adj[i] : nil
      ac = (!ac_raw.nil? && ac_raw.to_f > 0.0) ? ac_raw.to_f : c_f
      row = {
        date: d,
        ts: t,
        open: o_f,
        high: h_f,
        low:  l_f,
        close: c_f,
        adjclose: ac,
        volume: (q.dig("volume", i) || 0).to_f
      }
      if seen.key?(d)
        rows[seen[d]] = row
      else
        seen[d] = rows.length
        rows << row
      end
    end
    rows.sort_by { |r| r[:date] }
  end

  def self.yahoo_intraday(symbol, range: "5d", interval: "15m")
    sleep(0.3)
    url = "https://query1.finance.yahoo.com/v8/finance/chart/#{CGI.escape(symbol)}?range=#{range}&interval=#{interval}"
    res = nil
    3.times do |attempt|
      raw = JSON.parse(http_get(url, user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36"))
      res = raw.dig("chart", "result", 0)
      break if res && !(res["timestamp"] || []).empty?
      sleep(1 + attempt)
    end
    return [] unless res
    ts = res["timestamp"] || []
    q  = res.dig("indicators", "quote", 0) || {}
    bars = []
    ts.each_with_index do |t, i|
      c = q.dig("close", i)
      next if c.nil? || c.to_f <= 0.0
      c_f = c.to_f
      o_raw = q.dig("open", i)
      h_raw = q.dig("high", i)
      l_raw = q.dig("low", i)
      o_f = (!o_raw.nil? && o_raw.to_f > 0.0) ? o_raw.to_f : c_f
      h_f = [(!h_raw.nil? && h_raw.to_f > 0.0) ? h_raw.to_f : c_f, o_f, c_f].max
      l_f = [(!l_raw.nil? && l_raw.to_f > 0.0) ? l_raw.to_f : c_f, o_f, c_f].min
      bars << {
        ts: t,
        utc: Time.at(t).utc,
        hkt: Time.at(t + 8 * 3600).utc, # HKT = UTC+8
        open: o_f,
        high: h_f,
        low:  l_f,
        close: c_f
      }
    end
    bars
  end

  def self.fred_csv(series_id, start_date: "2020-01-01")
    url = "https://fred.stlouisfed.org/graph/fredgraph.csv?id=#{CGI.escape(series_id)}&cosd=#{start_date}"
    text = http_get(url)
    rows = []
    CSV.parse(text, headers: true) do |r|
      d = r[0]
      v = r[1]
      next if d.nil? || v.nil? || v.strip.empty? || v.strip == "."
      rows << { date: d.strip, value: v.to_f }
    end
    rows.sort_by { |r| r[:date] }
  end

  def self.cftc_gold_cot(limit: 170)
    url = "https://publicreporting.cftc.gov/resource/72hh-3qpy.json?cftc_contract_market_code=088691&%24order=report_date_as_yyyy_mm_dd%20DESC&%24limit=#{limit}"
    raw = JSON.parse(http_get(url))
    rows = raw.map do |r|
      oi = r["open_interest_all"].to_f
      ml = r["m_money_positions_long_all"].to_f
      ms = r["m_money_positions_short_all"].to_f
      net = ml - ms
      {
        date: r["report_date_as_yyyy_mm_dd"].to_s[0, 10],
        open_interest: oi.round(0).to_i,
        mm_long: ml.round(0).to_i,
        mm_short: ms.round(0).to_i,
        net_long: net.round(0).to_i,
        net_pct_oi: oi > 0 ? (net / oi * 100.0).round(2) : 0.0
      }
    end
    rows.sort_by { |r| r[:date] }
  end
end

module QuantMath
  def self.mean(arr)
    return nil if arr.empty?
    arr.sum(0.0) / arr.length
  end

  def self.stddev(arr)
    return nil if arr.length < 2
    m = mean(arr)
    Math.sqrt(arr.sum { |x| (x - m)**2 } / (arr.length - 1))
  end

  def self.median(arr)
    return nil if arr.empty?
    s = arr.sort
    mid = s.length / 2
    s.length.odd? ? s[mid] : (s[mid - 1] + s[mid]) / 2.0
  end

  def self.percentile_rank(arr, val)
    return nil if arr.empty?
    cnt = arr.count { |x| x <= val }
    (cnt.to_f / arr.length * 100.0).round(1)
  end

  def self.sma(values, n)
    return nil if values.length < n
    mean(values.last(n))
  end

  def self.ema_series(values, n)
    return [] if values.empty?
    k = 2.0 / (n + 1)
    out = [values.first]
    values[1..].each { |v| out << (v * k + out.last * (1.0 - k)) }
    out
  end

  def self.rsi14_series(values)
    return Array.new(values.length, nil) if values.length < 15
    out = Array.new(values.length, nil)
    gains = []
    losses = []
    (1..14).each do |i|
      diff = values[i] - values[i - 1]
      gains << (diff > 0 ? diff : 0.0)
      losses << (diff < 0 ? -diff : 0.0)
    end
    avg_g = gains.sum / 14.0
    avg_l = losses.sum / 14.0
    out[14] = avg_l == 0 ? 100.0 : (100.0 - 100.0 / (1.0 + avg_g / avg_l))
    (15...values.length).each do |i|
      diff = values[i] - values[i - 1]
      g = diff > 0 ? diff : 0.0
      l = diff < 0 ? -diff : 0.0
      avg_g = (avg_g * 13.0 + g) / 14.0
      avg_l = (avg_l * 13.0 + l) / 14.0
      out[i] = avg_l == 0 ? 100.0 : (100.0 - 100.0 / (1.0 + avg_g / avg_l))
    end
    out
  end

  def self.atr14(rows)
    return nil if rows.length < 15
    trs = []
    (1...rows.length).each do |i|
      h = rows[i][:high]
      l = rows[i][:low]
      pc = rows[i - 1][:close]
      trs << [h - l, (h - pc).abs, (l - pc).abs].max
    end
    atr = trs.first(14).sum / 14.0
    trs[14..].each { |tr| atr = (atr * 13.0 + tr) / 14.0 }
    atr
  end

  def self.realized_vol_pct(closes, window)
    return nil if closes.length < window + 1
    slice = closes.last(window + 1)
    rets = (1...slice.length).map { |i| Math.log(slice[i] / slice[i - 1]) }
    stddev(rets) * Math.sqrt(252.0) * 100.0
  end

  def self.return_over_days(rows, field, trading_days)
    return nil if rows.length <= trading_days
    v_now = rows.last[field]
    v_old = rows[-(trading_days + 1)][field]
    return nil if v_old.nil? || v_old == 0
    (v_now / v_old - 1.0) * 100.0
  end

  def self.return_calendar_months(rows, field, months)
    return nil if rows.empty?
    last_d = Date.parse(rows.last[:date])
    target_d = last_d << months
    old_row = rows.reverse.find { |r| Date.parse(r[:date]) <= target_d }
    return nil unless old_row
    (rows.last[field] / old_row[field] - 1.0) * 100.0
  end

  def self.mtd_return(rows, field)
    return nil if rows.empty?
    last_ym = rows.last[:date][0, 7]
    prev_row = rows.reverse.find { |r| r[:date][0, 7] < last_ym }
    return nil unless prev_row
    (rows.last[field] / prev_row[field] - 1.0) * 100.0
  end

  # OLS AR(1) for Ornstein-Uhlenbeck half-life on x_t: dx_t = a + phi * x_{t-1} + e_t
  def self.ou_half_life(values)
    return { phi: nil, half_life: nil, stationary: false } if values.length < 30
    xs = values[0..-2]
    dxs = (1...values.length).map { |i| values[i] - values[i - 1] }
    mx = mean(xs)
    md = mean(dxs)
    cov = xs.each_with_index.sum { |x, i| (x - mx) * (dxs[i] - md) }
    var = xs.sum { |x| (x - mx)**2 }
    return { phi: nil, half_life: nil, stationary: false } if var < 1e-12
    phi = cov / var
    if phi < 0
      hl = -Math.log(2.0) / phi
      { phi: phi.round(5), half_life: hl.round(1), stationary: hl <= 45.0 }
    else
      { phi: phi.round(5), half_life: nil, stationary: false }
    end
  end
end

def run_pipeline
  now_utc = Time.now.utc
  now_hkt = Time.at(now_utc.to_i + 8 * 3600).utc
  as_of_date = now_hkt.strftime("%Y-%m-%d")
  as_of_hkt  = now_hkt.strftime("%Y-%m-%d %H:%M HKT")
  as_of_utc  = now_utc.strftime("%Y-%m-%dT%H:%M:%SZ")

  puts "[1/6] Fetching live $0/month market, macro, volatility & positioning data..."
  gc   = DataFetcher.yahoo_daily("GC=F", range: "5y")
  si   = DataFetcher.yahoo_daily("SI=F", range: "5y")
  gld  = DataFetcher.yahoo_daily("GLD", range: "5y")
  slv  = DataFetcher.yahoo_daily("SLV", range: "5y")
  ief  = DataFetcher.yahoo_daily("IEF", range: "5y")
  ibit = DataFetcher.yahoo_daily("IBIT", range: "5y")
  btc  = DataFetcher.yahoo_daily("BTC-USD", range: "5y")
  dxy  = DataFetcher.yahoo_daily("DX-Y.NYB", range: "5y")
  tnx  = DataFetcher.yahoo_daily("^TNX", range: "5y")
  gc15 = DataFetcher.yahoo_intraday("GC=F", range: "5d", interval: "15m")

  tips_10y = DataFetcher.fred_csv("DFII10")
  gvz_all  = DataFetcher.fred_csv("GVZCLS")
  dgs10    = DataFetcher.fred_csv("DGS10")
  t10yie   = DataFetcher.fred_csv("T10YIE")
  cot_rows = DataFetcher.cftc_gold_cot(limit: 170)

  puts "[2/6] Computing Four-Model Daily / Weekly / Monthly Quantitative Signals..."

  # ================= MODEL 1: MACRO CROSS-ASSET MOMENTUM =================
  gld_12m_ret = QuantMath.return_calendar_months(gld, :adjclose, 12).round(2)
  ief_12m_ret = QuantMath.return_calendar_months(ief, :adjclose, 12).round(2)
  gld_mtd     = QuantMath.mtd_return(gld, :adjclose).round(2)
  ief_mtd     = QuantMath.mtd_return(ief, :adjclose).round(2)
  gc_mtd      = QuantMath.mtd_return(gc, :close).round(2)

  # Find exact 12M-ago base prices for month-end flip threshold calculation
  gld_base_12m = gld.reverse.find { |r| Date.parse(r[:date]) <= (Date.parse(gld.last[:date]) << 12) }
  ief_base_12m = ief.reverse.find { |r| Date.parse(r[:date]) <= (Date.parse(ief.last[:date]) << 12) }

  monthly_regime =
    if gld_12m_ret > 0 && ief_12m_ret > 0
      { code: 1, label: "狀態一｜金債雙多共振（Risk-On 買入）", action: "BUY", color: "green", score: 1.0 }
    elsif gld_12m_ret > 0 && ief_12m_ret <= 0
      { code: 2, label: "狀態二｜金強債弱脫鉤（減碼／嚴守濾網）", action: "CAUTIOUS", color: "yellow", score: 0.35 }
    elsif gld_12m_ret <= 0 && ief_12m_ret > 0
      { code: 3, label: "狀態三｜債穩金弱整理（空倉觀望）", action: "SIDELINE", color: "orange", score: -0.35 }
    else
      { code: 4, label: "狀態四｜金債雙跌緊縮（全面觀望／現金）", action: "SIDELINE", color: "red", score: -1.0 }
    end

  tips_latest = tips_10y.last[:value]
  tips_1m_ago = tips_10y.reverse.find { |r| Date.parse(r[:date]) <= (Date.parse(tips_10y.last[:date]) - 30) }&.dig(:value) || tips_latest
  tips_3m_ago = tips_10y.reverse.find { |r| Date.parse(r[:date]) <= (Date.parse(tips_10y.last[:date]) - 90) }&.dig(:value) || tips_latest
  tips_headwind = tips_latest > 2.5

  dxy_closes = dxy.map { |r| r[:close] }
  dxy_52w = dxy_closes.last(252)
  dxy_latest = dxy.last[:close]
  dxy_sma50 = QuantMath.sma(dxy_closes, 50)
  dxy_sma200 = QuantMath.sma(dxy_closes, 200)
  dxy_pct_52w = ((dxy_latest - dxy_52w.min) / [dxy_52w.max - dxy_52w.min, 1e-6].max * 100.0).round(1)
  dxy_uptrend = dxy_latest > dxy_sma50 && dxy_sma50 > dxy_sma200

  # Weekly GLD vs IBIT Dual Momentum (4W=20d, 8W=40d, 12W=60d)
  w4_gld  = QuantMath.return_over_days(gld, :adjclose, 20).round(2)
  w8_gld  = QuantMath.return_over_days(gld, :adjclose, 40).round(2)
  w12_gld = QuantMath.return_over_days(gld, :adjclose, 60).round(2)
  w4_ibit  = QuantMath.return_over_days(ibit, :adjclose, 20).round(2)
  w8_ibit  = QuantMath.return_over_days(ibit, :adjclose, 40).round(2)
  w12_ibit = QuantMath.return_over_days(ibit, :adjclose, 60).round(2)

  alloc_gld = 0.0; alloc_ibit = 0.0; alloc_cash = 0.0
  [[w4_gld, w4_ibit], [w8_gld, w8_ibit], [w12_gld, w12_ibit]].each do |rg, ri|
    if rg <= 0 && ri <= 0
      alloc_cash += 100.0 / 3.0
    elsif rg >= ri
      alloc_gld += 100.0 / 3.0
    else
      alloc_ibit += 100.0 / 3.0
    end
  end

  # CFTC COT
  cot_latest = cot_rows.last
  cot_prev   = cot_rows[-2] || cot_latest
  cot_52w    = cot_rows.last(52).map { |r| r[:net_long] }
  cot_3y     = cot_rows.last(156).map { |r| r[:net_long] }
  cot_idx_52w = ((cot_latest[:net_long] - cot_52w.min).to_f / [cot_52w.max - cot_52w.min, 1].max * 100.0).round(1)
  cot_idx_3y  = ((cot_latest[:net_long] - cot_3y.min).to_f / [cot_3y.max - cot_3y.min, 1].max * 100.0).round(1)
  cot_regime =
    if cot_idx_52w >= 85
      "極端擁擠（留意回調風險）"
    elsif cot_idx_52w <= 15
      "極端恐慌出清（潛在左側底部區）"
    elsif cot_idx_52w < 45
      "中性偏低（尚未達極端抄底區）"
    else
      "中性偏多"
    end

  m1_signal = {
    model_id: "M1_MACRO_MOMENTUM",
    name: "宏觀跨資產動能模型",
    frequency: "月頻主訊號 + 週頻輪動／籌碼確認",
    gld_latest: gld.last[:adjclose].round(2),
    gld_date: gld.last[:date],
    ief_latest: ief.last[:adjclose].round(2),
    ief_date: ief.last[:date],
    gld_12m_ret: gld_12m_ret,
    ief_12m_ret: ief_12m_ret,
    gld_mtd_ret: gld_mtd,
    ief_mtd_ret: ief_mtd,
    gc_mtd_ret: gc_mtd,
    flip_thresholds: {
      gld_12m_base_date: gld_base_12m[:date],
      gld_12m_base_price: gld_base_12m[:adjclose].round(2),
      gld_dist_to_flip_pct: ((gld_base_12m[:adjclose] / gld.last[:adjclose] - 1.0) * 100.0).round(1),
      ief_12m_base_date: ief_base_12m[:date],
      ief_12m_base_price: ief_base_12m[:adjclose].round(2),
      ief_dist_to_flip_pct: ((ief_base_12m[:adjclose] / ief.last[:adjclose] - 1.0) * 100.0).round(1)
    },
    monthly_regime: monthly_regime,
    tips_10y: {
      date: tips_10y.last[:date],
      latest: tips_latest.round(2),
      chg_1m_bps: ((tips_latest - tips_1m_ago) * 100.0).round(0).to_i,
      chg_3m_bps: ((tips_latest - tips_3m_ago) * 100.0).round(0).to_i,
      headwind_gt_2_5: tips_headwind
    },
    nominal_10y: {
      fred_date: dgs10.last[:date],
      fred_latest: dgs10.last[:value].round(2),
      live_tnx_date: tnx.last[:date],
      live_tnx: tnx.last[:close].round(2),
      breakeven_10y: t10yie.last[:value].round(2),
      breakeven_date: t10yie.last[:date]
    },
    dxy: {
      date: dxy.last[:date],
      latest: dxy_latest.round(2),
      high_52w: dxy_52w.max.round(2),
      low_52w: dxy_52w.min.round(2),
      pct_52w: dxy_pct_52w,
      sma50: dxy_sma50.round(2),
      sma200: dxy_sma200.round(2),
      uptrend: dxy_uptrend
    },
    weekly_gld_ibit: {
      ibit_latest: ibit.last[:adjclose].round(2),
      btc_latest: btc.last[:close].round(0).to_i,
      ret_4w:  { gld: w4_gld,  ibit: w4_ibit },
      ret_8w:  { gld: w8_gld,  ibit: w8_ibit },
      ret_12w: { gld: w12_gld, ibit: w12_ibit },
      allocation: {
        gld_pct: alloc_gld.round(1),
        ibit_pct: alloc_ibit.round(1),
        cash_pct: alloc_cash.round(1)
      }
    },
    cftc_cot: {
      report_date: cot_latest[:date],
      open_interest: cot_latest[:open_interest],
      mm_long: cot_latest[:mm_long],
      mm_short: cot_latest[:mm_short],
      net_long: cot_latest[:net_long],
      net_wow_chg: cot_latest[:net_long] - cot_prev[:net_long],
      net_pct_oi: cot_latest[:net_pct_oi],
      cot_index_52w: cot_idx_52w,
      cot_index_3y: cot_idx_3y,
      regime: cot_regime
    },
    raw_signal: monthly_regime[:score],
    status: monthly_regime[:action],
    color: monthly_regime[:color]
  }

  # ================= MODEL 2: STATISTICAL ARBITRAGE (GSR) =================
  gc_by_date = gc.each_with_object({}) { |r, m| m[r[:date]] = r[:close] }
  si_by_date = si.each_with_object({}) { |r, m| m[r[:date]] = r[:close] }
  common_dates = (gc_by_date.keys & si_by_date.keys).sort
  gsr_rows = common_dates.map do |d|
    g = gc_by_date[d]; s = si_by_date[d]
    next if s <= 0
    { date: d, gc: g, si: s, gsr: g / s }
  end.compact

  gsr_vals = gsr_rows.map { |r| r[:gsr] }
  gsr_1y   = gsr_vals.last(252)
  gsr_latest = gsr_vals.last
  gsr_mean_1y = QuantMath.mean(gsr_1y)
  gsr_std_1y  = QuantMath.stddev(gsr_1y)
  gsr_z_1y    = (gsr_latest - gsr_mean_1y) / gsr_std_1y
  gsr_pct_5y  = QuantMath.percentile_rank(gsr_vals, gsr_latest)
  gsr_med_5y  = QuantMath.median(gsr_vals)

  # ETF cross-check (GLD / SLV)
  gld_slv_ratio = (gld.last[:adjclose] / slv.last[:adjclose]).round(3)

  # Risk-parity volatility weighting (60D realized vol)
  vol_gc_60 = QuantMath.realized_vol_pct(gsr_rows.map { |r| r[:gc] }, 60)
  vol_si_60 = QuantMath.realized_vol_pct(gsr_rows.map { |r| r[:si] }, 60)
  rp_silver_per_gold = vol_gc_60 / vol_si_60

  # OU Half-life on 252D log-GSR
  log_gsr_1y = gsr_1y.map { |v| Math.log(v) }
  ou = QuantMath.ou_half_life(log_gsr_1y)

  # Silver 1Y return (context for breakdown)
  si_1y_ret = QuantMath.return_calendar_months(si, :close, 12).round(2)
  gc_1y_ret = QuantMath.return_calendar_months(gc, :close, 12).round(2)

  m2_status, m2_color, m2_raw, m2_label =
    if gsr_z_1y >= 2.0
      if ou[:stationary] && !tips_headwind
        ["TRIGGER_LONG_SILVER_SHORT_GOLD", "green", 0.75, "觸發配對：多白銀／空黃金"]
      else
        reasons = []
        reasons << "宏觀逆風 TIPS > 2.5%" if tips_headwind
        reasons << "OU 非定態／半衰期 > 45 日" unless ou[:stationary]
        ["WATCHLIST", "yellow", 0.0, "觀察待觸發（Watchlist｜Z > +2σ，受#{reasons.join('＋')}過濾）"]
      end
    elsif gsr_z_1y <= -2.0
      if ou[:stationary]
        ["TRIGGER_LONG_GOLD_SHORT_SILVER", "green", 0.75, "觸發配對：多黃金／空白銀"]
      else
        ["WATCHLIST", "yellow", 0.0, "觀察待觸發（Watchlist｜Z < -2σ，受 OU 非定態過濾）"]
      end
    else
      ["NEUTRAL", "muted", 0.0, "常態區間（無統計偏離優勢）"]
    end

  m2_signal = {
    model_id: "M2_STAT_ARB_GSR",
    name: "統計套利與金銀比配對模型",
    frequency: "日頻檢定 + 週頻再平衡評估",
    date: gsr_rows.last[:date],
    gc_latest: gsr_rows.last[:gc].round(2),
    si_latest: gsr_rows.last[:si].round(2),
    gsr_latest: gsr_latest.round(2),
    gld_slv_ratio: gld_slv_ratio,
    mean_1y: gsr_mean_1y.round(2),
    std_1y: gsr_std_1y.round(2),
    min_1y: gsr_1y.min.round(2),
    max_1y: gsr_1y.max.round(2),
    zscore_1y: gsr_z_1y.round(2),
    median_5y: gsr_med_5y.round(2),
    pct_5y: gsr_pct_5y,
    vol_gc_60_pct: vol_gc_60.round(2),
    vol_si_60_pct: vol_si_60.round(2),
    risk_parity_silver_per_gold: rp_silver_per_gold.round(2),
    ou_phi: ou[:phi],
    ou_half_life_days: ou[:half_life],
    ou_stationary: ou[:stationary],
    gc_1y_ret: gc_1y_ret,
    si_1y_ret: si_1y_ret,
    max_holding_days: ou[:half_life] ? [(ou[:half_life] * 2.5).round(0), 21].min : 21,
    label: m2_label,
    raw_signal: m2_raw,
    status: m2_status,
    color: m2_color
  }

  # ================= MODEL 3: INTRADAY & DAILY STRUCTURE =================
  gc_closes = gc.map { |r| r[:close] }
  ema20_arr = QuantMath.ema_series(gc_closes, 20)
  rsi14_arr = QuantMath.rsi14_series(gc_closes)
  sma50_val  = QuantMath.sma(gc_closes, 50)
  sma200_val = QuantMath.sma(gc_closes, 200)
  ema20_val  = ema20_arr.last
  rsi14_val  = rsi14_arr.last
  gc_latest  = gc.last[:close]

  # Peak drawdown from trailing 52-week (252 trading days) high
  peak_row = gc.last(252).max_by { |r| r[:high] } || gc.max_by { |r| r[:high] }
  dd_from_peak = ((gc_latest / peak_row[:high] - 1.0) * 100.0).round(2)

  # Classic pivot points from latest completed bar with valid H-L range
  prev_day = gc[0..-2].reverse.find { |r| r[:high] > r[:low] } || gc[-2]
  pivot = (prev_day[:high] + prev_day[:low] + prev_day[:close]) / 3.0
  r1 = 2.0 * pivot - prev_day[:low]
  s1 = 2.0 * pivot - prev_day[:high]
  r2 = pivot + (prev_day[:high] - prev_day[:low])
  s2 = pivot - (prev_day[:high] - prev_day[:low])

  # 20D and 60D swing high/low
  sw20_hi = gc.last(20).map { |r| r[:high] }.max
  sw20_lo = gc.last(20).map { |r| r[:low] }.min
  sw60_lo = gc.last(60).map { |r| r[:low] }.min

  # Asian session (06:00–15:00 HKT on latest date in intraday feed)
  latest_hkt_day = gc15.empty? ? as_of_date : gc15.last[:hkt].strftime("%Y-%m-%d")
  asian_bars = gc15.select do |b|
    b[:hkt].strftime("%Y-%m-%d") == latest_hkt_day && b[:hkt].hour >= 6 && b[:hkt].hour < 15
  end
  # Fallback to previous day if today's Asian session hasn't occurred yet
  if asian_bars.empty? && !gc15.empty?
    prev_hkt_day = (Date.parse(latest_hkt_day) - 1).strftime("%Y-%m-%d")
    asian_bars = gc15.select { |b| b[:hkt].strftime("%Y-%m-%d") == prev_hkt_day && b[:hkt].hour >= 6 && b[:hkt].hour < 15 }
    latest_hkt_day = prev_hkt_day unless asian_bars.empty?
  end

  if !asian_bars.empty?
    as_hi = asian_bars.map { |b| b[:high] }.max.round(2)
    as_lo = asian_bars.map { |b| b[:low] }.min.round(2)
    as_rng = (as_hi - as_lo).round(2)
    as_status =
      if gc_latest > as_hi
        "向上突破亞盤高點"
      elsif gc_latest < as_lo
        "跌破亞盤低點（偏空延續或留意掃損收回）"
      else
        "位於亞盤區間內整理"
      end
  else
    as_hi = nil; as_lo = nil; as_rng = nil; as_status = "無近期亞盤 15m 數據"
  end

  trend_bearish = gc_latest < ema20_val && gc_latest < sma50_val
  trend_bullish = gc_latest > ema20_val && gc_latest > sma50_val
  m3_status, m3_color, m3_raw, m3_label =
    if trend_bearish
      ["BEARISH_BIAS", "orange", -0.6, "短線偏空防守（跌破 20EMA / 50SMA）"]
    elsif trend_bullish
      ["BULLISH_BIAS", "green", 0.6, "短線偏多結構（站穩 20EMA / 50SMA）"]
    else
      ["RANGE_NEUTRAL", "yellow", 0.0, "區間震盪整理（等待方向突破）"]
    end

  # Calendar warnings (dynamic month-end / holiday thin liquidity)
  cal_warnings = []
  today_d = Date.parse(as_of_date)
  month_end_d = Date.new(today_d.year, today_d.month, -1)
  days_to_month_end = (month_end_d - today_d).to_i
  period_word = today_d.month == 12 ? "月底／年底" : "月底"
  if days_to_month_end == 0
    cal_warnings << "今日（#{month_end_d}）為#{period_word}收官日，月頻模型將於今日收盤定案，機構月底再平衡易引發尾盤異動"
  elsif days_to_month_end == 1
    cal_warnings << "明日（#{month_end_d}）為#{period_word}收官日，月頻模型即將定案，機構月底再平衡易引發尾盤異動"
  elsif days_to_month_end <= 3 && days_to_month_end > 1
    cal_warnings << "距離#{period_word}收官（#{month_end_d}）尚餘 #{days_to_month_end} 日，留意月頻訊號收盤確認與機構再平衡波動"
  end
  is_holiday_thin = (today_d.month == 12 && today_d.day >= 22) || (today_d.month == 1 && today_d.day <= 3)
  cal_warnings << "年末／新年歐美假期薄市，流動性偏低，慎防假突破掃損，日內倉位宜減半" if is_holiday_thin
  cal_warnings << "每日硬性避險窗口：香港時間 06:00–07:00（美東 17:00 日切展期點差擴闊）及美國一級數據（CPI/NFP/FOMC）前後"

  m3_signal = {
    model_id: "M3_INTRADAY_STRUCTURE",
    name: "日內突破與波段結構模型",
    frequency: "日內 15m 亞盤區間 + 4H/日線結構濾網",
    date: gc.last[:date],
    price: gc_latest.round(2),
    ema20: ema20_val.round(2),
    sma50: sma50_val.round(2),
    sma200: sma200_val.round(2),
    rsi14: rsi14_val.round(1),
    peak_2026: { date: peak_row[:date], high: peak_row[:high].round(2), drawdown_pct: dd_from_peak },
    levels: {
      r2: r2.round(2),
      r1: r1.round(2),
      pivot: pivot.round(2),
      s1: s1.round(2),
      s2: s2.round(2),
      swing_20d_high: sw20_hi.round(2),
      swing_20d_low: sw20_lo.round(2),
      swing_60d_low: sw60_lo.round(2)
    },
    asian_session: {
      date_hkt: latest_hkt_day,
      high: as_hi,
      low: as_lo,
      range_usd: as_rng,
      status: as_status
    },
    calendar_warnings: cal_warnings,
    label: m3_label,
    raw_signal: m3_raw,
    status: m3_status,
    color: m3_color
  }

  # ================= MODEL 4: VOLATILITY TARGETING ENGINE =================
  gvz_latest = gvz_all.last[:value]
  gvz_1y_vals = gvz_all.last(252).map { |r| r[:value] }
  gvz_pct_1y = QuantMath.percentile_rank(gvz_1y_vals, gvz_latest)
  rv20_gc  = QuantMath.realized_vol_pct(gc_closes, 20)
  rv60_gc  = QuantMath.realized_vol_pct(gc_closes, 60)
  rv20_gld = QuantMath.realized_vol_pct(gld.map { |r| r[:adjclose] }, 20)
  atr14_usd = QuantMath.atr14(gc)
  atr14_pct = (atr14_usd / gc_latest * 100.0)

  eff_vol = [gvz_latest, rv20_gc].max
  pos_cap_15 = [100.0, 15.0 / eff_vol * 100.0].min
  pos_cap_20 = [100.0, 20.0 / eff_vol * 100.0].min

  vol_regime, m4_color, m4_status =
    if eff_vol >= 25.0
      ["高波動警戒（主動踩剎車降速）", "red", "HIGH_VOL_BRAKE"]
    elsif eff_vol >= 20.0
      ["中高波動（縮減倉位上限）", "orange", "ELEVATED_VOL"]
    elsif eff_vol >= 15.0
      ["常態波動（標準倉位運作）", "yellow", "NORMAL_VOL"]
    else
      ["低波動環境（允許滿倉上限）", "green", "LOW_VOL_GO"]
    end

  m4_signal = {
    model_id: "M4_VOLATILITY_ENGINE",
    name: "波動率與體制控倉引擎",
    frequency: "每日盤後動態校準倉位上限與止損寬度",
    gvz_date: gvz_all.last[:date],
    gvz_latest: gvz_latest.round(2),
    gvz_pct_1y: gvz_pct_1y,
    rv20_gc_pct: rv20_gc.round(2),
    rv60_gc_pct: rv60_gc.round(2),
    rv20_gld_pct: rv20_gld.round(2),
    effective_vol_pct: eff_vol.round(2),
    pos_cap_15_pct: pos_cap_15.round(1),
    pos_cap_20_pct: pos_cap_20.round(1),
    atr14_usd: atr14_usd.round(2),
    atr14_pct: atr14_pct.round(2),
    stop_1_5_atr: (atr14_usd * 1.5).round(2),
    stop_2_0_atr: (atr14_usd * 2.0).round(2),
    regime: vol_regime,
    status: m4_status,
    color: m4_color
  }

  # ================= COMPOSITE SIGNAL SYNTHESIS =================
  dxy_desc = dxy_pct_52w >= 95.0 ? "DXY 逼近／創 52 週新高（#{dxy_latest.round(2)}）" : "DXY 報 #{dxy_latest.round(2)}（52 週第 #{dxy_pct_52w}% 分位）"
  tips_desc = tips_headwind ? "10Y TIPS 高企 #{tips_latest.round(2)}%" : "10Y TIPS 報 #{tips_latest.round(2)}%"
  composite =
    if monthly_regime[:code] == 4 || (monthly_regime[:code] == 3 && tips_headwind)
      {
        stance: "防守觀望（Sideline / 輕倉短打）",
        action_code: "DEFENSIVE_SIDELINE",
        color: "red",
        recommended_long_pct: 0.0,
        max_tactical_cap_pct: (pos_cap_15 * 0.5).round(1), # Halved for holiday/bearish regime
        headline: "月頻模型處於「#{monthly_regime[:label].split('｜').first}」、#{dxy_desc}且#{tips_desc}，中長線維持空倉持現金，短線僅以輕倉順結構防守。"
      }
    elsif monthly_regime[:code] == 1 && !tips_headwind
      {
        stance: "順勢看多（Risk-On 趨勢配置）",
        action_code: "TREND_LONG",
        color: "green",
        recommended_long_pct: pos_cap_15.round(1),
        max_tactical_cap_pct: pos_cap_20.round(1),
        headline: "金債雙動能共振向上、#{tips_desc}且#{dxy_desc}，按波動率目標公式動態配置多頭倉位（上限 #{pos_cap_15.round(1)}%）。"
      }
    else
      {
        stance: "謹慎中性（減碼觀察）",
        action_code: "CAUTIOUS_NEUTRAL",
        color: "yellow",
        recommended_long_pct: (pos_cap_15 * 0.5).round(1),
        max_tactical_cap_pct: pos_cap_15.round(1),
        headline: "跨資產訊號出現分歧（#{tips_desc}，#{dxy_desc}），按半倉紀律運作並嚴守 ATR 波動止損。"
      }
    end

  # ================= BUILD CHART TIME SERIES =================
  # 1. Macro 2Y aligned
  tips_map = tips_10y.each_with_object({}) { |r, m| m[r[:date]] = r[:value] }
  dxy_map  = dxy.each_with_object({}) { |r, m| m[r[:date]] = r[:close] }
  last_tips = nil
  macro_2y = gc.last(504).map do |r|
    d = r[:date]
    last_tips = tips_map[d] if tips_map.key?(d)
    { date: d, gc: r[:close].round(2), tips: last_tips&.round(2), dxy: dxy_map[d]&.round(2) }
  end

  # 2. GSR 5Y with 252D rolling mean & ±2σ
  gsr_5y = gsr_rows.each_with_index.map do |r, idx|
    if idx >= 251
      win = gsr_vals[(idx - 251)..idx]
      mu = QuantMath.mean(win)
      sd = QuantMath.stddev(win)
      { date: r[:date], gsr: r[:gsr].round(2), ma252: mu.round(2), upper2: (mu + 2 * sd).round(2), lower2: (mu - 2 * sd).round(2) }
    else
      { date: r[:date], gsr: r[:gsr].round(2), ma252: nil, upper2: nil, lower2: nil }
    end
  end

  # 3. GC 90D structure
  gc_90d = []
  start_idx = [gc.length - 90, 0].max
  (start_idx...gc.length).each do |idx|
    s50  = idx >= 49  ? QuantMath.mean(gc_closes[(idx - 49)..idx]).round(2) : nil
    s200 = idx >= 199 ? QuantMath.mean(gc_closes[(idx - 199)..idx]).round(2) : nil
    gc_90d << {
      date: gc[idx][:date],
      open: gc[idx][:open].round(2),
      high: gc[idx][:high].round(2),
      low:  gc[idx][:low].round(2),
      close: gc[idx][:close].round(2),
      ema20: ema20_arr[idx].round(2),
      sma50: s50,
      sma200: s200,
      rsi14: rsi14_arr[idx]&.round(1)
    }
  end

  # 4. Volatility 1Y
  gvz_map = gvz_all.each_with_object({}) { |r, m| m[r[:date]] = r[:value] }
  last_gvz = nil
  vol_1y = []
  v_start = [gc.length - 252, 21].max
  (v_start...gc.length).each do |idx|
    d = gc[idx][:date]
    last_gvz = gvz_map[d] if gvz_map.key?(d)
    rv = QuantMath.realized_vol_pct(gc_closes[0..idx], 20)
    ev = [last_gvz || rv, rv].max
    w15 = [100.0, 15.0 / ev * 100.0].min
    vol_1y << { date: d, gvz: last_gvz&.round(2), rv20: rv.round(2), w15: w15.round(1) }
  end

  # 5. COT 3Y
  cot_3y_series = cot_rows.last(156).map { |r| { date: r[:date], net_long: r[:net_long], net_pct_oi: r[:net_pct_oi] } }

  payload = {
    meta: {
      project: "黃金量化交易模型（$0/月免費訊號與監察系統）",
      as_of_date: as_of_date,
      as_of_hkt: as_of_hkt,
      as_of_utc: as_of_utc,
      cost_tier: "$0 / 月（100% 公開免費數據源）",
      sources: [
        "Yahoo Finance (GC=F, SI=F, GLD, SLV, IEF, IBIT, BTC-USD, DX-Y.NYB, ^TNX)",
        "FRED Public CSV (DFII10, GVZCLS, DGS10, T10YIE)",
        "CFTC Socrata Public API (72hh-3qpy / COMEX Gold 088691)"
      ]
    },
    composite: composite,
    model1: m1_signal,
    model2: m2_signal,
    model3: m3_signal,
    model4: m4_signal,
    charts: {
      macro_2y: macro_2y,
      gsr_5y: gsr_5y,
      gc_90d: gc_90d,
      vol_1y: vol_1y,
      cot_3y: cot_3y_series
    }
  }

  puts "[3/6] Saving verified JSON snapshot & dashboard data..."
  FileUtils.mkdir_p(File.join(ROOT, "data/history"))
  FileUtils.mkdir_p(File.join(ROOT, "dashboard"))
  FileUtils.mkdir_p(File.join(ROOT, "reports/charts"))

  json_pretty = JSON.pretty_generate(payload)
  File.write(File.join(ROOT, "data/signals_latest.json"), json_pretty + "\n")
  File.write(File.join(ROOT, "data/history/#{as_of_date}.json"), json_pretty + "\n")
  File.write(File.join(ROOT, "dashboard/data.js"), "// Auto-generated by fetch_and_compute.rb at #{as_of_hkt}\nwindow.GOLD_SIGNALS_DATA = #{JSON.generate(payload)};\n")

  puts "[4/6] Rendering 5 publication-grade SVG charts..."
  charts_dir = File.join(ROOT, "reports/charts")
  File.write(File.join(charts_dir, "01_macro_regime_tips_dxy.svg"), SvgCharts.chart_macro(payload))
  File.write(File.join(charts_dir, "02_gsr_zscore_bands.svg"), SvgCharts.chart_gsr(payload))
  File.write(File.join(charts_dir, "03_weekly_gld_ibit_cot.svg"), SvgCharts.chart_weekly_momentum_cot(payload))
  File.write(File.join(charts_dir, "04_intraday_structure_levels.svg"), SvgCharts.chart_structure(payload))
  File.write(File.join(charts_dir, "05_volatility_sizing_regime.svg"), SvgCharts.chart_volatility(payload))

  puts "[5/6] Generating illustrated monthly/weekly research commentary (Markdown + HTML + latest redirect)..."
  md_path, html_path = ReportGenerator.generate(payload, ROOT)

  puts "[6/6] Generating mobile-first WhatsApp Channel summary card (HTML/SVG/PNG) & caption..."
  wa_paths = WhatsappGenerator.generate(payload, ROOT)

  puts "\n=== DONE! Verified Live Summary (#{as_of_hkt}) ==="
  puts "Gold (GC=F): $#{m3_signal[:price]} | Silver (SI=F): $#{m2_signal[:si_latest]} | GSR: #{m2_signal[:gsr_latest]} (Z=#{m2_signal[:zscore_1y]})"
  puts "M1 Monthly: GLD 12M=#{m1_signal[:gld_12m_ret]}% | IEF 12M=#{m1_signal[:ief_12m_ret]}% | TIPS=#{m1_signal[:tips_10y][:latest]}% | DXY=#{m1_signal[:dxy][:latest]} -> #{m1_signal[:monthly_regime][:label]}"
  puts "M1 Weekly : GLD/IBIT alloc=#{m1_signal[:weekly_gld_ibit][:allocation]} | COT 52W=#{m1_signal[:cftc_cot][:cot_index_52w]}/100"
  puts "M2 StatArb: #{m2_signal[:label]} | OU half-life=#{m2_signal[:ou_half_life_days] || 'Non-stationary'}"
  puts "M3 Struct : RSI=#{m3_signal[:rsi14]} | Asian=#{m3_signal[:asian_session][:low]}-#{m3_signal[:asian_session][:high]} -> #{m3_signal[:label]}"
  puts "M4 VolCap : GVZ=#{m4_signal[:gvz_latest]}% | RV20=#{m4_signal[:rv20_gc_pct]}% | ATR14=$#{m4_signal[:atr14_usd]} -> Cap15=#{m4_signal[:pos_cap_15_pct]}%"
  puts "Composite : #{composite[:stance]}"
  puts "Reports   : #{md_path}"
  puts "            #{html_path}"
  puts "WhatsApp  : #{wa_paths[:txt]}"
  puts "            #{wa_paths[:png] || wa_paths[:svg]}"
end

run_pipeline if __FILE__ == $PROGRAM_NAME
