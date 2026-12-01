/**
 * Chirpy 的 post.min.js 在載入時與每次切換淺／深色時，都以 { theme: 'default' | 'dark' }
 * 呼叫 mermaid.initialize，而且每次呼叫都會把設定重設成 Mermaid 的預設值。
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

  const initialize = mermaid.initialize;
  mermaid.initialize = (options = {}) => initialize.call(mermaid, { ...options, ...THEMES[options.theme] });

  // post.min.js 載入時那次呼叫早於上面的包裝；Mermaid 到 window load 才渲染，在這裡照目前的深淺色重設就趕得上
  mermaid.initialize({ theme: Theme.isDark ? 'dark' : 'default' });
})();
