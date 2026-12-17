/**
 * 每一頁共用的互動，取代 Chirpy 7.6.0 主題 bundle 的深淺色選單、下拉選單、tooltip、分類收合、回到頂端與圖片載入動畫。
 *
 * 頁面套用哪個深淺色，由 _includes/head.html 的內嵌腳本在渲染前決定，這裡只處理之後的切換。
 * 沿用主題的 localStorage `theme`（light、dark，跟隨系統時不存）與 <html> 的
 * data-bs-theme、data-theme-persisted，讀者原本的選擇才會保留，頂欄圖示的 CSS 也照舊。
 * 標記仍是 Bootstrap 的 data-bs-toggle、data-bs-placement 與 CSS class，
 * 因為還沒換掉的文章頁，同一份標記仍交給主題的 bundle。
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

  // data-bs-placement 只用到 top（預設）、bottom，以及程式碼複製鈕的 left
  function showTip(el, text = el.dataset.tooltip) {
    hideTip();
    const placement = el.dataset.bsPlacement || 'top';
    tip = document.createElement('div');
    tip.id = 'site-tooltip';
    tip.className = `tooltip bs-tooltip-${placement === 'left' ? 'start' : placement} show`;
    tip.setAttribute('role', 'tooltip');
    tip.style.cssText = 'position: absolute; top: 0; left: 0';
    tip.innerHTML = '<div class="tooltip-arrow" style="position: absolute"></div><div class="tooltip-inner"></div>';
    tip.lastChild.textContent = text;
    document.body.append(tip);

    const target = el.getBoundingClientRect();
    const { width, height } = tip.getBoundingClientRect();
    const arrow = tip.firstChild.getBoundingClientRect();
    // 位置與取整照 Popper：框取整數像素，文字才不會因為落在半個像素上而模糊。往左時取整的是右緣，箭頭才剛好碰到元素。
    // 箭頭用取整前的框位置與 clientWidth、clientHeight 算
    let left;
    let top;
    if (placement === 'left') {
      const raw = target.top + (target.height - height) / 2;
      left = Math.round(target.left - GAP) - width;
      top = Math.round(raw);
      tip.firstChild.style.top = `${Math.round(tip.clientHeight / 2 - arrow.height / 2 + target.top + target.height / 2 - raw - height / 2)}px`;
    } else {
      const center = target.left + target.width / 2;
      const raw = Math.min(Math.max(center - width / 2, 0), root.clientWidth - width);
      left = Math.round(raw);
      top = Math.round(placement === 'bottom' ? target.bottom + GAP : target.top - height - GAP);
      tip.firstChild.style.left = `${Math.round(tip.clientWidth / 2 - arrow.width / 2 + center - raw - width / 2)}px`;
    }
    tip.style.left = `${left + scrollX}px`;
    tip.style.top = `${top + scrollY}px`;
    el.setAttribute('aria-describedby', tip.id);
    touchClickable(true);
  }

  // assets/js/post.js 的複製按鈕用它顯示「已複製」
  window.siteTooltip = { show: showTip, hide: hideTip };

  document.querySelectorAll('[data-bs-toggle="tooltip"][title]').forEach((el) => {
    el.dataset.tooltip = el.title;
    el.removeAttribute('title');
    el.addEventListener('mouseenter', () => showTip(el));
    el.addEventListener('focus', () => showTip(el));
    el.addEventListener('mouseleave', hideTip);
    el.addEventListener('blur', hideTip);
  });

  // /categories/ 的子分類展開收合，照 Bootstrap Collapse 的高度轉場，圖示照主題的 category-collapse.js
  document.addEventListener('click', (event) => {
    const trigger = event.target.closest('a[data-bs-toggle="collapse"]');
    if (!trigger) return;
    event.preventDefault();
    const list = document.querySelector(trigger.hash);
    if (list.classList.contains('collapsing')) return;
    const open = !list.classList.contains('show');

    trigger.setAttribute('aria-expanded', open);
    const header = trigger.closest('.card-header');
    header.querySelector('.fa-folder, .fa-folder-open').className = `far fa-folder${open ? '-open' : ''} fa-fw`;
    header.querySelector('.fa-angle-down').classList.toggle('rotate', !open);
    header.classList.toggle('hide-border-bottom', open);

    // 讀 scrollHeight、offsetHeight 會強制排版，轉場才有起點
    if (open) {
      list.classList.replace('collapse', 'collapsing');
      list.style.height = '0px';
      list.style.height = `${list.scrollHeight}px`;
    } else {
      list.style.height = `${list.offsetHeight}px`;
      void list.offsetHeight;
      list.classList.remove('collapse', 'show');
      list.classList.add('collapsing');
      list.style.height = '';
    }
    setTimeout(() => {
      list.classList.replace('collapsing', 'collapse');
      list.classList.toggle('show', open);
      list.style.height = '';
    }, parseFloat(getComputedStyle(list).transitionDuration) * 1000);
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

  // 設了 lqip 的圖片先顯示模糊的小圖，這裡換成原圖，載完後拿掉 .blur（照主題的 img-loading.js）
  document.querySelectorAll('img[data-lqip="true"]').forEach((img) => {
    img.addEventListener('load', () => img.parentElement.classList.remove('blur'), { once: true });
    img.src = encodeURI(img.dataset.src);
    img.removeAttribute('data-src');
  });
})();
