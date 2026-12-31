# 黃金量化交易模型（Gold Quantitative Trading Model）

- **線上即時互動儀表板（GitHub Pages）**：https://cheungkintai.github.io/gold-quant-model/
- **最新圖文並茂月／週訊號評論（永久連結）**：https://cheungkintai.github.io/gold-quant-model/reports/latest.html
- **📱 WhatsApp 頻道手機速報圖卡與精簡貼文**：https://cheungkintai.github.io/gold-quant-model/reports/whatsapp_latest.html （純圖檔：`reports/whatsapp_latest.png`｜純文字：`reports/whatsapp_latest.txt`）
- **原始 Gemini 研究來源**：https://gemini.google.com/app/ffa31cefaab0685d
- **運作成本**：$0 / 月（100% 公開免費數據：Yahoo Finance、FRED、CFTC Socrata + GitHub Actions 每日 06:30 HKT 自動更新）

---

## 目錄結構

```text
黃金量化交易模型/
├── README.md                                            # 本說明文件與項目索引
├── run_daily.sh                                         # macOS/Linux 一鍵更新腳本
├── run_daily.bat                                        # Windows 一鍵更新腳本
├── scripts/
│   ├── fetch_and_compute.rb                             # $0/月 四大模型日／週／月量化訊號引擎（Yahoo Finance / FRED / CFTC）
│   ├── svg_charts.rb                                    # 零依賴向量圖表生成器（5 張深海藍金風格 SVG 圖表）
│   ├── report_generator.rb                              # 防幻覺結構化完整評論生成器（Markdown + 可列印 PDF HTML + latest.html）
│   └── whatsapp_generator.rb                            # 手機專屬 WhatsApp 頻道速報圖卡（1080×1350 PNG）與精簡文字生成器
├── dashboard/
│   ├── index.html                                       # 互動式四大模型監察儀表板（支援直接雙擊開啟、懸停檢視與即時計算機）
│   └── data.js                                          # 自動同步的儀表板本地資料檔
├── data/
│   ├── signals_latest.json                              # 最新已驗證訊號 JSON 契約（Single Source of Truth）
│   └── history/YYYY-MM-DD.json                          # 每日歷史快照歸檔
├── reports/
│   ├── latest.html                                      # 永久自動跳轉至最新一期完整圖文報告
│   ├── whatsapp_latest.html                             # 手機速報圖卡預覽＋一鍵複製 WhatsApp 貼文頁面
│   ├── whatsapp_latest.png                              # 1080×1350 手機一頁看懂速報圖卡（PNG）
│   ├── whatsapp_latest.txt                              # WhatsApp 頻道精簡貼文（純文字）
│   ├── whatsapp/                                        # 每日 WhatsApp 速報圖卡與貼文歸檔
│   ├── charts/                                          # 5 張自動產出之高解析 SVG 圖表 + WhatsApp SVG 備援圖
│   ├── YYYY-MM-DD_黃金四大模型月週訊號研究評論.md           # 每日歸檔圖文 Markdown 評論
│   └── YYYY-MM-DD_黃金四大模型月週訊號研究評論.html         # 每日歸檔出版級 HTML 評論（支援一鍵列印／另存 PDF）
├── .github/workflows/daily_gold_signals.yml             # GitHub Actions 每日 06:30 HKT 自動排程與 WhatsApp／Telegram 推播
├── research/
│   ├── 01_黃金量化與演算法交易深度研究.md                  # Deep Research 報告 #1（完整 36,590 字 + LaTeX 公式 + 來源清單）
│   └── 02_黃金量化模型與監察報告系統架構.md                # Deep Research 報告 #2（完整 50,362 字 + 儀表板與自動報告系統架構）
├── signals/
│   └── 2026-12-29_免費版黃金四大模型交易訊號基準.md         # 原始 Gemini Turn 19 訊號基準
└── archive/
    └── gemini_conversation_full.md                       # 完整 20 輪 Gemini 對話原文（Turns 0–19）
```

