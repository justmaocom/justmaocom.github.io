/**
 * 每一頁共用的互動，取代 Chirpy 7.6.0 主題 bundle 的深淺色選單、下拉選單、tooltip、回到頂端與圖片載入動畫。
 *
 * 頁面套用哪個深淺色，由 _includes/head.html 的內嵌腳本在渲染前決定，這裡只處理之後的切換。
 * 沿用主題的 localStorage `theme`（light、dark，跟隨系統時不存）與 <html> 的
 * data-bs-theme、data-theme-persisted，讀者原本的選擇才會保留，頂欄圖示的 CSS 也照舊。
 */
(() => {
  'use strict';

  const root = document.documentElement;

  // iOS Safari 只把點擊送給可點擊的元素，點空白處的 click 到不了 document，選單與 tooltip 就收不掉。
  // 比照 Bootstrap，打開時替 body 的直屬子元素加空的 mouseover 監聽，關閉時拿掉
  const noop = () => {};
  function touchClickable(on) {
    if (!('ontouchstart' in root)) return;
    for (const el of document.body.children) el[on ? 'addEventListener' : 'removeEventListener']('mouseover', noop);
  }

  const TOGGLE = '.dropdown > [data-bs-toggle="dropdown"]';

  function setOpen(toggle, open) {
    const menu = toggle.nextElementSibling;
    toggle.classList.toggle('show', open);
    menu.classList.toggle('show', open);
    toggle.setAttribute('aria-expanded', open);
    touchClickable(open);
    menu.style.left = menu.style.right = '';
    if (open && menu.getBoundingClientRect().right > root.clientWidth) {
      menu.style.left = 'auto';
      menu.style.right = '0';
    }
  }

  function closeAll(keep) {
    document.querySelectorAll(`${TOGGLE}.show`).forEach((toggle) => {
      if (toggle.parentElement !== keep) setOpen(toggle, false);
    });
  }

  // 用事件委派，因為語系選單由 i18n.js 在 DOMContentLoaded 才插入
  document.addEventListener('click', (event) => {
    const toggle = event.target.closest(TOGGLE);
    closeAll(toggle && toggle.parentElement);
    if (toggle) setOpen(toggle, !toggle.classList.contains('show'));
  });

  document.addEventListener('focusin', (event) => closeAll(event.target.closest('.dropdown')));

  document.addEventListener('keydown', (event) => {
    const down = event.key === 'ArrowDown';
    if (!down && event.key !== 'ArrowUp' && event.key !== 'Escape') return;
    const dropdown = event.target.closest('.dropdown');
    const toggle = dropdown && dropdown.querySelector(TOGGLE);
    if (!toggle) return;
    event.preventDefault();

    if (event.key === 'Escape') {
      if (toggle.classList.contains('show')) {
        setOpen(toggle, false);
        toggle.focus();
      }
      return;
    }

    setOpen(toggle, true);
    const items = [...toggle.nextElementSibling.querySelectorAll('.dropdown-item')];
    const index = items.indexOf(event.target);
    const next = index < 0 ? (down ? 0 : items.length - 1) : index + (down ? 1 : -1);
    items[Math.min(Math.max(next, 0), items.length - 1)].focus();
  });

  // _config.yml 的 theme_mode 固定深淺色時，頂欄沒有這個選單
  const modeMenu = document.querySelector('#mode-toggle + .dropdown-menu');

  if (modeMenu) {
    const KEY = 'theme';
    const dark = matchMedia('(prefers-color-scheme: dark)');
    const systemTheme = () => (dark.matches ? 'dark' : 'light');

    const items = modeMenu.querySelectorAll('.dropdown-item');
    const markActive = (mode) => items.forEach((item) => item.classList.toggle('active', item.dataset.themeMode === mode));

    markActive(localStorage.getItem(KEY) || 'system');

    modeMenu.addEventListener('click', (event) => {
      const item = event.target.closest('.dropdown-item');
      if (!item) return;
      const mode = item.dataset.themeMode;
      markActive(mode);
      if (mode === 'system') {
        localStorage.removeItem(KEY);
      } else {
        localStorage.setItem(KEY, mode);
      }
      root.toggleAttribute('data-theme-persisted', mode !== 'system');
      root.dataset.bsTheme = mode === 'system' ? systemTheme() : mode;
    });

    dark.addEventListener('change', () => {
      if (!localStorage.getItem(KEY)) root.dataset.bsTheme = systemTheme();
    });
  }

  // 與元素的距離 6px 照 Bootstrap 的預設 offset
  const GAP = 6;
  let tip = null;

  function hideTip() {
    if (!tip) return;
    touchClickable(false);
    document.querySelector(`[aria-describedby="${tip.id}"]`)?.removeAttribute('aria-describedby');
    tip.remove();
    tip = null;
  }

  function showTip(el) {
    hideTip();
    const below = el.dataset.bsPlacement === 'bottom';
    tip = document.createElement('div');
    tip.id = 'site-tooltip';
    tip.className = `tooltip bs-tooltip-${below ? 'bottom' : 'top'} show`;
    tip.setAttribute('role', 'tooltip');
    tip.style.cssText = 'position: absolute; top: 0; left: 0';
    tip.innerHTML = '<div class="tooltip-arrow" style="position: absolute"></div><div class="tooltip-inner"></div>';
    tip.lastChild.textContent = el.dataset.tooltip;
    document.body.append(tip);

    const target = el.getBoundingClientRect();
    const { width, height } = tip.getBoundingClientRect();
    // 取整數像素，文字才不會因為落在半個像素上而模糊。箭頭照 Popper 用取整前的位置算
    const center = target.left + target.width / 2;
    const raw = Math.min(Math.max(center - width / 2, 0), root.clientWidth - width);
    const top = Math.round(below ? target.bottom + GAP : target.top - height - GAP);
    tip.style.left = `${Math.round(raw) + scrollX}px`;
    tip.style.top = `${top + scrollY}px`;
    const arrow = tip.firstChild;
    arrow.style.left = `${Math.round(tip.clientWidth / 2 - arrow.getBoundingClientRect().width / 2 + center - raw - width / 2)}px`;
    el.setAttribute('aria-describedby', tip.id);
    touchClickable(true);
  }

  // post.js 用它在分享連結的複製鈕上顯示「已複製連結」
  window.siteTooltip = { show: showTip, hide: hideTip };

  document.querySelectorAll('[data-bs-toggle="tooltip"][title]').forEach((el) => {
    el.dataset.tooltip = el.title;
    el.removeAttribute('title');
    el.addEventListener('mouseenter', () => showTip(el));
    el.addEventListener('focus', () => showTip(el));
    el.addEventListener('mouseleave', hideTip);
    el.addEventListener('blur', hideTip);
  });

  // 頁尾進入畫面時，_includes/footer.html 的腳本會把它設成 hidden
  const backToTop = document.getElementById('back-to-top');
  addEventListener('scroll', () => backToTop.classList.toggle('show', scrollY > 50), { passive: true });
  backToTop.addEventListener('click', () => scrollTo({ top: 0 }));

  document.querySelectorAll('.shimmer > img').forEach((img) => {
    const done = () => img.parentElement.classList.remove('shimmer');
    if (img.complete) {
      done();
    } else {
      img.addEventListener('load', done, { once: true });
    }
  });
})();
