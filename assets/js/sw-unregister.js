---
permalink: /sw.min.js
# 本站已移除 PWA（#263），這支取代主題的 service worker。回訪讀者的瀏覽器裡還有舊的那支，它先讀快取，會一直給舊頁面。
# 瀏覽器每次換頁都會重抓這個網址檢查更新，換上這支後就刪掉主題的快取並取消註冊，之後直接走網路。
# 不要刪掉這個檔案。更新檢查拿到 404 時，瀏覽器會保留舊的 service worker。
---
self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((key) => key.startsWith('chirpy-')).map((key) => caches.delete(key))))
      .then(() => self.registration.unregister()),
  );
});