### 快速使用方式（$0/月）

- **Windows**：雙擊執行 `run_daily.bat`（或終端執行 `ruby scripts/fetch_and_compute.rb`）
- **macOS / Linux**：執行 `./run_daily.sh`

執行完畢後，直接雙擊開啟 [dashboard/index.html](dashboard/index.html) 查看互動儀表板（或訪問 GitHub Pages 線上看板），並可檢視 `reports/latest.html`（完整版報告）與 `reports/whatsapp_latest.html`（WhatsApp 頻道手機速報圖卡＋一鍵複製貼文）。

### WhatsApp 頻道定期發送設定（GitHub Actions）

每日 06:30 HKT 自動產出 `reports/whatsapp_latest.png`（1080×1350 手機圖卡）與 `reports/whatsapp_latest.txt`（精簡貼文）。由於 Meta 官方 Cloud API 目前尚未原生開放向「WhatsApp 頻道（`@newsletter`）」發文，工作流已內建三種接軌模式（於 GitHub Repo → **Settings → Secrets and variables → Actions** 新增對應金鑰即自動啟用）：

1. **Whapi.cloud（最簡單全自動）**：新增 `WHAPI_TOKEN` 與 `WHATSAPP_CHANNEL_ID`（格式 `120363xxxxxxxxxxxx@newsletter`）。
2. **WAHA 自架開源方案（$0 API 費）**：新增 `WAHA_URL`、`WAHA_API_KEY`（選填）、`WHATSAPP_CHANNEL_ID`。
3. **通用 Webhook（Make.com / Zapier / n8n / Wassenger）**：新增 `WHATSAPP_WEBHOOK_URL`（與選填 `WHATSAPP_WEBHOOK_TOKEN`、`WHATSAPP_CHANNEL_ID`），每日自動 POST `{ date, image_url, caption, dashboard_url, report_url }`。
4. **零風險免費半自動備案**：設定 `TELEGRAM_BOT_TOKEN` + `TELEGRAM_CHAT_ID`，每日 06:30 HKT 自動把圖卡＋文字推送到你的手機 Telegram，長按一鍵轉發至 WhatsApp 頻道（或直接開啟 `reports/whatsapp_latest.html` 下載與複製）。

---

## 核心研究架構總覽

本研究將黃金（XAUUSD 現貨、COMEX GC/MGC 期貨與 GLD ETF）量化體系歸納為四大低相關性模型家族，並已設計出**免費版（\$0/月）**與**進階實盤版**兩套落地路線：

1. **模型一｜宏觀跨資產動能模型（Macro Cross-Asset Momentum）**
   - 指標：GLD × IEF 雙動能共振、10 年期 TIPS 實質利率（`DFII10`）、美元指數（DXY）、GLD × IBIT（BTC）週頻雙動能輪動、CFTC COT 管理基金淨倉位。
   - 定位：中長線方向性體制濾網（「衝浪型選手」），避免在實質利率高企與下跌體制逆勢硬扛。
2. **模型二｜統計套利與配對交易模型（Statistical Arbitrage & Pairs Trading）**
   - 指標：金銀比率（GSR）Z-Score、卡爾曼濾波（Kalman Filter）動態對沖比率、OU 過程半衰期強制時間停損、波動率風險平價配倉。
   - 定位：跨品種均值回歸（「橡皮筋理論」），並實證提醒避免單純以 GDX 替代實體金。
3. **模型三｜日內突破與流動性／SMC 微結構模型（Intraday Breakout & Microstructure）**
   - 指標：亞洲盤區間（HKT 06:00–15:00）、倫敦開盤（HKT 16:00–17:00）與歐美重疊時段（HKT 20:30–01:00）突破／流動性掃蕩（Liquidity Sweep、CHoCH、FVG、OB），以及一級宏觀數據與日切維護時段熔斷。
   - 定位：日內事件驅動與盤口狙擊（「黃雀在後的狙擊手」），不留隔夜風險。
