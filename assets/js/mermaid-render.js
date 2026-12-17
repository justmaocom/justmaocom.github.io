/**
 * 把文章裡的 mermaid 程式碼區塊畫成本站配色的圖，切換深淺色時重畫，取代 Chirpy 7.6.0 post.min.js 的 Mermaid 載入。
 * 結構照主題：原始碼留在藏起來的 <pre>，後面接 <pre class="mermaid"> 給 Mermaid 畫。
 * assets/js/mermaid-zoom.js 與重畫都靠這個結構。
 */
(() => {
  'use strict';

  if (typeof mermaid === 'undefined') return;

  const PALETTE = {
    default: {
      bg: '#ffffff', text: '#24313B', node: '#ffffff', border: '#9C9483', line: '#5E6971',
      group: '#F5F2EA', groupBorder: '#D8D1C2', note: '#F5F2EA',
      decision: ['#F6EEDB', '#876830'], pass: ['#E3EEE8', '#3A7569'], fail: ['#F6E5E0', '#A0574F'],
      git: ['#3A7569', '#876830', '#A0574F', '#655D8E', '#456C8C'], gitLabel: '#ffffff'
    },
    dark: {
      bg: '#1b1b1e', text: '#D8DCDF', node: '#25292D', border: '#6A747B', line: '#9AA3AA',
      group: '#202326', groupBorder: '#3A4147', note: '#2B2E31',
      decision: ['#332D22', '#B08E52'], pass: ['#1F302B', '#5E9E90'], fail: ['#3A2523', '#C27A70'],
      git: ['#5E9E90', '#B08E52', '#C27A70', '#8A82B5', '#6F95B5'], gitLabel: '#1b1b1e'
    }
  };

  const config = (c, dark) => ({
    theme: 'base',
    themeVariables: {
      darkMode: dark,
      fontFamily: "'Source Sans Pro', 'Microsoft Yahei', sans-serif",
      background: c.bg,
      primaryColor: c.node, primaryTextColor: c.text, primaryBorderColor: c.border,
      lineColor: c.line, textColor: c.text,
      clusterBkg: c.group, clusterBorder: c.groupBorder,
      edgeLabelBackground: c.bg,
      noteBkgColor: c.note, noteBorderColor: c.border, noteTextColor: c.text,
      actorBkg: c.node, actorBorder: c.border, actorTextColor: c.text, actorLineColor: c.border,
      signalColor: c.line, signalTextColor: c.text,
      ...Object.fromEntries(c.git.flatMap((color, i) => [[`git${i}`, color], [`gitBranchLabel${i}`, c.gitLabel]])),
      commitLabelColor: c.text, commitLabelBackground: c.note
    },
    themeCSS: `
      .node rect { rx: 6px; ry: 6px; stroke-width: 1.5px; }
      .node polygon { fill: ${c.decision[0]} !important; stroke: ${c.decision[1]} !important; stroke-width: 1.5px; }
      .node.pass rect, .node.pass polygon { fill: ${c.pass[0]} !important; stroke: ${c.pass[1]} !important; }
      .node.fail rect, .node.fail polygon { fill: ${c.fail[0]} !important; stroke: ${c.fail[1]} !important; }
      .cluster rect { rx: 8px; ry: 8px; }
      .flowchart-link { stroke-width: 1.5px; }
    `
  });

  const THEMES = {
    default: config(PALETTE.default, false),
    dark: config(PALETTE.dark, true)
  };

  const root = document.documentElement;
  const mode = () => (root.dataset.bsTheme === 'dark' ? 'dark' : 'default');

  document.querySelectorAll('code.language-mermaid').forEach((code) => {
    const source = code.parentElement;
    source.classList.add('d-none');
    const diagram = document.createElement('pre');
    diagram.className = 'mermaid';
    diagram.textContent = code.textContent;
    source.after(diagram);
  });

  // startOnLoad 預設開啟，Mermaid 在 window load 時畫 .mermaid。每次 initialize 都會把沒給的設定重設成預設值
  let current = mode();
  mermaid.initialize(THEMES[current]);

  new MutationObserver(() => {
    if (mode() === current) return;
    current = mode();
    const diagrams = document.querySelectorAll('pre.mermaid');
    diagrams.forEach((diagram) => {
      diagram.textContent = diagram.previousElementSibling.textContent;
      diagram.removeAttribute('data-processed');
    });
    mermaid.initialize(THEMES[current]);
    mermaid.run({ nodes: diagrams });
  }).observe(root, { attributes: true, attributeFilter: ['data-bs-theme'] });
})();
