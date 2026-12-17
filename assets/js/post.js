/**
 * 文章頁的互動，取代 Chirpy 7.6.0 post.min.js 的目錄、圖片燈箱與複製按鈕。
 * 由 _includes/js-selector.html 在文章頁載入，排在 tocbot 與 GLightbox 之後。
 * 深淺色、tooltip 與圖片載入動畫在 assets/js/common.js，Mermaid 在 assets/js/mermaid-render.js。
 */
(() => {
  'use strict';

  const root = document.documentElement;

  // 寬版用側欄的目錄，窄版用頂端的目錄列與彈出視窗，選項照主題的 toc-desktop.js、toc-mobile.js
  if (document.querySelector('main > article[data-toc="true"]') && typeof tocbot !== 'undefined') {
    const desktop = matchMedia('(min-width: 1200px)');
    const shared = { contentSelector: '.content', ignoreSelector: '[data-toc-skip]', headingSelector: 'h2, h3, h4', orderedList: false, scrollSmooth: false };
    const DESKTOP = { ...shared, tocSelector: '#toc', headingsOffset: 32 };
    const MOBILE = { ...shared, tocSelector: '#toc-popup-content', collapseDepth: 4, headingsOffset: 48 };
    const popup = document.getElementById('toc-popup');
    let mobileReady = false;

    const lockScroll = (lock) => [root, document.body].forEach((el) => el.classList.toggle('overflow-hidden', lock));

    // closing 屬性觸發 CSS 的收合動畫，動畫結束才真的關閉
    function hidePopup() {
      popup.toggleAttribute('closing');
      popup.addEventListener('animationend', () => {
        popup.toggleAttribute('closing');
        popup.close();
      }, { once: true });
      lockScroll(false);
    }

    function initMobile() {
      mobileReady = true;
      const bar = document.getElementById('toc-bar');
      const closeButton = document.getElementById('toc-popup-close');
      // 文章開頭的目錄按鈕捲出畫面後，才顯示頂端的目錄列
      new IntersectionObserver((entries) => entries.forEach((entry) => bar.classList.toggle('invisible', entry.isIntersecting)), {
        rootMargin: `-${MOBILE.headingsOffset}px 0px 0px 0px`
      }).observe(document.getElementById('toc-solo-trigger'));

      document.querySelectorAll('.toc-trigger').forEach((trigger) => {
        trigger.onclick = () => {
          lockScroll(true);
          popup.showModal();
          closeButton.blur();
          popup.querySelector('li.is-active-li')?.scrollIntoView({ block: 'center' });
        };
      });
      popup.onclick = (event) => {
        if (popup.hasAttribute('closing')) return;
        const rect = event.target.getBoundingClientRect();
        if (event.clientX < rect.left || event.clientX > rect.right || event.clientY < rect.top || event.clientY > rect.bottom) hidePopup();
      };
      closeButton.onclick = hidePopup;
      popup.oncancel = (event) => {
        event.preventDefault();
        hidePopup();
      };
    }

    function renderMobile(refresh) {
      if (!mobileReady) initMobile();
      tocbot[refresh ? 'refresh' : 'init'](MOBILE);
      popup.querySelectorAll('.toc-link').forEach((link) => {
        link.onclick = hidePopup;
      });
    }

    if (desktop.matches) {
      tocbot.init(DESKTOP);
    } else {
      renderMobile(false);
    }
    document.getElementById('toc-wrapper').classList.remove('invisible');

    desktop.onchange = (event) => {
      if (event.matches) {
        if (popup.open) hidePopup();
        tocbot.refresh(DESKTOP);
      } else {
        renderMobile(true);
      }
    };
  }

  // 有深淺色兩版的圖片時，燈箱只收目前顏色那一版，切換深淺色時重建
  if (document.querySelector('.popup') && typeof GLightbox !== 'undefined') {
    const selector = () => `.popup:not(.${root.dataset.bsTheme === 'dark' ? 'light' : 'dark'})`;
    let lightbox = GLightbox({ selector: selector() });

    if (document.querySelector('.popup.light, .popup.dark')) {
      new MutationObserver(() => {
        lightbox.destroy();
        lightbox = GLightbox({ selector: selector() });
      }).observe(root, { attributes: true, attributeFilter: ['data-bs-theme'] });
    }
  }

  // 複製成功後，按鈕在 2 秒內不重複顯示提示（照主題的 clipboard.js）
  const TIMEOUT = 2000;

  function flash(button, done) {
    button.dataset.locked = '';
    window.siteTooltip?.show(button, button.dataset.titleSucceed);
    setTimeout(() => {
      delete button.dataset.locked;
      done?.();
    }, TIMEOUT);
  }

  document.querySelectorAll('.code-header > button').forEach((button) => {
    button.dataset.bsPlacement = 'left';
    button.addEventListener('click', () => {
      const code = button.parentElement.nextElementSibling.querySelector('code .rouge-code');
      // 主題的 ClipboardJS 複製選取範圍，不含結尾的換行
      navigator.clipboard.writeText(code.textContent.replace(/\n$/, '')).then(() => {
        if ('locked' in button.dataset) return;
        const icon = button.firstElementChild;
        icon.className = 'fas fa-check';
        flash(button, () => {
          if (button.hasAttribute('aria-describedby')) window.siteTooltip?.hide();
          icon.className = 'far fa-clipboard';
        });
      });
    });
  });

  // 提示在滑鼠移開時由 common.js 收起，下次停留時顯示原本的「分享連結」
  const copyLink = document.getElementById('copy-link');
  copyLink?.addEventListener('click', () => {
    if ('locked' in copyLink.dataset) return;
    navigator.clipboard.writeText(location.href).then(() => flash(copyLink));
  });
})();
