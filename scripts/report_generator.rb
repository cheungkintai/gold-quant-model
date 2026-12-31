# frozen_string_literal: true
# Generates illustrated Monthly / Weekly / Daily Gold Quantitative Signal Commentary
# Outputs both Markdown (with embedded local SVG charts) and print-ready publication HTML

require "fileutils"
require "date"
require "cgi"

module ReportGenerator
  def self.last_weekday_of_month(year, month)
    d = Date.new(year, month, -1)
    d -= 1 while d.saturday? || d.sunday?
    d
  end

  def self.weekly_row_status(rg, ri)
    if rg <= 0 && ri <= 0
      ["雙負（觸發避險）", "現金 33.3%"]
    elsif rg >= ri
      ["GLD 勝出", "GLD 33.3%"]
    else
      ["IBIT 勝出", "IBIT 33.3%"]
    end
  end

  def self.badge_emoji(color)
    case color
    when "green"  then "🟢"
    when "yellow" then "🟡"
    when "orange" then "🟠"
    when "red"    then "🔴"
    else "⚪"
    end
  end

  def self.badge_css(color)
    case color
    when "green"  then "badge-green"
    when "yellow" then "badge-yellow"
    when "orange" then "badge-orange"
    when "red"    then "badge-red"
    else "badge-muted"
    end
  end

  def self.fmt_signed(val, suffix = "%")
    format("%+.2f%s", val.to_f, suffix)
  end

  def self.fmt_comma(num)
    num.to_i.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
  end

  def self.generate(data, root)
    date = data[:meta][:as_of_date]
    hkt  = data[:meta][:as_of_hkt]
    comp = data[:composite]
    m1   = data[:model1]
    m2   = data[:model2]
    m3   = data[:model3]
    m4   = data[:model4]

    today_d = Date.parse(date)
    cur_month_num = today_d.month
    month_end_d = Date.new(today_d.year, today_d.month, -1)
    month_end_trading_d = last_weekday_of_month(today_d.year, today_d.month)
    days_to_me = (month_end_trading_d - today_d).to_i
    next_m = today_d >> 1
    next_ym_label = "#{next_m.year} 年 #{next_m.month} 月"
    next_ym_code = format("%04d-%02d", next_m.year, next_m.month)
    next_review_d = last_weekday_of_month(next_m.year, next_m.month)

    ym_label = "#{today_d.year} 年 #{cur_month_num} 月"
    report_period_tag =
      if days_to_me <= 2 && days_to_me >= 0
        "#{ym_label}底收官追蹤"
      elsif today_d.day <= 5
        "#{ym_label}初開局追蹤"
      else
        "#{date} 盤後量化追蹤"
      end

    month_end_timing_md =
      if days_to_me == 0
        "今日（**#{date}**）即為 **#{ym_label}** 最後交易日，本報告將從「**月頻定大局、週頻看輪動與籌碼、日頻控結構與波動**」三個層次，逐一檢視四大模型的實盤訊號與翻轉門檻。"
      elsif days_to_me == 1
        "明日（**#{month_end_trading_d}**）即為 **#{ym_label}** 最後交易日，本報告將從「**月頻定大局、週頻看輪動與籌碼、日頻控結構與波動**」三個層次，逐一檢視四大模型的實盤訊號與翻轉門檻。"
      elsif days_to_me > 1
        "距離本月月線收盤（**#{month_end_trading_d}**）尚餘 **#{days_to_me}** 日，本報告從「**月頻定大局、週頻看輪動與籌碼、日頻控結構與波動**」三個層次，逐一檢視四大模型的最新訊號與翻轉門檻。"
      else
        "本月月線已定案，本報告從「**月頻定大局、週頻看輪動與籌碼、日頻控結構與波動**」三個層次，持續追蹤四大模型訊號與下月（#{next_ym_label}）翻轉門檻。"
      end

    month_end_sec1_tag =
      if days_to_me == 0
        "今日月底收盤定案"
      elsif days_to_me == 1
        "明日月底收盤定案"
      else
        "月頻體制追蹤｜下次月檢 #{month_end_trading_d}"
      end

    w4_lbl, w4_alloc = weekly_row_status(m1[:weekly_gld_ibit][:ret_4w][:gld], m1[:weekly_gld_ibit][:ret_4w][:ibit])
    w8_lbl, w8_alloc = weekly_row_status(m1[:weekly_gld_ibit][:ret_8w][:gld], m1[:weekly_gld_ibit][:ret_8w][:ibit])
    w12_lbl, w12_alloc = weekly_row_status(m1[:weekly_gld_ibit][:ret_12w][:gld], m1[:weekly_gld_ibit][:ret_12w][:ibit])

    checklist_step1_md =
      if days_to_me == 0
        "**今日（#{date}）月線收盤確認**：檢視 GLD×IEF 收盤狀態（現為 #{m1[:monthly_regime][:label]}），#{next_ym_label}中長線配置維持 **#{comp[:recommended_long_pct]}%** 多頭，下一次月頻檢視日為 **#{next_review_d}**。"
      elsif days_to_me == 1
        "**明日（#{month_end_trading_d}）月線收盤確認**：檢視 GLD×IEF 收盤狀態（現為 #{m1[:monthly_regime][:label]}），#{next_ym_label}中長線配置預計維持 **#{comp[:recommended_long_pct]}%** 多頭，下一次月頻檢視日為 **#{next_review_d}**。"
      else
        "**本月月線收盤確認（#{month_end_trading_d}）**：追蹤 GLD 需重返 \$#{m1[:flip_thresholds][:gld_12m_base_price]}、IEF 需重返 \$#{m1[:flip_thresholds][:ief_12m_base_price]} 才觸發月頻體制切換；現階段維持 **#{comp[:recommended_long_pct]}%** 多頭紀律。"
      end

    checklist_step1_html = checklist_step1_md.gsub(/\*\*(.*?)\*\*/, '<strong>\1</strong>').gsub('\\$', '$')

    ou_text =
      if m2[:ou_half_life_days]
        "估計半衰期為 **#{m2[:ou_half_life_days]} 個交易日**（#{m2[:ou_stationary] ? '通過 ≤ 45 日定態門檻' : '超過 45 日上限，回歸速度過慢'}）"
      else
        "AR(1) 係數 $\\phi = #{m2[:ou_phi]} \\ge 0$，屬於**非定態發散狀態**（均值回歸機制暫時失效）"
      end

    ou_text_html =
      if m2[:ou_half_life_days]
        "估計半衰期為 <strong>#{m2[:ou_half_life_days]} 個交易日</strong>（#{m2[:ou_stationary] ? '通過 ≤ 45 日定態門檻' : '超過 45 日上限，回歸速度過慢'}）"
      else
        "AR(1) 係數 φ = #{m2[:ou_phi]} ≥ 0，屬於<strong>非定態發散狀態</strong>（均值回歸機制暫時失效）"
      end

    asian_line =
      if m3[:asian_session][:high]
        "$#{format('%.2f', m3[:asian_session][:low])} – $#{format('%.2f', m3[:asian_session][:high])}（波幅 $#{format('%.2f', m3[:asian_session][:range_usd])}；#{m3[:asian_session][:status]}）"
      else
        m3[:asian_session][:status]
      end

    # ================= MARKDOWN COMMENTARY =================
    md = <<~MD
      # 黃金四大模型月頻／週頻量化訊號深度評論（#{report_period_tag}）

      > **數據基準時間**：#{hkt} ｜ **系統成本**：#{data[:meta][:cost_tier]}  
      > **綜合立場**：#{badge_emoji(comp[:color])} **#{comp[:stance]}**（中長線建議多頭倉位：**#{comp[:recommended_long_pct]}%**｜短線戰術上限：**#{comp[:max_tactical_cap_pct]}%**）

      ---

      ## 執行摘要：最新訊號定調與核心結論

      #{comp[:headline]}

      截至 **#{hkt}**，COMEX 黃金主力期貨（`GC=F`）報 **\$#{format('%.2f', m3[:price])}/盎司**，較近 52 週高點（#{m3[:peak_2026][:date]} 之 \$#{format('%.2f', m3[:peak_2026][:high])}）累計回撤 **#{m3[:peak_2026][:drawdown_pct]}%**，#{cur_month_num} 月以來（MTD）變動 **#{fmt_signed(m1[:gc_mtd_ret])}**。與此同時，COMEX 白銀（`SI=F`）報 **\$#{format('%.2f', m2[:si_latest])}/盎司**，美元指數（DXY）報 **#{format('%.2f', m1[:dxy][:latest])}**（52 週區間 #{format('%.2f', m1[:dxy][:low_52w])}–#{format('%.2f', m1[:dxy][:high_52w])}），美國 10 年期 TIPS 實質殖利率報 **#{format('%.2f', m1[:tips_10y][:latest])}%**，10 年期名目美債殖利率（`^TNX`）報 **#{format('%.2f', m1[:nominal_10y][:live_tnx])}%**。

      #{month_end_timing_md}

      ### 四大模型即時訊號儀表板總覽

      | 模型家族 | 檢查頻率 | 最新關鍵讀數（驗證數據） | 當前燈號與狀態 | 核心操作紀律 |
      | --- | --- | --- | --- | --- |
      | **模型一：宏觀跨資產動能** | 月頻主訊號 + 週頻輪動 | GLD 12M **#{fmt_signed(m1[:gld_12m_ret])}**；IEF 12M **#{fmt_signed(m1[:ief_12m_ret])}**；TIPS **#{m1[:tips_10y][:latest]}%**；DXY **#{m1[:dxy][:latest]}** | #{badge_emoji(m1[:color])} #{m1[:monthly_regime][:label]} | 維持空倉／短債收息，切忌逆勢左側抄底 |
      | **模型二：統計套利（金銀比）** | 日頻 Z-Score + OU 檢定 | GSR **#{m2[:gsr_latest]}**（1Y Z-Score **#{format('%+.2fσ', m2[:zscore_1y])}**；5Y 第 **#{m2[:pct_5y]}** 分位） | #{badge_emoji(m2[:color])} #{m2[:label]} | 僅列觀察名單，待宏觀轉鴿與白銀企穩再部署配對 |
      | **模型三：日內突破與結構** | 日線／15m 亞盤區間 | 現價 **\$#{m3[:price]}** < 20EMA（\$#{m3[:ema20]}）& 50SMA（\$#{m3[:sma50]}）；RSI **#{m3[:rsi14]}** | #{badge_emoji(m3[:color])} #{m3[:label]} | 逢反彈壓力位偏空防守，嚴守當日平倉、減半倉位 |
      | **模型四：波動率控倉引擎** | 每日盤後校準 | GVZ **#{m4[:gvz_latest]}%**；20D 波動 **#{m4[:rv20_gc_pct]}%**；14D ATR **\$#{m4[:atr14_usd]}/oz** | #{badge_emoji(m4[:color])} #{m4[:regime]} | 倉位上限壓縮至 **#{m4[:pos_cap_15_pct]}%**（15%目標）；1.5×ATR 止損約 **\$#{m4[:stop_1_5_atr].round(0)}** |

      ---

      ## 一、月頻訊號檢視（#{month_end_sec1_tag}）：跨資產雙動能與宏觀濾網

      ![圖 1：模型一月頻宏觀訊號](charts/01_macro_regime_tips_dxy.svg)

      **1. GLD × IEF 雙動能體制與翻轉門檻**
      根據跨資產雙動能模型（GLD × IEF 12 個月總回報），只有當實體黃金與 7–10 年期美債同時錄得正年回報時，才確認處於實質利率下行或避險買盤共振的「狀態一（買入）」。目前（截至 #{m1[:gld_date]} 美股收市）：
      - **GLD（實體黃金 ETF）** 報 **\$#{m1[:gld_latest]}**，12 個月總回報為 **#{fmt_signed(m1[:gld_12m_ret])}**（#{cur_month_num} 月單月 #{fmt_signed(m1[:gld_mtd_ret])}），去年同期基準價為 **\$#{m1[:flip_thresholds][:gld_12m_base_price]}**（距離翻轉門檻 **#{format('%+.1f%%', m1[:flip_thresholds][:gld_dist_to_flip_pct])}**）。
      - **IEF（7–10 年美債 ETF）** 報 **\$#{m1[:ief_latest]}**，計入息票後的 12 個月總回報為 **#{fmt_signed(m1[:ief_12m_ret])}**（#{cur_month_num} 月單月 #{fmt_signed(m1[:ief_mtd_ret])}），距離去年同期基準價 **\$#{m1[:flip_thresholds][:ief_12m_base_price]}** 為 **#{format('%+.1f%%', m1[:flip_thresholds][:ief_dist_to_flip_pct])}**。
      - **月頻結論**：目前處於**「#{m1[:monthly_regime][:label]}」**，中長線建議黃金多頭配置為 **#{comp[:recommended_long_pct]}%**。

      **2. 實質利率與美元雙重逆風仍處高位**
      - **10 年期 TIPS 實質利率（`DFII10`）** 報 **#{m1[:tips_10y][:latest]}%**（近 1 個月變動 **#{format('%+d', m1[:tips_10y][:chg_1m_bps])} bps**、近 3 個月變動 **#{format('%+d', m1[:tips_10y][:chg_3m_bps])} bps**），遠高於 **2.50%** 的零息資產逆風警戒線；名目 10 年期美債殖利率（`^TNX`）更站上 **#{m1[:nominal_10y][:live_tnx]}%**（隱含 10 年通膨預期 `T10YIE` 為 **#{m1[:nominal_10y][:breakeven_10y]}%**）。
      - **美元指數（DXY）** 報 **#{m1[:dxy][:latest]}**，處於 52 週區間（#{m1[:dxy][:low_52w]}–#{m1[:dxy][:high_52w]}）之第 **#{m1[:dxy][:pct_52w]}%** 高位，且穩居 50 日均線（#{m1[:dxy][:sma50]}）與 200 日均線（#{m1[:dxy][:sma200]}）之上，均線多頭排列對金價構成剛性壓制。

      ---

      ## 二、週頻訊號檢視：黃金／比特幣輪動歸零與 CFTC 籌碼解讀

      ![圖 3：週頻雙動能輪動與 CFTC 籌碼](charts/03_weekly_gld_ibit_cot.svg)

      **1. GLD vs. IBIT（比特幣）4／8／12 週複合雙動能**
      每週再平衡的「實體黃金 vs. 數位黃金」複合輪動模型（等權檢視 4 週、8 週、12 週回報，勝者須大於 0% 才持倉，否則轉持現金）最新讀數如下：

      | 回溯週期 | GLD（實體黃金）回報 | IBIT（比特幣 ETF）回報 | 週頻勝者判定 | 對應權重配置 |
      | --- | --- | --- | --- | --- |
      | **4 週（20 交易日）** | #{fmt_signed(m1[:weekly_gld_ibit][:ret_4w][:gld])} | #{fmt_signed(m1[:weekly_gld_ibit][:ret_4w][:ibit])} | #{w4_lbl} | #{w4_alloc} |
      | **8 週（40 交易日）** | #{fmt_signed(m1[:weekly_gld_ibit][:ret_8w][:gld])} | #{fmt_signed(m1[:weekly_gld_ibit][:ret_8w][:ibit])} | #{w8_lbl} | #{w8_alloc} |
      | **12 週（60 交易日）** | #{fmt_signed(m1[:weekly_gld_ibit][:ret_12w][:gld])} | #{fmt_signed(m1[:weekly_gld_ibit][:ret_12w][:ibit])} | #{w12_lbl} | #{w12_alloc} |
      | **複合總配置** | **GLD #{m1[:weekly_gld_ibit][:allocation][:gld_pct]}%** | **IBIT #{m1[:weekly_gld_ibit][:allocation][:ibit_pct]}%** | — | **現金 #{m1[:weekly_gld_ibit][:allocation][:cash_pct]}%** |

      雙重非主權價值儲存資產同步承壓（現貨比特幣報 **\$#{fmt_comma(m1[:weekly_gld_ibit][:btc_latest])}**），印證當前並非單一商品回調，而是高實質利率主導的**跨資產流動性收緊**。

      **2. CFTC COMEX 黃金管理基金籌碼（每週更新）**
      根據 CFTC 最新一期報告（基準日 **#{m1[:cftc_cot][:report_date]}**）：
      - **管理基金（Managed Money）淨多單**：**#{fmt_comma(m1[:cftc_cot][:net_long])} 口**（多單 #{fmt_comma(m1[:cftc_cot][:mm_long])} 口 vs. 空單 #{fmt_comma(m1[:cftc_cot][:mm_short])} 口），較前週變動 **#{format('%+d', m1[:cftc_cot][:net_wow_chg])} 口**，佔總未平倉量（#{fmt_comma(m1[:cftc_cot][:open_interest])} 口）之 **#{m1[:cftc_cot][:net_pct_oi]}%**。
      - **COT 擁擠度指數**：52 週指數為 **#{m1[:cftc_cot][:cot_index_52w]}/100**、3 年指數為 **#{m1[:cftc_cot][:cot_index_3y]}/100**，屬於「**#{m1[:cftc_cot][:regime]}**」。多頭雖已顯著降槓桿（不再擁擠），但尚未跌至 `< 10` 的極端投降出清水位，右側反轉仍需耐心等待。

      ---

      ## 三、統計套利（金銀比 GSR）：橡皮筋拉至極端，但切忌盲目接飛刀

      ![圖 2：金銀比率 5 年走勢與 ±2σ 通道](charts/02_gsr_zscore_bands.svg)

      - **最新比率與統計偏離**：COMEX 金銀比（`GC=F / SI=F`）報 **#{m2[:gsr_latest]}**（對應 ETF 比率 `GLD / SLV` 為 **#{m2[:gld_slv_ratio]}**）。相較近 1 年均值（**#{m2[:mean_1y]}**，標準差 **#{m2[:std_1y]}**，年內區間 #{m2[:min_1y]}–#{m2[:max_1y]}），目前 Z-Score 高達 **#{format('%+.2fσ', m2[:zscore_1y])}**，已明確突破 $+2.0\\sigma$ 警戒線。
      - **為何系統僅亮「黃燈觀察（Watchlist）」而非立即進場？**
        1. **5 年長週期尚未達歷史極端**：以過去 5 年日線檢視，中位數為 **#{m2[:median_5y]}**，現時讀數僅位於 5 年第 **#{m2[:pct_5y]} 分位**，代表近 1 年的高 Z-Score 主要源於白銀年內暴跌 **#{fmt_signed(m2[:si_1y_ret])}**（遠遜於黃金之 #{fmt_signed(m2[:gc_1y_ret])}）。
        2. **OU 定態檢定警示**：對近 252 日對數金銀比執行奧恩斯坦–烏倫貝克（OU）回歸檢定，#{ou_text}。
        3. **宏觀體制逆風**：在 10Y TIPS 高於 2.50% 且工業需求承壓期，白銀高貝塔屬性易使其持續跑輸。
      - **未來觸發條件與風險平價配比**：待聯準會緊縮預期鬆動且白銀企穩反彈、OU 半衰期收斂回 45 日以內時，方啟動「多白銀／空黃金」配對。依過去 60 日年化波動率（黃金 **#{m2[:vol_gc_60_pct]}%** vs. 白銀 **#{m2[:vol_si_60_pct]}%**），標準風險平價配比為 **每做空 1 美元名義黃金，僅配置 #{m2[:risk_parity_silver_per_gold]} 美元名義白銀**，並嚴格設定最長 **#{m2[:max_holding_days]} 個交易日**未回歸即平倉之時間止損。

      ---

      ## 四、短線結構與日內關鍵地圖：均線空頭壓制與假期薄市防護

      ![圖 4：模型三 90 日價格結構與關鍵支撐阻力](charts/04_intraday_structure_levels.svg)

      - **趨勢與動能定位**：COMEX 黃金現報 **\$#{m3[:price]}**，全面受壓於 **20 EMA（\$#{m3[:ema20]}）**、**50 SMA（\$#{m3[:sma50]}）** 與 **200 SMA（\$#{m3[:sma200]}）** 之下；14 日 RSI 落於 **#{m3[:rsi14]}** 的弱勢區間，呈現標準空頭排列。
      - **最新亞盤區間（#{m3[:asian_session][:date_hkt]} HKT 06:00–15:00）**：#{asian_line}。
      - **關鍵支撐阻力地圖**：
        - **上方阻力**：日內軸心 **\$#{m3[:levels][:pivot]}** → 第一阻力 R1 **\$#{m3[:levels][:r1]}** → 第二阻力 R2 **\$#{m3[:levels][:r2]}** → 20 日均線／波段高壓 **\$#{m3[:ema20]} / \$#{m3[:levels][:swing_20d_high]}**
        - **下方支撐**：第一支撐 S1 **\$#{m3[:levels][:s1]}** → 第二支撐 S2 **\$#{m3[:levels][:s2]}** → 近 20 日低點 **\$#{m3[:levels][:swing_20d_low]}** → 近 60 日防線 **\$#{m3[:levels][:swing_60d_low]}**
      - **日內與月尾操作鐵律**：
        #{m3[:calendar_warnings].map { |w| "- #{w}" }.join("\n  ")}

      ---

      ## 五、波動率控倉引擎：主動踩剎車與動態 ATR 止損

      ![圖 5：模型四 GVZ 波動率與動態倉位上限](charts/05_volatility_sizing_regime.svg)

      - **高波動體制確認**：CBOE 黃金隱含波動率指數（`GVZCLS`，#{m4[:gvz_date]}）報 **#{m4[:gvz_latest]}%**（近 1 年第 **#{m4[:gvz_pct_1y]} 分位**），COMEX 黃金 20 日年化已實現波動率報 **#{m4[:rv20_gc_pct]}%**（60 日為 #{m4[:rv60_gc_pct]}%；GLD 20 日為 #{m4[:rv20_gld_pct]}%）。有效波動率 $\\hat{\\sigma}_t = \\max(\\text{GVZ}, \\text{RV}_{20}) = #{m4[:effective_vol_pct]}\\%$，已超過 25% 高波動降速警戒線。
      - **波動率目標倉位上限（$W_t = \\min(100\\%, \\sigma_{\\text{target}} / \\hat{\\sigma}_t)$）**：
        - **穩健型（目標年化波動 15%）**：最大倉位上限自動壓縮至 **#{m4[:pos_cap_15_pct]}%**（疊加年底假期薄市減半紀律，戰術短打上限不逾 **#{comp[:max_tactical_cap_pct]}%**）。
        - **進取型（目標年化波動 20%）**：最大倉位上限壓縮至 **#{m4[:pos_cap_20_pct]}%**。
      - **動態 ATR 止損尺規**：14 日 ATR 高達 **\$#{m4[:atr14_usd]}/盎司**（相當於現價的 **#{m4[:atr14_pct]}%**）。波段策略至少須預留 **1.5× ATR（約 \$#{m4[:stop_1_5_atr].round(0)}/oz）** 至 **2.0× ATR（約 \$#{m4[:stop_2_0_atr].round(0)}/oz）** 的止損緩衝，嚴禁在高金價、高波動環境沿用固定 \$10–\$20 點止損。

      ---

      ## 六、下階段觀察清單（Actionable Checklist｜#{next_ym_code}）

      1. #{checklist_step1_md}
      2. **每週三固定檢查**：追蹤 `GLD` vs. `IBIT` 4/8/12 週動能是否率先由負翻正（通常會早於 12 個月月頻模型 1–2 個月發出左側轉折預警）。
      3. **每週六固定檢查**：執行 `./run_daily.sh`（或 Windows 執行 `run_daily.bat`）拉取最新 CFTC COT 報告，觀察 52 週 COT 指數是否進一步回落至 `< 15` 的極端出清區。
      4. **金銀比套利解鎖條件**：持續監控 10Y TIPS 是否跌回 `2.50%` 以下及白銀能否築底止跌，一旦滿足定態與宏觀雙重條件，即可啟動高盈虧比「多銀空金」配對。

      ---

      *免責聲明：本報告由自動化 \$0/月 量化訊號系統依公開市場數據（Yahoo Finance、FRED、CFTC）實時運算生成，僅供量化研究、教學分析與策略監察參考，不構成任何投資建議。*
    MD

    md_path = File.join(root, "reports/#{date}_黃金四大模型月週訊號研究評論.md")
    File.write(md_path, md)

    # ================= ILLUSTRATED HTML REPORT (PRINT-READY PDF) =================
    svg1 = File.read(File.join(root, "reports/charts/01_macro_regime_tips_dxy.svg"))
    svg2 = File.read(File.join(root, "reports/charts/02_gsr_zscore_bands.svg"))
    svg3 = File.read(File.join(root, "reports/charts/03_weekly_gld_ibit_cot.svg"))
    svg4 = File.read(File.join(root, "reports/charts/04_intraday_structure_levels.svg"))
    svg5 = File.read(File.join(root, "reports/charts/05_volatility_sizing_regime.svg"))

    html = <<~HTML
      <!DOCTYPE html>
      <html lang="zh-Hant">
      <head>
        <meta charset="UTF-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1.0" />
        <title>黃金四大模型月週訊號研究評論 — #{date}</title>
        <style>
          :root {
            --bg: #070d19;
            --surface: #0f172a;
            --card: #131f38;
            --border: #233454;
            --text: #e6edf7;
            --muted: #93a7c7;
            --gold: #eab308;
            --gold-soft: rgba(234, 179, 8, 0.14);
            --red: #f87171;
            --orange: #fb923c;
            --yellow: #facc15;
            --green: #34d399;
            --cyan: #38bdf8;
          }
          * { box-sizing: border-box; }
          body {
            margin: 0;
            background: var(--bg);
            color: var(--text);
            font-family: -apple-system, BlinkMacSystemFont, "PingFang TC", "Noto Sans TC", "Microsoft JhengHei", sans-serif;
            line-height: 1.75;
            -webkit-font-smoothing: antialiased;
          }
          .container {
            max-width: 1020px;
            margin: 0 auto;
            padding: 36px 24px 80px;
          }
          .topbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            gap: 12px;
            margin-bottom: 22px;
            flex-wrap: wrap;
          }
          .pill {
            display: inline-flex;
            align-items: center;
            gap: 8px;
            font-size: 12.5px;
            padding: 6px 12px;
            border-radius: 999px;
            background: var(--gold-soft);
            color: var(--gold);
            border: 1px solid rgba(234, 179, 8, 0.35);
            font-weight: 600;
          }
          .actions { display: flex; gap: 10px; }
          .btn {
            background: var(--card);
            color: var(--text);
            border: 1px solid var(--border);
            padding: 8px 14px;
            border-radius: 8px;
            font-size: 13px;
            cursor: pointer;
            text-decoration: none;
            font-weight: 600;
          }
          .btn:hover { border-color: var(--gold); color: var(--gold); }
          .hero {
            background: linear-gradient(135deg, #111d36 0%, #0b1324 100%);
            border: 1px solid var(--border);
            border-top: 3px solid var(--gold);
            border-radius: 16px;
            padding: 30px 32px;
            margin-bottom: 28px;
          }
          .hero h1 {
            margin: 0 0 10px;
            font-size: 28px;
            line-height: 1.3;
            color: #fff;
          }
          .hero-meta {
            color: var(--muted);
            font-size: 13.5px;
            margin-bottom: 18px;
          }
          .stance-banner {
            display: flex;
            flex-wrap: wrap;
            align-items: center;
            justify-content: space-between;
            gap: 16px;
            padding: 16px 20px;
            border-radius: 12px;
            background: rgba(248, 113, 113, 0.1);
            border: 1px solid rgba(248, 113, 113, 0.38);
          }
          .stance-banner.green {
            background: rgba(52, 211, 153, 0.12);
            border-color: rgba(52, 211, 153, 0.4);
          }
          .stance-banner.yellow {
            background: rgba(250, 204, 21, 0.12);
            border-color: rgba(250, 204, 21, 0.4);
          }
          .stance-title { font-size: 19px; font-weight: 800; color: #fff; }
          .stance-sub { font-size: 13.5px; color: #dbe7fb; margin-top: 4px; }
          .kpi-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(175px, 1fr));
            gap: 14px;
            margin: 22px 0 28px;
          }
          .kpi {
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 12px;
            padding: 16px 18px;
          }
          .kpi-label { font-size: 12px; color: var(--muted); margin-bottom: 6px; }
          .kpi-val { font-size: 22px; font-weight: 800; color: #fff; }
          .kpi-sub { font-size: 12px; color: var(--gold); margin-top: 4px; }
          section {
            background: var(--surface);
            border: 1px solid var(--border);
            border-radius: 16px;
            padding: 26px 28px;
            margin-bottom: 24px;
          }
          h2 {
            margin: 0 0 14px;
            font-size: 20px;
            color: var(--gold);
            border-bottom: 1px solid var(--border);
            padding-bottom: 10px;
          }
          h3 { font-size: 16px; color: #fff; margin: 18px 0 8px; }
          p { margin: 10px 0; color: #d7e2f4; }
          ul, ol { margin: 10px 0 12px 20px; color: #d7e2f4; }
          li { margin-bottom: 6px; }
          .chart-box {
            margin: 18px 0;
            border-radius: 12px;
            overflow: hidden;
            border: 1px solid var(--border);
          }
          .chart-box svg { width: 100%; height: auto; display: block; }
          table {
            width: 100%;
            border-collapse: collapse;
            margin: 14px 0;
            font-size: 13.5px;
          }
          th, td {
            text-align: left;
            padding: 11px 12px;
            border-bottom: 1px solid var(--border);
          }
          th { color: var(--gold); background: rgba(234, 179, 8, 0.07); font-weight: 700; }
          .badge {
            display: inline-block;
            padding: 3px 10px;
            border-radius: 999px;
            font-size: 12px;
            font-weight: 700;
          }
          .badge-red { background: rgba(248,113,113,0.18); color: #fca5a5; border: 1px solid rgba(248,113,113,0.4); }
          .badge-yellow { background: rgba(250,204,21,0.16); color: #fde047; border: 1px solid rgba(250,204,21,0.4); }
          .badge-orange { background: rgba(251,146,60,0.18); color: #fdba74; border: 1px solid rgba(251,146,60,0.4); }
          .badge-green { background: rgba(52,211,153,0.18); color: #6ee7b7; border: 1px solid rgba(52,211,153,0.4); }
          .badge-muted { background: rgba(147,167,199,0.18); color: #cbd5e1; }
          .callout {
            background: rgba(56, 189, 248, 0.08);
            border-left: 3px solid var(--cyan);
            padding: 14px 16px;
            border-radius: 8px;
            margin: 14px 0;
            font-size: 14px;
          }
          .footer {
            text-align: center;
            color: var(--muted);
            font-size: 12px;
            margin-top: 28px;
          }
          @media print {
            body { background: #fff; color: #111; }
            .topbar { display: none; }
            section, .hero, .kpi { break-inside: avoid; }
            .chart-box { break-inside: avoid; }
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="topbar">
            <span class="pill">黃金量化交易模型｜$0/月 自動化研究評論</span>
            <div class="actions">
              <a class="btn" href="../dashboard/index.html">開啟即時互動儀表板</a>
              <a class="btn" href="./whatsapp_latest.html">📱 WhatsApp 速報圖卡</a>
              <button class="btn" onclick="window.print()">列印 / 另存 PDF</button>
            </div>
          </div>

          <header class="hero">
            <h1>黃金四大模型月頻／週頻量化訊號深度評論（#{report_period_tag}）</h1>
            <div class="hero-meta">
              數據更新：#{hkt} ｜ 數據源：Yahoo Finance、FRED 公開 CSV、CFTC Socrata 公開 API ｜ 運行成本：$0 / 月
            </div>
            <div class="stance-banner #{comp[:color]}">
              <div>
                <div class="stance-title">綜合訊號：#{badge_emoji(comp[:color])} #{comp[:stance]}</div>
                <div class="stance-sub">#{comp[:headline]}</div>
              </div>
              <div style="text-align:right;min-width:190px;">
                <div style="font-size:12px;color:#93a7c7;">中長線建議倉位 / 短線戰術上限</div>
                <div style="font-size:24px;font-weight:800;color:#eab308;">#{comp[:recommended_long_pct]}% / #{comp[:max_tactical_cap_pct]}%</div>
              </div>
            </div>

            <div class="kpi-grid">
              <div class="kpi">
                <div class="kpi-label">COMEX 黃金 (GC=F)</div>
                <div class="kpi-val">$#{format('%.2f', m3[:price])}</div>
                <div class="kpi-sub">#{cur_month_num}月 #{fmt_signed(m1[:gc_mtd_ret])}｜距52W峰值 #{m3[:peak_2026][:drawdown_pct]}%</div>
              </div>
              <div class="kpi">
                <div class="kpi-label">10Y TIPS 實質利率</div>
                <div class="kpi-val">#{format('%.2f%%', m1[:tips_10y][:latest])}</div>
                <div class="kpi-sub">名目10Y #{m1[:nominal_10y][:live_tnx]}%｜門檻 &gt;2.5%逆風</div>
              </div>
              <div class="kpi">
                <div class="kpi-label">美元指數 (DXY)</div>
                <div class="kpi-val">#{format('%.2f', m1[:dxy][:latest])}</div>
                <div class="kpi-sub">52週分位 #{m1[:dxy][:pct_52w]}%（多頭壓制）</div>
              </div>
              <div class="kpi">
                <div class="kpi-label">金銀比率 (GSR)</div>
                <div class="kpi-val">#{format('%.2f', m2[:gsr_latest])}</div>
                <div class="kpi-sub">1Y Z-Score #{format('%+.2fσ', m2[:zscore_1y])}｜5Y第#{m2[:pct_5y]}分位</div>
              </div>
              <div class="kpi">
                <div class="kpi-label">波動率 GVZ / 14D ATR</div>
                <div class="kpi-val">#{format('%.2f%%', m4[:gvz_latest])}</div>
                <div class="kpi-sub">ATR $#{format('%.1f', m4[:atr14_usd])}｜15%目標倉限 #{m4[:pos_cap_15_pct]}%</div>
              </div>
            </div>
          </header>

          <section>
            <h2>四大模型訊號總覽表（日／週／月全頻譜）</h2>
            <table>
              <thead>
                <tr>
                  <th>模型家族</th>
                  <th>檢查週期</th>
                  <th>最新已驗證讀數</th>
                  <th>當前燈號與狀態</th>
                  <th>紀律建議</th>
                </tr>
              </thead>
              <tbody>
                <tr>
                  <td><strong>模型一：宏觀跨資產動能</strong></td>
                  <td>月頻 + 週頻</td>
                  <td>GLD 12M #{fmt_signed(m1[:gld_12m_ret])}；IEF 12M #{fmt_signed(m1[:ief_12m_ret])}；TIPS #{m1[:tips_10y][:latest]}%</td>
                  <td><span class="badge #{badge_css(m1[:color])}">#{m1[:monthly_regime][:label]}</span></td>
                  <td>中長線維持空倉持短債收息</td>
                </tr>
                <tr>
                  <td><strong>模型二：統計套利（金銀比）</strong></td>
                  <td>日頻 + OU檢定</td>
                  <td>GSR #{m2[:gsr_latest]}（Z=#{format('%+.2fσ', m2[:zscore_1y])}；5Y第#{m2[:pct_5y]}分位）</td>
                  <td><span class="badge #{badge_css(m2[:color])}">#{m2[:label]}</span></td>
                  <td>列觀察名單，待降息預期與白銀企穩</td>
                </tr>
                <tr>
                  <td><strong>模型三：日內突破與結構</strong></td>
                  <td>日線 + 15m亞盤</td>
                  <td>現價 $#{m3[:price]} &lt; 20EMA($#{m3[:ema20]})；RSI #{m3[:rsi14]}</td>
                  <td><span class="badge #{badge_css(m3[:color])}">#{m3[:label]}</span></td>
                  <td>反彈壓力位偏空防守，當日平倉</td>
                </tr>
                <tr>
                  <td><strong>模型四：波動率控倉引擎</strong></td>
                  <td>每日盤後</td>
                  <td>GVZ #{m4[:gvz_latest]}%｜20D RV #{m4[:rv20_gc_pct]}%｜ATR $#{m4[:atr14_usd]}</td>
                  <td><span class="badge #{badge_css(m4[:color])}">#{m4[:regime]}</span></td>
                  <td>倉位上限 #{m4[:pos_cap_15_pct]}%；1.5×ATR 止損 $#{m4[:stop_1_5_atr].round(0)}</td>
                </tr>
              </tbody>
            </table>
          </section>

          <section>
            <h2>一、月頻訊號檢視（#{month_end_sec1_tag}）</h2>
            <p>跨資產雙動能模型要求黃金 ETF（GLD）與 7–10 年期美債 ETF（IEF）之 12 個月總回報同時為正方進場做多。目前（截至 #{m1[:gld_date]}）GLD 12 個月總回報為 <strong>#{fmt_signed(m1[:gld_12m_ret])}</strong>（去年同期基準 $#{m1[:flip_thresholds][:gld_12m_base_price]}，距翻正門檻 #{format('%+.1f%%', m1[:flip_thresholds][:gld_dist_to_flip_pct])}），IEF 12 個月總回報為 <strong>#{fmt_signed(m1[:ief_12m_ret])}</strong>（距翻正門檻 $#{m1[:flip_thresholds][:ief_12m_base_price]} 為 #{format('%+.1f%%', m1[:flip_thresholds][:ief_dist_to_flip_pct])}）。當前月頻體制為<strong>#{m1[:monthly_regime][:label]}</strong>。</p>
            <div class="callout">
              <strong>宏觀雙逆風確認：</strong>10 年期 TIPS 實質利率報 <strong>#{m1[:tips_10y][:latest]}%</strong>（遠高於 2.50% 警戒線，近 3 個月變動 #{format('%+d', m1[:tips_10y][:chg_3m_bps])} bps），美元指數報 <strong>#{m1[:dxy][:latest]}</strong> 站上 50/200 日均線且位於 52 週第 <strong>#{m1[:dxy][:pct_52w]}%</strong> 高位，持續壓制零息黃金估值。
            </div>
            <div class="chart-box">#{svg1}</div>
          </section>

          <section>
            <h2>二、週頻訊號檢視：黃金／比特幣雙動能輪動與 CFTC 機構籌碼</h2>
            <p>週頻複合輪動模型（GLD vs. IBIT 等權 4／8／12 週回報）顯示兩大非主權避險／儲值資產同步走弱，4 週（GLD #{fmt_signed(m1[:weekly_gld_ibit][:ret_4w][:gld])} vs. IBIT #{fmt_signed(m1[:weekly_gld_ibit][:ret_4w][:ibit])}）、8 週（#{fmt_signed(m1[:weekly_gld_ibit][:ret_8w][:gld])} vs. #{fmt_signed(m1[:weekly_gld_ibit][:ret_8w][:ibit])}）及 12 週（#{fmt_signed(m1[:weekly_gld_ibit][:ret_12w][:gld])} vs. #{fmt_signed(m1[:weekly_gld_ibit][:ret_12w][:ibit])}）全數為負，觸發 <strong>#{m1[:weekly_gld_ibit][:allocation][:cash_pct]}% 現金避險</strong>。</p>
            <p>CFTC 最新一期（#{m1[:cftc_cot][:report_date]}）COMEX 黃金管理基金淨多單報 <strong>#{fmt_comma(m1[:cftc_cot][:net_long])} 口</strong>（週變動 #{format('%+d', m1[:cftc_cot][:net_wow_chg])} 口，佔未平倉量 #{m1[:cftc_cot][:net_pct_oi]}%），52 週 COT 指數 <strong>#{m1[:cftc_cot][:cot_index_52w]}/100</strong>、3 年指數 <strong>#{m1[:cftc_cot][:cot_index_3y]}/100</strong>，屬於「#{m1[:cftc_cot][:regime]}」——籌碼已去泡沫但尚未進入 `&lt; 15` 的極端恐慌抄底區。</p>
            <div class="chart-box">#{svg3}</div>
          </section>

          <section>
            <h2>三、統計套利（金銀比 GSR）：橡皮筋拉緊，嚴守定態濾網</h2>
            <p>COMEX 金銀比最新報 <strong>#{m2[:gsr_latest]}</strong>（1 年均值 #{m2[:mean_1y]}，Z-Score 達 <strong>#{format('%+.2fσ', m2[:zscore_1y])}</strong>），已顯著突破 +2σ 門檻。然而拉長至 5 年僅處於第 <strong>#{m2[:pct_5y]} 分位</strong>（5 年中位數 #{m2[:median_5y]}），且近 252 日對數金銀比 OU 檢定顯示：#{ou_text_html}。</p>
            <p>因此系統將模型二鎖定為<strong>觀察待觸發（Watchlist）</strong>。未來若聯準會緊縮預期緩和、白銀止跌企穩且半衰期回歸 45 日內，進場「多銀空金」須採<strong>風險平價配倉</strong>（60 日波動率：金 #{m2[:vol_gc_60_pct]}% vs. 銀 #{m2[:vol_si_60_pct]}% → 每空 1 美元黃金僅配 <strong>#{m2[:risk_parity_silver_per_gold]} 美元</strong>名義白銀，並設最長 #{m2[:max_holding_days]} 交易日時間止損）。</p>
            <div class="chart-box">#{svg2}</div>
          </section>

          <section>
            <h2>四、日內結構與關鍵點位地圖</h2>
            <p>COMEX 黃金現價 <strong>$#{m3[:price]}</strong> 全面處於 20 EMA（$#{m3[:ema20]}）、50 SMA（$#{m3[:sma50]}）與 200 SMA（$#{m3[:sma200]}）下方，14 日 RSI 為 <strong>#{m3[:rsi14]}</strong>。最新亞盤區間（#{m3[:asian_session][:date_hkt]} HKT 06:00–15:00）：<strong>#{asian_line}</strong>。</p>
            <table>
              <thead>
                <tr><th>類型</th><th>第一道</th><th>第二道</th><th>波段結構參考</th></tr>
              </thead>
              <tbody>
                <tr><td><strong>上方阻力</strong></td><td>R1：$#{m3[:levels][:r1]}</td><td>R2：$#{m3[:levels][:r2]}</td><td>20EMA $#{m3[:ema20]} / 20日高點 $#{m3[:levels][:swing_20d_high]}</td></tr>
                <tr><td><strong>多空軸心</strong></td><td colspan="3">Pivot：$#{m3[:levels][:pivot]}</td></tr>
                <tr><td><strong>下方支撐</strong></td><td>S1：$#{m3[:levels][:s1]}</td><td>S2：$#{m3[:levels][:s2]}</td><td>20日低點 $#{m3[:levels][:swing_20d_low]} / 60日低點 $#{m3[:levels][:swing_60d_low]}</td></tr>
              </tbody>
            </table>
            <ul>
              #{m3[:calendar_warnings].map { |w| "<li>#{w}</li>" }.join("\n              ")}
            </ul>
            <div class="chart-box">#{svg4}</div>
          </section>

          <section>
            <h2>五、波動率控倉引擎與 #{next_ym_label} 行動清單</h2>
            <p>CBOE 黃金波動率 <strong>GVZ = #{m4[:gvz_latest]}%</strong>（近 1 年第 #{m4[:gvz_pct_1y]} 分位），20 日已實現波動率 <strong>#{m4[:rv20_gc_pct]}%</strong>，14 日 ATR 達 <strong>$#{m4[:atr14_usd]}/盎司（#{m4[:atr14_pct]}%）</strong>。依波動率目標公式，穩健型（15% 目標）倉位上限自動壓縮至 <strong>#{m4[:pos_cap_15_pct]}%</strong>（進取 20% 目標上限為 <strong>#{m4[:pos_cap_20_pct]}%</strong>），波段止損寬度應採 1.5×–2.0× ATR（約 <strong>$#{m4[:stop_1_5_atr].round(0)}–$#{m4[:stop_2_0_atr].round(0)}/oz</strong>）。</p>
            <div class="chart-box">#{svg5}</div>
            <h3>#{next_ym_label} 紀律檢查清單</h3>
            <ol>
              <li>#{checklist_step1_html}</li>
              <li><strong>每週三檢視週頻領先訊號</strong>：觀察 GLD 與 IBIT 4 週動能是否率先翻正，作為中長線拐點的領先預警。</li>
              <li><strong>每週六更新 CFTC COT</strong>：留意 52 週 COT 指數是否跌破 15 進入極端籌碼出清區。</li>
              <li><strong>金銀比解鎖條件</strong>：待 10Y TIPS 回落至 2.50% 下方且白銀止跌企穩，再啟動風險平價配對交易。</li>
            </ol>
          </section>

          <div class="footer">
            由 $0/月 黃金量化訊號引擎自動生成（#{hkt}）｜僅供量化研究與教育參考，不構成個別投資建議
          </div>
        </div>
      </body>
      </html>
    HTML

    html_filename = "#{date}_黃金四大模型月週訊號研究評論.html"
    html_path = File.join(root, "reports/#{html_filename}")
    File.write(html_path, html)

    # Permanent latest report redirect (so bookmarks never expire)
    encoded_target = CGI.escape(html_filename).gsub("+", "%20")
    latest_redirect = <<~REDIRECT
      <!DOCTYPE html>
      <html lang="zh-Hant">
      <head>
        <meta charset="UTF-8" />
        <meta http-equiv="refresh" content="0; url=./#{encoded_target}" />
        <meta name="viewport" content="width=device-width, initial-scale=1.0" />
        <title>黃金四大模型最新研究評論（#{date}）</title>
        <style>
          body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: #070d19; color: #e6edf7; font-family: -apple-system, BlinkMacSystemFont, "PingFang TC", "Noto Sans TC", sans-serif; }
          a { color: #eab308; font-weight: 700; }
        </style>
      </head>
      <body>
        <p>正在前往最新黃金量化研究評論（#{date}）……若未自動跳轉，請點擊 <a href="./#{encoded_target}">開啟最新報告</a>。</p>
      </body>
      </html>
    REDIRECT
    File.write(File.join(root, "reports/latest.html"), latest_redirect)

    [md_path, html_path]
  end
end
