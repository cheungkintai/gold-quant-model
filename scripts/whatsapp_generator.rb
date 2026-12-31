# frozen_string_literal: true
# Mobile-first WhatsApp Channel Summary Generator (4:5 portrait 1080x1350 PNG + concise caption)
# Preserves full report_generator.rb template untouched; produces a lightweight shareable edition.

require "fileutils"
require "open3"
require "rbconfig"

module WhatsappGenerator
  DASHBOARD_URL = "https://cheungkintai.github.io/gold-quant-model/"
  LATEST_REPORT_URL = "https://cheungkintai.github.io/gold-quant-model/reports/latest.html"

  def self.esc(str)
    str.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;").gsub('"', "&quot;")
  end

  def self.emoji(color)
    case color
    when "green"  then "🟢"
    when "yellow" then "🟡"
    when "orange" then "🟠"
    when "red"    then "🔴"
    else "⚪"
    end
  end

  def self.accent_hex(color)
    case color
    when "green"  then "#34d399"
    when "yellow" then "#facc15"
    when "orange" then "#fb923c"
    when "red"    then "#f87171"
    else "#94a3b8"
    end
  end

  def self.accent_bg(color)
    case color
    when "green"  then "rgba(52, 211, 153, 0.14)"
    when "yellow" then "rgba(250, 204, 21, 0.14)"
    when "orange" then "rgba(251, 146, 60, 0.15)"
    when "red"    then "rgba(248, 113, 113, 0.14)"
    else "rgba(148, 163, 184, 0.14)"
    end
  end

  def self.fmt_signed(val, suf = "%")
    format("%+.1f%s", val.to_f, suf)
  end

  def self.fmt_price(val, dec = 2)
    s = format("%.#{dec}f", val.to_f)
    whole, frac = s.split(".")
    whole_c = whole.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
    frac ? "#{whole_c}.#{frac}" : whole_c
  end

  def self.short_m1_status(m1)
    case m1[:monthly_regime][:code]
    when 1 then "狀態一｜金債雙多"
    when 2 then "狀態二｜金強債弱"
    when 3 then "狀態三｜債穩金弱"
    else        "狀態四｜金債雙跌"
    end
  end

  def self.short_m2_status(m2)
    case m2[:status]
    when "TRIGGER_LONG_SILVER_SHORT_GOLD" then "觸發｜多銀空金"
    when "TRIGGER_LONG_GOLD_SHORT_SILVER" then "觸發｜多金空銀"
    when "WATCHLIST"                      then "觀察待觸發"
    else                                       "常態無偏離"
    end
  end

  def self.short_m3_status(m3)
    case m3[:status]
    when "BEARISH_BIAS" then "短線偏空防守"
    when "BULLISH_BIAS" then "短線偏多結構"
    else                     "區間震盪整理"
    end
  end

  def self.short_m4_status(m4)
    case m4[:status]
    when "HIGH_VOL_BRAKE" then "高波降速警戒"
    when "ELEVATED_VOL"   then "中高波減倉"
    when "NORMAL_VOL"     then "常態波動"
    else                       "低波綠燈"
    end
  end

  def self.one_line_discipline(data)
    comp = data[:composite]
    m1 = data[:model1]
    m4 = data[:model4]
    stop15 = fmt_price(m4[:stop_1_5_atr], 0)
    case comp[:action_code]
    when "DEFENSIVE_SIDELINE"
      "高實質利率（#{m1[:tips_10y][:latest]}%）與強美元壓制下，中長線維持空倉觀望不抄底；短線僅於阻力位輕倉防守，止損參考 1.5×ATR（約 $#{stop15}）。"
    when "TREND_LONG"
      "金債雙動能共振轉多，依波動率上限（#{comp[:recommended_long_pct]}%）順勢配置，嚴守 1.5×ATR（約 $#{stop15}）動態止損。"
    else
      "跨資產訊號分歧，採半倉紀律靈活應對（上限 #{comp[:max_tactical_cap_pct]}%），等待月頻與利率方向共振，嚴守 1.5×ATR 止損。"
    end
  end

  def self.build_caption(data)
    date = data[:meta][:as_of_date]
    hkt  = data[:meta][:as_of_hkt]
    comp = data[:composite]
    m1   = data[:model1]
    m2   = data[:model2]
    m3   = data[:model3]
    m4   = data[:model4]
    cur_m = date[5, 2].to_i

    <<~TXT.strip
      🟡 *黃金四大模型每日速報*（#{date}）

      📌 *綜合立場：#{emoji(comp[:color])} #{comp[:stance]}*
      💰 COMEX 金價：*$#{fmt_price(m3[:price])}*（#{cur_m}月 #{fmt_signed(m1[:gc_mtd_ret])}）
      📊 建議倉位：中長線 *#{comp[:recommended_long_pct]}%*｜短線上限 *#{comp[:max_tactical_cap_pct]}%*

      *【四大模型紅綠燈】*
      #{emoji(m1[:color])} *宏觀動能*：#{short_m1_status(m1)}（GLD 12M #{fmt_signed(m1[:gld_12m_ret])}｜TIPS #{m1[:tips_10y][:latest]}%｜DXY #{m1[:dxy][:latest]}）
      #{emoji(m2[:color])} *金銀套利*：#{short_m2_status(m2)}（GSR #{m2[:gsr_latest]}，#{format('%+.2fσ', m2[:zscore_1y])}｜銀價 $#{format('%.2f', m2[:si_latest])}）
      #{emoji(m3[:color])} *短線結構*：#{short_m3_status(m3)}（RSI #{m3[:rsi14]}｜阻力 $#{fmt_price(m3[:levels][:r1], 0)} / 支撐 $#{fmt_price(m3[:levels][:s1], 0)}）
      #{emoji(m4[:color])} *波動控倉*：#{short_m4_status(m4)}（GVZ #{m4[:gvz_latest]}%｜ATR $#{fmt_price(m4[:atr14_usd], 0)}｜倉限 #{m4[:pos_cap_15_pct]}%）

      💡 *今日紀律*：#{one_line_discipline(data)}

      🕒 數據基準：#{hkt}

      ⚠️ *風險及免責聲明*：本內容由公開市場量化模型自動運算生成，僅供教學、量化研究與資訊參考用途，不構成任何投資建議、買賣要約、招攬或收益保證。黃金、白銀及相關衍生品價格波動劇烈，過往模型數據並不代表未來表現，投資者應按自身財務狀況與風險承受能力獨立判斷，並自行承擔一切交易風險。
    TXT
  end

  # Exact 1080x1350 portrait card HTML (rendered to PNG via headless Chrome/Edge)
  def self.build_card_html(data)
    date = data[:meta][:as_of_date]
    hkt  = data[:meta][:as_of_hkt]
    comp = data[:composite]
    m1   = data[:model1]
    m2   = data[:model2]
    m3   = data[:model3]
    m4   = data[:model4]
    cur_m = date[5, 2].to_i

    c_hex = accent_hex(comp[:color])
    c_bg  = accent_bg(comp[:color])

    models = [
      {
        num: "M1", name: "宏觀跨資產動能", tag: "衝浪大勢",
        color: m1[:color], status: short_m1_status(m1),
        metric_main: "GLD #{fmt_signed(m1[:gld_12m_ret])} / IEF #{fmt_signed(m1[:ief_12m_ret])}",
        metric_sub:  "10Y TIPS #{m1[:tips_10y][:latest]}% ｜ DXY #{m1[:dxy][:latest]} ｜ 週頻現金 #{m1[:weekly_gld_ibit][:allocation][:cash_pct]}%"
      },
      {
        num: "M2", name: "統計套利（金銀比）", tag: "橡皮筋回歸",
        color: m2[:color], status: short_m2_status(m2),
        metric_main: "GSR #{format('%.2f', m2[:gsr_latest])}（#{format('%+.2fσ', m2[:zscore_1y])}）",
        metric_sub:  "5年分位 #{m2[:pct_5y]}% ｜ 白銀 $#{format('%.2f', m2[:si_latest])} ｜ 風險平價銀配比 #{m2[:risk_parity_silver_per_gold]}×"
      },
      {
        num: "M3", name: "短線突破與結構", tag: "日內狙擊手",
        color: m3[:color], status: short_m3_status(m3),
        metric_main: "RSI #{m3[:rsi14]} ｜ 20EMA $#{fmt_price(m3[:ema20], 0)}",
        metric_sub:  "50SMA $#{fmt_price(m3[:sma50], 0)} ｜ 20日區間 $#{fmt_price(m3[:levels][:swing_20d_low], 0)} – $#{fmt_price(m3[:levels][:swing_20d_high], 0)}"
      },
      {
        num: "M4", name: "波動率控倉引擎", tag: "油門與剎車",
        color: m4[:color], status: short_m4_status(m4),
        metric_main: "GVZ #{m4[:gvz_latest]}% ｜ 15%目標倉限 #{m4[:pos_cap_15_pct]}%",
        metric_sub:  "20D 波動 #{m4[:rv20_gc_pct]}% ｜ 14D ATR $#{fmt_price(m4[:atr14_usd], 1)} ｜ 1.5×ATR止損 $#{fmt_price(m4[:stop_1_5_atr], 0)}"
      }
    ]

    model_rows_html = models.map do |m|
      mh = accent_hex(m[:color])
      mb = accent_bg(m[:color])
      <<~ROW
        <div class="m-card" style="border-left: 8px solid #{mh};">
          <div class="m-top">
            <div class="m-title-group">
              <span class="m-num" style="background:#{mb};color:#{mh};border-color:#{mh}55;">#{m[:num]}</span>
              <span class="m-name">#{esc(m[:name])}</span>
              <span class="m-tag">#{esc(m[:tag])}</span>
            </div>
            <div class="m-badge" style="background:#{mb};color:#{mh};border:1.5px solid #{mh}66;">
              <span class="dot" style="background:#{mh};"></span>#{esc(m[:status])}
            </div>
          </div>
          <div class="m-main">#{esc(m[:metric_main])}</div>
          <div class="m-sub">#{esc(m[:metric_sub])}</div>
        </div>
      ROW
    end.join("\n")

    <<~HTML
      <!DOCTYPE html>
      <html lang="zh-Hant">
      <head>
        <meta charset="UTF-8" />
        <title>黃金四大模型速報圖卡 — #{date}</title>
        <style>
          * { box-sizing: border-box; margin: 0; padding: 0; }
          html, body {
            width: 1080px;
            height: 1350px;
            overflow: hidden;
            background: #070d19;
            color: #eef4ff;
            font-family: "Noto Sans CJK TC", "Noto Sans TC", "Microsoft JhengHei", "PingFang TC", -apple-system, BlinkMacSystemFont, sans-serif;
            -webkit-font-smoothing: antialiased;
          }
          .canvas {
            width: 1080px;
            height: 1350px;
            padding: 28px 40px 24px;
            background: radial-gradient(circle at 88% 8%, rgba(234, 179, 8, 0.14), transparent 36%),
                        radial-gradient(circle at 10% 92%, rgba(56, 189, 248, 0.10), transparent 36%),
                        linear-gradient(180deg, #070d19 0%, #0b1426 100%);
            display: flex;
            flex-direction: column;
            justify-content: space-between;
          }
          /* Header */
          .header {
            display: flex;
            justify-content: space-between;
            align-items: center;
            padding-bottom: 16px;
            border-bottom: 2px solid #1e2f50;
          }
          .brand-wrap { display: flex; align-items: center; gap: 16px; }
          .gold-icon {
            width: 54px; height: 54px; border-radius: 14px;
            background: linear-gradient(135deg, #facc15, #ca8a04);
            display: flex; align-items: center; justify-content: center;
            font-size: 28px; font-weight: 900; color: #070d19;
            box-shadow: 0 6px 20px rgba(234, 179, 8, 0.35);
          }
          .brand-title { font-size: 32px; font-weight: 900; color: #ffffff; letter-spacing: 0.5px; }
          .brand-sub { font-size: 18px; color: #93a7c7; margin-top: 2px; font-weight: 600; }
          .date-box {
            text-align: right;
            background: #101b32;
            border: 1.5px solid #24395e;
            border-radius: 14px;
            padding: 10px 18px;
          }
          .date-main { font-size: 24px; font-weight: 800; color: #eab308; }
          .date-sub { font-size: 15px; color: #8fa5c7; margin-top: 2px; }

          /* Hero Stance & Price */
          .hero {
            background: linear-gradient(135deg, #121e38 0%, #0d1629 100%);
            border: 2px solid #{c_hex}66;
            border-top: 6px solid #{c_hex};
            border-radius: 22px;
            padding: 24px 28px;
            box-shadow: 0 12px 30px rgba(0, 0, 0, 0.32);
          }
          .hero-top {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 20px;
          }
          .price-label { font-size: 17px; color: #93a7c7; font-weight: 700; letter-spacing: 0.5px; }
          .price-val { font-size: 58px; font-weight: 900; color: #ffffff; line-height: 1.08; margin: 4px 0; font-variant-numeric: tabular-nums; }
          .price-sub { font-size: 19px; font-weight: 700; color: #cbd5e1; }
          .neg { color: #f87171; }
          .pos { color: #34d399; }

          .stance-box {
            text-align: right;
            background: #{c_bg};
            border: 2px solid #{c_hex}88;
            border-radius: 18px;
            padding: 16px 22px;
            min-width: 390px;
          }
          .stance-lbl { font-size: 16px; color: #cbd5e1; font-weight: 700; }
          .stance-val { font-size: 30px; font-weight: 900; color: #{c_hex}; margin-top: 4px; }

          .pos-strip {
            display: grid;
            grid-template-columns: repeat(3, 1fr);
            gap: 14px;
            margin-top: 18px;
            padding-top: 16px;
            border-top: 1.5px solid #203152;
          }
          .pos-pill {
            background: #0a1222;
            border: 1.5px solid #1e3050;
            border-radius: 14px;
            padding: 12px 16px;
            text-align: center;
          }
          .pos-pill-lbl { font-size: 15px; color: #8fa5c7; font-weight: 600; }
          .pos-pill-val { font-size: 28px; font-weight: 900; color: #eab308; margin-top: 3px; font-variant-numeric: tabular-nums; }

          /* 4 Model Rows */
          .models-wrap {
            display: flex;
            flex-direction: column;
            gap: 11px;
          }
          .m-card {
            background: #101b32;
            border: 1.5px solid #213457;
            border-radius: 16px;
            padding: 14px 22px;
          }
          .m-top {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 12px;
            margin-bottom: 8px;
          }
          .m-title-group { display: flex; align-items: center; gap: 10px; }
          .m-num {
            font-size: 16px; font-weight: 900;
            padding: 3px 10px; border-radius: 8px; border: 1.5px solid;
          }
          .m-name { font-size: 23px; font-weight: 800; color: #ffffff; }
          .m-tag {
            font-size: 15px; font-weight: 700; color: #93a7c7;
            background: #0a1222; padding: 3px 10px; border-radius: 999px;
          }
          .m-badge {
            display: inline-flex; align-items: center; gap: 8px;
            font-size: 19px; font-weight: 800;
            padding: 5px 15px; border-radius: 999px; white-space: nowrap;
          }
          .dot { width: 12px; height: 12px; border-radius: 50%; display: inline-block; }
          .m-main { font-size: 22px; font-weight: 800; color: #f8fafc; font-variant-numeric: tabular-nums; }
          .m-sub { font-size: 17px; color: #9cb2d4; margin-top: 4px; font-weight: 600; font-variant-numeric: tabular-nums; }

          /* Key Levels Bar */
          .levels-box {
            background: #0f192e;
            border: 1.5px solid #223558;
            border-radius: 16px;
            padding: 15px 22px;
          }
          .levels-title { font-size: 17px; font-weight: 800; color: #eab308; margin-bottom: 10px; }
          .levels-grid {
            display: grid;
            grid-template-columns: repeat(5, 1fr);
            gap: 10px;
          }
          .lv {
            background: #091020;
            border-radius: 12px;
            padding: 10px 8px;
            text-align: center;
            border: 1.5px solid #1d2e4e;
          }
          .lv.res { border-top: 4px solid #f87171; }
          .lv.piv { border-top: 4px solid #eab308; background: rgba(234, 179, 8, 0.08); }
          .lv.sup { border-top: 4px solid #34d399; }
          .lv-lbl { font-size: 14px; color: #8fa5c7; font-weight: 700; }
          .lv-val { font-size: 21px; font-weight: 900; color: #ffffff; margin-top: 3px; font-variant-numeric: tabular-nums; }

          /* Discipline & Footer */
          .discipline {
            background: rgba(56, 189, 248, 0.09);
            border: 1.5px solid rgba(56, 189, 248, 0.35);
            border-left: 7px solid #38bdf8;
            border-radius: 14px;
            padding: 14px 20px;
            font-size: 19px;
            line-height: 1.48;
            color: #e2eeff;
            font-weight: 600;
          }
          .discipline strong { color: #38bdf8; }
          .footer {
            font-size: 13.5px;
            line-height: 1.5;
            color: #8fa5c7;
            background: rgba(15, 25, 46, 0.72);
            border: 1px solid #1e2f50;
            border-radius: 12px;
            padding: 10px 16px;
          }
          .footer strong { color: #eab308; }
        </style>
      </head>
      <body>
        <div class="canvas">
          <div class="header">
            <div class="brand-wrap">
              <div class="gold-icon">Au</div>
              <div>
                <div class="brand-title">黃金四大模型每日速報</div>
                <div class="brand-sub">Gold Quant Four-Model Signal Card｜公開市場量化訊號</div>
              </div>
            </div>
            <div class="date-box">
              <div class="date-main">#{date}</div>
              <div class="date-sub">#{hkt}</div>
            </div>
          </div>

          <div class="hero">
            <div class="hero-top">
              <div>
                <div class="price-label">COMEX 黃金主力期貨（GC=F）</div>
                <div class="price-val">$#{fmt_price(m3[:price])}</div>
                <div class="price-sub">
                  #{cur_m}月 <span class="#{m1[:gc_mtd_ret] >= 0 ? 'pos' : 'neg'}">#{fmt_signed(m1[:gc_mtd_ret])}</span>
                  ｜ 距52W高點 <span class="neg">#{m3[:peak_2026][:drawdown_pct]}%</span>
                </div>
              </div>
              <div class="stance-box">
                <div class="stance-lbl">綜合量化交易立場</div>
                <div class="stance-val">#{esc(comp[:stance].split('（').first)}</div>
                <div style="font-size:17px;color:#dbe7fb;margin-top:4px;font-weight:700;">#{esc(comp[:stance].include?('（') ? comp[:stance].split('（').last.delete_suffix('）') : '')}</div>
              </div>
            </div>
            <div class="pos-strip">
              <div class="pos-pill">
                <div class="pos-pill-lbl">中長線多頭建議</div>
                <div class="pos-pill-val">#{comp[:recommended_long_pct]}%</div>
              </div>
              <div class="pos-pill">
                <div class="pos-pill-lbl">短線戰術上限</div>
                <div class="pos-pill-val">#{comp[:max_tactical_cap_pct]}%</div>
              </div>
              <div class="pos-pill">
                <div class="pos-pill-lbl">1.5× ATR 止損尺規</div>
                <div class="pos-pill-val">$#{fmt_price(m4[:stop_1_5_atr], 0)}</div>
              </div>
            </div>
          </div>

          <div class="models-wrap">
            #{model_rows_html}
          </div>

          <div class="levels-box">
            <div class="levels-title">日內關鍵點位地圖（Pivot 支撐阻力）</div>
            <div class="levels-grid">
              <div class="lv res"><div class="lv-lbl">強阻 R2</div><div class="lv-val">$#{fmt_price(m3[:levels][:r2], 0)}</div></div>
              <div class="lv res"><div class="lv-lbl">阻力 R1</div><div class="lv-val">$#{fmt_price(m3[:levels][:r1], 0)}</div></div>
              <div class="lv piv"><div class="lv-lbl">軸心 Pivot</div><div class="lv-val">$#{fmt_price(m3[:levels][:pivot], 0)}</div></div>
              <div class="lv sup"><div class="lv-lbl">支撐 S1</div><div class="lv-val">$#{fmt_price(m3[:levels][:s1], 0)}</div></div>
              <div class="lv sup"><div class="lv-lbl">強撐 S2</div><div class="lv-val">$#{fmt_price(m3[:levels][:s2], 0)}</div></div>
            </div>
          </div>

          <div class="discipline">
            <strong>今日紀律：</strong>#{esc(one_line_discipline(data))}
          </div>

          <div class="footer">
            <strong>風險及免責聲明：</strong>本圖卡由公開市場量化模型自動運算生成，僅供教學、量化研究與資訊參考用途，不構成任何投資建議、買賣要約、招攬或收益保證。黃金及貴金屬價格波動劇烈，過往表現不代表未來回報，投資者須獨立評估並自行承擔一切風險。
          </div>
        </div>
      </body>
      </html>
    HTML
  end

  # Pure-SVG backup card (works even without headless Chrome/Edge)
  def self.build_card_svg(data)
    date = data[:meta][:as_of_date]
    hkt  = data[:meta][:as_of_hkt]
    comp = data[:composite]
    m1   = data[:model1]
    m2   = data[:model2]
    m3   = data[:model3]
    m4   = data[:model4]
    c_hex = accent_hex(comp[:color])
    font = "'Noto Sans CJK TC','Noto Sans TC','Microsoft JhengHei','PingFang TC',sans-serif"

    rows = [
      ["M1 宏觀動能", short_m1_status(m1), m1[:color], "GLD 12M #{fmt_signed(m1[:gld_12m_ret])} | TIPS #{m1[:tips_10y][:latest]}% | DXY #{m1[:dxy][:latest]}"],
      ["M2 金銀套利", short_m2_status(m2), m2[:color], "GSR #{m2[:gsr_latest]} (#{format('%+.2fσ', m2[:zscore_1y])}) | 5Y第#{m2[:pct_5y]}% | 銀 $#{m2[:si_latest]}"],
      ["M3 短線結構", short_m3_status(m3), m3[:color], "RSI #{m3[:rsi14]} | 20EMA $#{fmt_price(m3[:ema20], 0)} | R1 $#{fmt_price(m3[:levels][:r1], 0)} / S1 $#{fmt_price(m3[:levels][:s1], 0)}"],
      ["M4 波動控倉", short_m4_status(m4), m4[:color], "GVZ #{m4[:gvz_latest]}% | ATR $#{fmt_price(m4[:atr14_usd], 1)} | 倉限 #{m4[:pos_cap_15_pct]}%"]
    ]

    cards_svg = rows.each_with_index.map do |(title, st, col, line), idx|
      y = 430 + idx * 168
      hex = accent_hex(col)
      <<~S
        <rect x="40" y="#{y}" width="1000" height="146" rx="18" fill="#101b32" stroke="#223558" stroke-width="2"/>
        <rect x="40" y="#{y}" width="10" height="146" rx="4" fill="#{hex}"/>
        <text x="72" y="#{y + 52}" fill="#ffffff" font-size="28" font-weight="800">#{esc(title)}</text>
        <rect x="740" y="#{y + 20}" width="276" height="46" rx="23" fill="#0a1222" stroke="#{hex}" stroke-width="2"/>
        <text x="878" y="#{y + 51}" fill="#{hex}" font-size="22" font-weight="800" text-anchor="middle">#{esc(st)}</text>
        <text x="72" y="#{y + 108}" fill="#cbd5e1" font-size="22" font-weight="600">#{esc(line)}</text>
      S
    end.join("\n")

    <<~SVG
      <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1080 1350" width="1080" height="1350" style="background:#070d19;font-family:#{font};">
        <rect width="1080" height="1350" fill="#070d19"/>
        <text x="44" y="76" fill="#ffffff" font-size="36" font-weight="900">黃金四大模型每日速報</text>
        <text x="44" y="112" fill="#93a7c7" font-size="20">#{esc(hkt)} ｜ 公開市場量化訊號</text>
        <rect x="40" y="140" width="1000" height="255" rx="22" fill="#121e38" stroke="#{c_hex}" stroke-width="3"/>
        <text x="72" y="192" fill="#93a7c7" font-size="20" font-weight="700">COMEX 黃金期貨 (GC=F)</text>
        <text x="72" y="268" fill="#ffffff" font-size="64" font-weight="900">$#{fmt_price(m3[:price])}</text>
        <text x="72" y="314" fill="#eab308" font-size="24" font-weight="700">綜合立場：#{esc(comp[:stance])}</text>
        <text x="72" y="362" fill="#cbd5e1" font-size="22">中長線多頭 #{comp[:recommended_long_pct]}% ｜ 短線上限 #{comp[:max_tactical_cap_pct]}% ｜ 1.5×ATR止損 $#{fmt_price(m4[:stop_1_5_atr], 0)}</text>
        #{cards_svg}
        <rect x="40" y="1115" width="1000" height="135" rx="18" fill="#0f192e" stroke="#38bdf8" stroke-width="2"/>
        <text x="72" y="1162" fill="#38bdf8" font-size="24" font-weight="800">關鍵點位：R1 $#{fmt_price(m3[:levels][:r1], 0)} ｜ Pivot $#{fmt_price(m3[:levels][:pivot], 0)} ｜ S1 $#{fmt_price(m3[:levels][:s1], 0)}</text>
        <text x="72" y="1212" fill="#e2eeff" font-size="18">免責聲明：僅供教學、量化研究與資訊參考用途，不構成任何投資建議、買賣要約或收益保證。</text>
        <text x="44" y="1308" fill="#7f95b8" font-size="16">#{date} ｜ 貴金屬價格波動劇烈，過往表現不代表未來回報，投資者須獨立評估並自行承擔一切風險。</text>
      </svg>
    SVG
  end

  # Preview & 1-click Copy/Download page for phone & desktop
  def self.build_preview_html(data, caption, png_exists)
    date = data[:meta][:as_of_date]
    hkt  = data[:meta][:as_of_hkt]
    img_src = png_exists ? "./whatsapp_latest.png?v=#{date}" : "./charts/whatsapp_summary.svg?v=#{date}"
    dl_name = "#{date}_gold_quant_whatsapp.#{png_exists ? 'png' : 'svg'}"

    <<~HTML
      <!DOCTYPE html>
      <html lang="zh-Hant">
      <head>
        <meta charset="UTF-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1.0" />
        <title>WhatsApp 頻道速報預覽 — #{date}</title>
        <style>
          :root { --bg:#070d19; --card:#101b32; --border:#233559; --text:#e6edf7; --muted:#93a7c7; --gold:#eab308; --green:#25D366; }
          * { box-sizing: border-box; }
          body { margin:0; background:var(--bg); color:var(--text); font-family:-apple-system,BlinkMacSystemFont,"PingFang TC","Noto Sans TC","Microsoft JhengHei",sans-serif; padding:24px 16px 60px; }
          .wrap { max-width: 960px; margin: 0 auto; }
          .topbar { display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:10px; margin-bottom:20px; }
          h1 { margin:0; font-size:22px; color:#fff; }
          .sub { color:var(--muted); font-size:13px; margin-top:4px; }
          .grid { display:grid; grid-template-columns: minmax(280px, 430px) 1fr; gap:22px; align-items:start; }
          @media (max-width: 820px) { .grid { grid-template-columns: 1fr; } }
          .panel { background:var(--card); border:1px solid var(--border); border-radius:16px; padding:18px; }
          .card-img { width:100%; height:auto; border-radius:12px; border:1px solid var(--border); display:block; }
          textarea { width:100%; min-height:360px; background:#091120; color:#e6edf7; border:1px solid var(--border); border-radius:10px; padding:14px; font-size:14px; line-height:1.6; font-family:inherit; resize:vertical; }
          .actions { display:flex; gap:10px; flex-wrap:wrap; margin-top:12px; }
          .btn { display:inline-flex; align-items:center; gap:6px; padding:10px 16px; border-radius:10px; border:1px solid var(--border); background:#162442; color:#fff; font-weight:700; font-size:13.5px; cursor:pointer; text-decoration:none; }
          .btn:hover { border-color:var(--gold); color:var(--gold); }
          .btn-wa { background:#128C7E; border-color:#25D366; color:#fff; }
          .btn-wa:hover { background:#0f766a; color:#fff; }
          .toast { color:#34d399; font-size:13px; font-weight:700; margin-left:8px; display:none; }
        </style>
      </head>
      <body>
        <div class="wrap">
          <div class="topbar">
            <div>
              <h1>📱 WhatsApp 頻道每日速報（圖卡 + 貼文）</h1>
              <div class="sub">更新時間：#{hkt} ｜ 4:5 手機黃金比例（1080×1350）</div>
            </div>
            <div style="display:flex;gap:8px;flex-wrap:wrap;">
              <a class="btn" href="../dashboard/index.html">互動儀表板</a>
              <a class="btn" href="./latest.html">完整圖文報告</a>
            </div>
          </div>

          <div class="grid">
            <div class="panel">
              <img class="card-img" src="#{img_src}" alt="黃金四大模型每日速報圖卡" />
              <div class="actions">
                <a class="btn btn-wa" href="#{img_src}" download="#{dl_name}">⬇️ 下載手機圖卡 PNG</a>
              </div>
            </div>

            <div class="panel">
              <div style="font-size:15px;font-weight:700;color:var(--gold);margin-bottom:10px;">精簡貼文（可直接貼上 WhatsApp 頻道）</div>
              <textarea id="wa-caption" readonly>#{esc(caption)}</textarea>
              <div class="actions">
                <button class="btn btn-wa" onclick="copyText()">📋 一鍵複製貼文文字</button>
                <a class="btn" href="./whatsapp_latest.txt" target="_blank">開啟純文字檔 (.txt)</a>
                <span id="toast" class="toast">✓ 已複製！</span>
              </div>
              <p style="font-size:12.5px;color:var(--muted);margin-top:14px;line-height:1.6;">
                提示：若已於 GitHub Secrets 設定 <code>WHAPI_TOKEN</code> / <code>WAHA_URL</code> / <code>WHATSAPP_WEBHOOK_URL</code> 與 <code>WHATSAPP_CHANNEL_ID</code>，系統將於每日 06:30 HKT 自動發送上述圖卡與文字至 WhatsApp 頻道。
              </p>
            </div>
          </div>
        </div>
        <script>
          function copyText() {
            const el = document.getElementById("wa-caption");
            el.select();
            navigator.clipboard.writeText(el.value).then(() => {
              const t = document.getElementById("toast");
              t.style.display = "inline";
              setTimeout(() => t.style.display = "none", 2200);
            });
          }
        </script>
      </body>
      </html>
    HTML
  end

  def self.find_browser
    is_win = RbConfig::CONFIG["host_os"] =~ /mswin|mingw|cygwin/i
    candidates =
      if is_win
        [
          'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
          'C:\Program Files\Microsoft\Edge\Application\msedge.exe',
          'C:\Program Files\Google\Chrome\Application\chrome.exe',
          'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe'
        ]
      else
        %w[google-chrome google-chrome-stable chromium chromium-browser]
      end

    candidates.each do |c|
      if is_win
        return c if File.exist?(c)
      else
        out, _err, st = Open3.capture3("which", c)
        return out.strip if st.success? && !out.strip.empty?
      end
    end
    nil
  end

  def self.render_png(card_html_path, png_out_path)
    browser = find_browser
    return false unless browser

    abs_html = File.expand_path(card_html_path)
    abs_png  = File.expand_path(png_out_path)
    file_url = abs_html.start_with?("/") ? "file://#{abs_html}" : "file:///#{abs_html.tr('\\', '/')}"

    # Try headless screenshot (1080x1350 exact viewport)
    flags = [
      "--headless",
      "--disable-gpu",
      "--no-sandbox",
      "--disable-dev-shm-usage",
      "--hide-scrollbars",
      "--force-device-scale-factor=1",
      "--window-size=1080,1350",
      "--screenshot=#{abs_png}",
      file_url
    ]
    _out, _err, st = Open3.capture3(browser, *flags)
    st.success? && File.exist?(abs_png) && File.size(abs_png) > 5_000
  rescue StandardError
    false
  end

  def self.generate(data, root)
    date = data[:meta][:as_of_date]
    wa_dir = File.join(root, "reports/whatsapp")
    FileUtils.mkdir_p(wa_dir)
    FileUtils.mkdir_p(File.join(root, "reports/charts"))

    caption = build_caption(data)
    txt_latest  = File.join(root, "reports/whatsapp_latest.txt")
    txt_archive = File.join(wa_dir, "#{date}_summary.txt")
    File.write(txt_latest, caption + "\n")
    File.write(txt_archive, caption + "\n")

    svg_path = File.join(root, "reports/charts/whatsapp_summary.svg")
    File.write(svg_path, build_card_svg(data))

    card_html_path = File.join(wa_dir, "card_render.html")
    File.write(card_html_path, build_card_html(data))

    png_latest  = File.join(root, "reports/whatsapp_latest.png")
    png_archive = File.join(wa_dir, "#{date}_summary.png")
    png_ok = render_png(card_html_path, png_latest)
    FileUtils.cp(png_latest, png_archive) if png_ok

    preview_html = build_preview_html(data, caption, png_ok)
    File.write(File.join(root, "reports/whatsapp_latest.html"), preview_html)

    {
      txt: txt_latest,
      svg: svg_path,
      png: png_ok ? png_latest : nil,
      preview: File.join(root, "reports/whatsapp_latest.html")
    }
  end
end
