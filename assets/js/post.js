/**
 * 文章頁的互動，取代 Chirpy 7.6.0 post.min.js 的目錄、圖片燈箱與複製按鈕。
 * 由 _includes/js-selector.html 在文章頁載入，排在 tocbot 與 GLightbox 之後。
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

  // 複製成功後，按鈕在 2 秒內顯示「已複製」且不重複複製（照主題的 clipboard.js）。
  // 鎖定用主題的 timeout 屬性，_sass/base/_syntax.scss 靠它把程式碼的複製鈕標成強調色
  const TIMEOUT = 2000;

  function flash(button, done) {
    button.setAttribute('timeout', '');
    setTimeout(() => {
      button.removeAttribute('timeout');
      done?.();
    }, TIMEOUT);
  }

  // 換行鈕只在程式碼超出區塊寬度時顯示，開啟後保持顯示才關得掉。
  // 也觀察表格：字型載入後程式碼變寬，區塊本身的大小不會變
  document.querySelectorAll('.code-header > [data-wrap]').forEach((button) => {
    const block = button.parentElement.nextElementSibling;
    const update = () => {
      button.hidden = !block.classList.contains('wrap') && block.scrollWidth <= block.clientWidth;
    };
    const observer = new ResizeObserver(update);
    const table = block.querySelector('table');
    observer.observe(block);
    if (table) observer.observe(table);
    button.addEventListener('click', () => {
      button.setAttribute('aria-pressed', block.classList.toggle('wrap'));
    });
  });

  document.querySelectorAll('.code-header > [data-title-succeed]').forEach((button) => {
    button.addEventListener('click', () => {
      const code = button.parentElement.nextElementSibling.querySelector('code .rouge-code');
      // 主題的 ClipboardJS 複製選取範圍，不含結尾的換行
      navigator.clipboard.writeText(code.textContent.replace(/\n$/, '')).then(() => {
        if (button.hasAttribute('timeout')) return;
        // 點擊時才讀：快取裡的舊 HTML 沒有文字 <span>，出錯只影響這次點擊，不會中斷整支腳本
        const [icon, label] = button.children;
        const text = label.textContent;
        icon.className = 'fas fa-check';
        label.textContent = button.dataset.titleSucceed;
        flash(button, () => {
          icon.className = 'far fa-copy';
          label.textContent = text;
        });
      });
    });
  });

  // 照主題把提示文字換成「已複製」2 秒，滑鼠移開時由 common.js 收起
  const copyLink = document.getElementById('copy-link');
  copyLink?.addEventListener('click', () => {
    if (copyLink.hasAttribute('timeout')) return;
    navigator.clipboard.writeText(location.href).then(() => {
      const { tooltip } = copyLink.dataset;
      copyLink.dataset.tooltip = copyLink.dataset.titleSucceed;
      window.siteTooltip?.show(copyLink);
      flash(copyLink, () => {
        copyLink.dataset.tooltip = tooltip;
      });
    });
  });

  // 照主題的 img-loading.js
  document.querySelectorAll('img[data-lqip="true"]').forEach((img) => {
    img.addEventListener('load', () => img.parentElement.classList.remove('blur'), { once: true });
    img.src = encodeURI(img.dataset.src);
    img.removeAttribute('data-src');
  });
})();
