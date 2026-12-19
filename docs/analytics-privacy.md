# 分析工具、cookie 同意與隱私權政策

`_config.yml` 的 `analytics` 啟用 Google Analytics 與 Microsoft Clarity，只在 production 輸出。Chirpy 沒有內建 Clarity，由 `_includes/analytics/clarity.html` 接上主題 `head.html` 的 analytics 迴圈；`_includes/analytics/google.html` 覆寫自 Chirpy 7.6.0。兩支都不直接載入追蹤碼，而是把載入函式排進 `window.analyticsLoaders`，由 `assets/js/consent.js` 決定何時執行：

- 瀏覽器時區不在歐洲的訪客立即載入。
- 歐洲時區的訪客要在底部橫幅按「接受」才載入，選擇存在 localStorage 的 `analytics-consent`，頁尾的「Cookie 設定」可重新開啟橫幅。
- Clarity 只在訪客按了接受時送出 `consentv2` 同意訊號。

橫幅與「Cookie 設定」的文字寫在 `_data/locales/<lang>.yml` 的 `consent`，由 `_includes/metadata-hook.html` 放進 `consent.js` 的 `data-strings`。

在 `analytics` 啟用其他平台時，要從 Chirpy v7.6.0 原始碼取回對應的 `_includes/analytics/<平台>.html`，改成同樣的寫法。repo 沒有這些檔案，直接啟用會讓建置失敗；照搬不改則會繞過同意橫幅直接載入。

## 隱私權政策

隱私權政策頁（`_tabs/privacy.md` 與 `_tabs/<lang>/privacy.md`）逐項列出本站載入的追蹤碼、第三方服務與 localStorage 的鍵。下列情況要三個語系一起改，並更新頁首的「最後更新」日期：

- 新增或移除分析平台、第三方嵌入（留言、影片）或會寫入瀏覽器的功能。
- 改了 `consent.js` 的載入規則。
- 改了 listmonk 是否記錄訂閱 IP 的設定，或是 listmonk、SMTP2GO 是否追蹤開信與點擊的設定。頁面目前寫的是兩邊都沒有開追蹤。
