/**
 * /categories/ 的子分類展開收合，取代 Chirpy 7.6.0 categories.min.js 的 Bootstrap Collapse。
 */
// 照 Bootstrap Collapse 的高度轉場，圖示照主題的 category-collapse.js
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