4. **模型四｜機器學習與波動率體制模型（ML & Volatility Regime Models）**
   - 指標：GVZ（`GVZCLS`）、20 日已實現波動率、14 日 ATR、HAR-LSTM / Random Forest / XGBoost 波動率與體制預測，驅動波動率目標化倉位縮放 $W_t = \min(W_{\max}, \sigma_{\text{target}} / \hat{\sigma}_t)$。
   - 定位：全域風險控制與動態倉位總閘門（「智能油門與剎車」）。

### 最新基準訊號快照（2026-12-29，免費版規則）

| 模型 | 核心數值快照 | 訊號狀態 |
| --- | --- | --- |
| 模型 1：宏觀跨資產動能 | GLD 1Y `-20.2%`；IEF 1Y `-2.0%`；10Y TIPS `2.87%`；DXY `106.41` | 🔴 全面觀望（Sideline / Cash） |
| 模型 2：統計套利（金銀比） | GSR `84.6–85.7`（偏離 1 年均值 `+2.2σ`，5 年第 67 分位） | 🟡 觀察待觸發（Watchlist） |
| 模型 3：日內突破與結構 | 跌破上升趨勢線、受壓於下降通道、RSI 約 `38`、假期薄市 | 🟠 短線偏空防守（Bearish Bias） |
| 模型 4：波動率控倉引擎 | GVZ `26.96%`；20D 波動 `24.8%–25.4%`；14D ATR `$98.65/oz` | ⚠️ 高波降速（倉位上限 `55%–60%`，1.5× ATR 止損約 `$148`） |

> 完整訊號規則與 \$0/月自動化資料管道（`yfinance` + FRED CSV + CFTC Socrata + GitHub Actions）請見 [signals/2026-12-29_免費版黃金四大模型交易訊號基準.md](signals/2026-12-29_免費版黃金四大模型交易訊號基準.md)。

---

## 未自動匯出之附屬素材清單（供手動補充）

以下項目因 Gemini 網頁端跨網域安全隔離（`*.scf.usercontent.goog` 預覽畫布）或 Google 雲端硬碟授權限制，無法由瀏覽器自動下載；若需一併納入本專案，可手動從原對話匯出或從本機複製至 `assets/` 資料夾：

1. **Gemini 視覺簡報／教學筆記 Canvas**
   - Canvas #1：`黃金演算法交易主流模型`（2026-12-23，可於原對話右上角匯出 PPTX / PDF）
   - Canvas #3：`黃金行情分析與演算法交易完整教學筆記`（2026-12-24 第 5 版，可於原對話匯出 PDF）
2. **原對話 Turn 12 上傳之本機附件**
   - `泰有錢途 - 2026年12月21日.pptx`
   - `泰有錢途 - 2026年12月22日.pptx`
   - `泰有錢途 - 2026年12月23日.pptx`
   - `我正在做一個關於金價研究的教學內容影片_你幫我負責研究黃金與不同其他金屬的關係_包括金銀比率，金銅比.pdf`
   - `黃金比率解讀筆記.pdf`
   - 5 張上傳之黃金比率／實質利率圖表圖片
3. **對話中生成的簡報配圖**
   - Turn 4–7（四大模型概念與比喻投影片各 5 張）、Turn 9（隨機森林 vs. XGBoost 對比圖 1 張）、Turn 11（SMC 四大核心概念圖 1 張）
4. **關聯 YouTube 影片參考（均已保留連結於對話紀錄中）**
   - 直播教學三集：`D80aVwp0IQc`、`PZqvzGA3mSo`、`S2KKNexGHjc`
   - 量化靈感影片：`jMw-QlSW5iE`、`K6Yh8DuohT4`、`z6OMf-HB5qE`
