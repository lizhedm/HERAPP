/* ===========================================================
   engine.js · 渲染原语：日卡片、导航、AppBar、SVG 曲线、热力图
   =========================================================== */

const h = (html) => html;
const esc = (s) => String(s).replace(/[&<>"]/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));

/* ---------- 封面 CSS 变量：把规则映射成几何参数 ---------- */
function coverVars(d){
  const base = emoColor(d.emotionType, d.emotionScore, -1);
  const hi   = emoColor(d.emotionType, d.emotionScore, 0);
  // L 等级驱动几何：等级越高 → 色带越高、星轨越大、斜线越密
  const band  = 16 + d.level * 7;          // %
  const orb   = 7 + d.level * 3.2;         // %
  const gap   = 11 - d.level * 1.4;        // px
  const strip = .18 + d.level * .12;
  const ang   = 30 + (d.day * 17) % 70;    // 按日期哈希轮换，模拟资源池选图
  return `--c-base:${base};--c-hi:${hi};--c-band:${band}%;--c-orb:${orb}%;--c-gap:${gap}px;--c-stripe:${strip};--c-ang:${ang}deg`;
}

/* ---------- 日卡片 ----------
   按线框图 V1.1 的 B3 / C1-C4 分区：
     封面态 左下信息条（日期 + 天气图标 + 天气分数，压在半透明暗衬上）
     右上 标记角标（高光 / 收藏 / 备注）· 右下 独立箭头按钮
   V1.1 把三态收成<b>两态</b>（封面 ⇄ 一句话总结），并把日期从左上角标
   挪进左下那条信息条。这两件事是连着的：日期数字态被取消后，
   日期在卡片上只剩信息条这一个落点，信息条的可读性因此成了硬要求。
   两态只改「主体区」，角标与信息条位置不变 —— 切态时不跳动。
   手势分工：轻点主体切两态，长按出面板，点右下箭头进详情。 */
/* 按张独立的切换结果。V1.1 规定「点击一张卡片只改变这张卡片的状态，
   同屏可同时存在封面态与总结态」，所以切换结果不能存在一个全局
   S.cardState 上 —— 那样点一张会翻一整面墙，正好是文档禁止的行为。
   这里按 day 号记住被用户翻过的那几张，没翻过的跟随传入的默认态。
   只在当前月视图生命周期内有效，切屏即清（对应文档「离开后回到
   设置页的默认态」）。 */
const CARD_FLIP = new Map();

/* ---------- 纪念日标签（B5 / C10 / G6 共用） ----------
   一个标签就是一粒彩色胶囊，颜色由纪念日在 ANNIVERSARIES 里的 color 下标
   决定 —— 同一纪念日在所有屏颜色一致，不同纪念日不同色。
   卡片上最多 3 个，超出折叠成「+N」：卡片只有 173pt 宽，
   超过 3 个标签会换行把信息条挤走，折叠是版式硬约束不是提示。 */
function annvTagHTML(name){
  const c = annvColorOf(annvByName(name));
  /* 玻璃底 + 前置色点：底色与文字沿用封面角标同一套 --art-chip / --art-ink
     （深封面深片白字、浅封面浅片深字），纪念日的「颜色」只由这粒小圆点承载。
     名称单独包一层 span，窄卡上让文字先省略、色点与 +N 不被挤掉。 */
  return `<span class="annv-tag" style="--av:${c.dot}"><i class="annv-dot"></i><span class="annv-nm">${esc(name)}</span></span>`;
}
function annvStrip(names, opts = {}){
  if (!names || !names.length) return '';
  const max = opts.max || 3;
  const shown = names.slice(0, max);
  const extra = names.length - shown.length;
  const more = extra > 0 ? `<span class="annv-tag more">+${extra}</span>` : '';
  return `<div class="dc-annv">${shown.map(annvTagHTML).join('')}${more}</div>`;
}

function dayCard(d, state, opts = {}){
  const cover = opts.cover || 'slot';
  /* base = 这张卡「没被用户翻过时」该是什么态。它不等于 S.cardState：
     C1/C2 用 mix 指定了个别卡片的初始态，B3 的墙也有自己的默认。
     把 base 原样写进 data-base，点击回调才能判断「翻回默认了没有」——
     拿全局默认去比会在 mix 过的那几张上判断错，用户第一次点
     C1 的第 3 张反而不会有任何反应。 */
  const base = state;
  /* opts.static：这张卡是「版式示意」而不是墙上的一天。
     C7 用同一个 DAY_SEL 并排画三张来对比两态 + 无消息态，
     三张共用一个 day 号 —— 不排除的话翻任意一张会把三张一起翻，
     那屏要对比的恰好是「同时看到不同态」，功能就被自己的交互毁掉了。 */
  if (!opts.static && CARD_FLIP.has(d.day)) state = CARD_FLIP.get(d.day);

  /* C4 未同步：置灰占位，两态不适用，箭头降级。
     纪念日标签照常展示 —— 标签是日历属性，与该日是否同步、有无消息无关
     （B5 明确：当天卡、无消息日、未同步日上均可展示）。 */
  if (d.unsync){
    const annv = annvStrip(opts.annv);
    return h(`<div class="daycard is-unsync${annv ? ' has-annv' : ''}" data-day="${d.day}" title="${d.date} · 未同步">
      <div class="dc-body"><span class="dc-big num">${d.day}</span><span class="dc-flag">未同步</span></div>
      ${annv}${cardGo(d, true)}
    </div>`);
  }

  /* C8 当日无消息（V1.1 新增）：已同步但日文件为空。
     与上面的未同步<b>刻意长得不一样</b>：未同步要显示「未同步」占位并提供
     同步入口，无消息日一个占位字都不给 —— 文档把两者列为两种独立呈现，
     合成一种画法就等于把这条规则抹掉了。
     弱化的做法是整卡降透明 + 去掉投影，而不是把日期也调淡到看不见：
     这屏的目的是让注意力落到有消息的卡片上，不是让这一天消失 ——
     用户还要能数出「这个月有几天没聊」。
     写入总结或备注后弱化解除（.on），恢复全不透明并显示标记。 */
  if (d.noMsg){
    const woke = !!(d.note || d.summary);
    const annv = annvStrip(opts.annv);
    return h(`<div class="daycard is-nomsg${woke ? ' on' : ''}${annv ? ' has-annv' : ''}" data-day="${d.day}"
      title="${d.date} · ${woke ? '无消息 · 已写入内容' : '已同步 · 当日无消息'}">
      <div class="dc-body"><span class="dc-big num">${d.day}</span></div>
      ${woke && d.note ? `<div class="dc-marks"><span class="mk note" title="有备注">${ic('note', { size:11 })}</span></div>` : ''}
      ${annv}${cardGo(d)}
      <span class="wspec abs">${woke ? 'Opacity 1' : 'Opacity .4'}</span>
    </div>`);
  }

  const fallback = !d.eval;                       // C3 评估缺失降级
  /* 封面角标的墨色 / 贴片色提到卡片根节点上挂，而不是只挂在顶行 .dc-head ——
     底部纪念日标签要用同一套 --art-chip / --art-ink 才像同一材质。
     总结态无封面，留空，回落到 CSS 里的 surface/on-surface 兜底值。 */
  const inkV = (!fallback && state !== 'SUMMARY') ? artVars(d.emotionScore) : '';
  const wxType = fallback ? 'PENDING' : d.weather;
  const marks = [];
  /* 线框图用 ★ ● 📝 示意三种标记。换成同源图标，并保证三者可一眼区分：
     高光=实心四角星（唯一填充的），收藏=书签轮廓，备注=纸页。
     形状不同 + 填充不同，不靠颜色区分 —— 色盲用户也能分辨。 */
  if (d.highlight) marks.push(`<span class="mk hl" title="高光回忆 · ${d.hlType}">${ic('star4', { size:11 })}</span>`);
  if (d.favorite)  marks.push(`<span class="mk fav" title="已收藏">${ic('mark', { size:11 })}</span>`);
  if (d.note)      marks.push(`<span class="mk note" title="有备注">${ic('note', { size:11 })}</span>`);
  const markZone = marks.length ? `<div class="dc-marks">${marks.join('')}</div>` : '';

  /* 右上：天气 + 情绪。情绪未评估时不显示情绪点 */
  const wxZone = `<div class="dc-wx">${wxIcon(wxType)}${fallback ? '' : emoDot(d)}</div>`;

  let cls = `daycard st-${state}`, body = '';

  /* 只有两个分支：V1.1 取消了居中大日期的「日期数字态」。
     这里刻意不保留 state === 'DATE' 的兜底 —— 留着它等于留下一条
     文档里已经不存在的呈现，哪天有人传错参数会静默画出废弃版式。
     传入未知 state 会落到 COVER，这是文档里的默认态，兜法正确。 */
  if (state === 'SUMMARY'){
    /* C2：总结占主体，顶行日期 + 天气 + 情绪，右上角来源标识。
       d.hidden 是 12.4 的隐藏态：聊天记录设为不可见后，总结本身就是
       聊天内容的概括，不能继续显示。来源标识一并去掉——「已编辑」
       三个字本身不泄露内容，但贴在一句「内容已隐藏」旁边会暗示
       这天有一份被改过的总结，等于泄露了「有内容」这件事。 */
    const hidden = !!d.hidden;
    const src = (fallback || hidden) ? '' : `<span class="dc-src${d.srcEdited ? ' ed' : ''}">${d.srcEdited ? '已编辑' : 'AI'}</span>`;
    const txt = hidden ? '内容已隐藏' : (fallback ? emptySummary(d) : esc(d.summary));
    body = `<div class="dc-head"><span class="dc-date num">${d.day}</span>
        ${wxIcon(wxType, { size: 14 })}${fallback ? '' : emoDot(d)}${src}</div>
      <div class="dc-body"><p class="dc-sum${(fallback || hidden) ? ' dim' : ''}">${txt}</p></div>`;
  } else {
    /* C1：封面铺满，角标浮在上面 */
    cls += fallback ? '' : ' has-art';
    /* 角标的墨色跟着蒙层后的封面明度翻转（见 data.js 的 emoInk）。
       原先无条件白字 + 阴影，在浅色封面上实测只有 1.9 —— 阴影救不了对比度。
       inkV 已在上面算好并挂到卡片根节点，顶行与底部标签一起继承。 */
    body = `${fallback ? `<div class="dc-art ph"><span>默认占位封面</span></div>` : coverArt(d, cover)}
      <div class="dc-veil"></div>
      <div class="dc-head on-art"><span class="dc-date num">${d.day}</span>${wxZone}</div>
      ${fallback ? `<div class="dc-body end"><span class="dc-flag">${emptyHint(d)}</span></div>` : ''}`;
  }

  /* 纪念日标签：封面态与总结态都展示（B5）。绝对定位在卡片底部，
     避开左下的标记区与右下的箭头 —— 两态位置不变，切态时不跳动。 */
  const annv = annvStrip(opts.annv);
  return h(`<div class="${cls}${opts.sel ? ' sel' : ''}${opts.wk ? ' wk' : ''}${opts.wk === false && opts.dimOut ? ' wk-out' : ''}${annv ? ' has-annv' : ''}" style="${inkV}" data-lv="${d.level}" data-day="${d.day}" data-base="${base}"${fallback ? ' data-fallback="1"' : ''}
    title="${d.date}${fallback ? ' · ' + emptyHint(d) : ` · ${WX[d.weather].name} · 总分 ${d.overallScore} · L${d.level}`}">
    ${body}${markZone}${annv}${cardGo(d, fallback)}
    <span class="wspec abs">InkWell</span>
  </div>`);
}

/* ---------- C10 当天卡片 ----------
   今天这张卡与普通日卡片长得刻意不同：
   · 不展示封面、天气、情绪、分数、总结 —— 今天还没结束，任何「一天」的结论都还立不住
   · 顶行日期 + 「今天」徽标，右上备注图标（有备注时）
   · 中间一句「今天正在进行中」占位
   · 命中纪念日则贴标签，操作只剩「收藏 / 备注」（其余在面板里置灰）
   边框加粗是唯一与普通卡的视觉区分信号 —— 不能再借分数或天气来区分，
   这两样恰好是今天卡不显示的东西。 */
function todayCard(d){
  return h(`<div class="daycard st-TODAY" data-day="${d.day}" title="${d.date} · 今天正在进行中">
    <div class="dc-body">
      <div class="dc-today-row">
        <span class="dc-today-date num">${d.dateLabel || d.day + '日'}<span class="dc-today-badge">今天</span></span>
        ${d.note ? `<span class="dc-note-ic">${ic('note', { size:12 })}</span>` : ''}
      </div>
      <p class="dc-ongoing">今天正在进行中</p>
    </div>
    ${annvStrip(d.annv)}
    ${cardGo(d)}
    <span class="wspec abs">InkWell · Today</span>
  </div>`);
}

/** 右下角「进入详情」· 唯一进入日详情的入口（线框图明确与卡片主体分开）
    线框图画的是方框里一个 › 。那是「位置示意」，不是设计：
    › 读作「列表下一项」，而这里的语义是「打开这一天」。
    改为「轴 + 箭头头」两段式，hover 时轴伸长、头前移，一次动作读作「进入」。
    两段分开成 path 是为了能分别做变换，Flutter 侧对应一个 CustomPainter 两段路径。 */
function cardGo(d, dim = false){
  return `<button class="dc-go${dim ? ' dim' : ''}" data-go="${d.day}"
    aria-label="${dim ? `${d.date} 暂不可进入` : `进入 ${d.date} 日详情`}"${dim ? ' aria-disabled="true"' : ''}>
    <svg viewBox="0 0 24 24"><path class="gx-s" d="M5.4 12h9.4"/><path class="gx-h" d="M12.4 7.6 16.8 12l-4.4 4.4"/></svg>
  </button>`;
}

/** C4/C5：总结为空时按三种情形给不同文案（线框图 V1.1 规则，均为浅灰） */
function emptySummary(d){
  if (d.unsync) return '这天还没有同步';
  if (d.status === 'FAILED') return '总结生成失败';
  return '今天还没有总结';
}
/** C4 卡片底部的操作提示，与上面文案成对出现 */
function emptyHint(d){
  if (d.unsync) return '待同步';
  return d.status === 'FAILED' ? '评估失败 · 可重试' : '评估进行中…';
}

/* ---------- 底部导航 / 侧边轨道 ---------- */
/* 线框图的 ▦ ◠ ❖ ✦ ⚙ 是「这里有个图标」的占位符。
   改成同源图标，并让形状本身携带语义：
   时间墙=四格（卡片墙）· 趋势=折线带点 · 喜好=心 · 回忆=星 · 设置=齿轮 */
const NAV = [
  { k:'wall',  ic:'nWall',  t:'时间墙' },
  { k:'trend', ic:'nTrend', t:'趋势' },
  { k:'pref',  ic:'nPref',  t:'喜好礼物' },
  { k:'mem',   ic:'nMem',   t:'回忆' },
  { k:'set',   ic:'nSet',   t:'设置' }
];
function navBar(active){
  return h(`<nav class="navbar">${NAV.map(n =>
    `<button class="${n.k === active ? 'on' : ''}" data-navk="${n.k}">
      <span class="nav-ic">${ic(n.ic, { size:21 })}</span><span>${n.t}</span></button>`
  ).join('')}</nav><div class="navbar-home"></div>`);
}
function navRail(active){
  return h(`<nav class="rail-nav"><div class="rail-brand">LL</div>${NAV.map(n =>
    `<button class="${n.k === active ? 'on' : ''}" data-navk="${n.k}">
      <span class="nav-ic">${ic(n.ic, { size:21 })}</span><span>${n.t}</span></button>`
  ).join('')}</nav>`);
}

/* ---------- 状态栏 ---------- */
function statusBar(device){
  if (device === 'desktop'){
    return h(`<div class="statusbar"><i class="win-dot"></i><i class="win-dot"></i><i class="win-dot"></i>
      <span class="win-title">回忆 · 2026 年 3 月</span></div>`);
  }
  return h(`<div class="statusbar"><span class="num">21:40</span>
    <span class="sb-r"><span>▲</span><span>◗</span><span class="sb-pill"></span></span></div>`);
}

/* ---------- AppBar ---------- */
/** actions / lead 传图标名（见 ICON），不再传字符 */
function appBar({ title, sub, lead, actions = [], large = false, xl = false }){
  const btn = (n, lb) => `<button class="iconbtn" aria-label="${lb || n}">${ic(n, { size:19 })}</button>`;
  const leadBtn = lead ? btn(lead, '返回') : '';
  const acts = actions.map(a => btn(a)).join('');
  if (large){
    return h(`<header class="appbar large"><div class="ab-row">${leadBtn}
      <h2 class="ab-ttl${xl ? ' xl' : ''}">${title}</h2>${acts}</div>
      ${sub ? `<p class="ab-sub">${sub}</p>` : ''}
      <span class="wspec abs">AppBar.large</span></header>`);
  }
  return h(`<header class="appbar">${leadBtn}<h2 class="ab-ttl">${title}</h2>${acts}
    <span class="wspec abs">AppBar</span></header>`);
}

/* ---------- SVG 折线图 ---------- */
function lineChart(series, opts = {}){
  const W = opts.w || 320, H = opts.h || 148, P = { t:8, r:8, b:18, l:22 };
  const iw = W - P.l - P.r, ih = H - P.t - P.b;
  const n = series[0].data.length;
  const x = i => P.l + (n === 1 ? iw / 2 : (i / (n - 1)) * iw);
  const y = v => P.t + ih - (v / 100) * ih;

  let g = '';
  [0, 25, 50, 75, 100].forEach(v => {
    g += `<line class="cl-grid" x1="${P.l}" y1="${y(v)}" x2="${W - P.r}" y2="${y(v)}"/>`;
    g += `<text class="cl-axis" x="${P.l - 5}" y="${y(v) + 3}" text-anchor="end">${v}</text>`;
  });
  (opts.labels || []).forEach((lb, i) => {
    if (lb) g += `<text class="cl-axis" x="${x(i)}" y="${H - 5}" text-anchor="middle">${lb}</text>`;
  });

  let paths = '', dots = '';
  series.forEach((s, si) => {
    // 缺评估 → 断开，不连线不补零（需求 9.2）
    let segs = [], cur = [];
    s.data.forEach((v, i) => {
      if (v === null){ if (cur.length) segs.push(cur); cur = []; }
      else cur.push([x(i), y(v), i, v]);
    });
    if (cur.length) segs.push(cur);
    segs.forEach(seg => {
      if (seg.length === 1){
        dots += `<circle class="cl-dot" cx="${seg[0][0]}" cy="${seg[0][1]}" r="2.6"/>`;
        return;
      }
      paths += `<path class="cl-line s${si + 1}" d="${seg.map((p, k) => `${k ? 'L' : 'M'}${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(' ')}"/>`;
      if (si === 0 && opts.area){
        paths += `<path class="cl-area" d="${seg.map((p, k) => `${k ? 'L' : 'M'}${p[0].toFixed(1)},${p[1].toFixed(1)}`).join(' ')} L${seg[seg.length-1][0].toFixed(1)},${y(0)} L${seg[0][0].toFixed(1)},${y(0)} Z"/>`;
      }
    });
    if (si === 0){
      s.data.forEach((v, i) => {
        if (v === null) return;
        const isHl = (opts.highlights || []).includes(i);
        dots += `<circle class="cl-dot${isHl ? ' hl' : ''}" data-day="${i + 1}" cx="${x(i)}" cy="${y(v)}" r="${isHl ? 4.2 : 2.6}"/>`;
      });
    }
  });
  return h(`<div class="chart"><svg viewBox="0 0 ${W} ${H}" role="img" aria-label="分数曲线">${g}${paths}${dots}</svg></div>`);
}

/* ---------- 情绪日历热力图 ---------- */
function heatCalendar(days, firstWeekday){
  const hd = ['一','二','三','四','五','六','日'].map(d => `<div class="hd">${d}</div>`).join('');
  let cells = '';
  for (let i = 0; i < firstWeekday; i++) cells += `<div class="cell void"></div>`;
  days.forEach(d => {
    if (d.record === false){
      cells += `<div class="cell empty" title="${d.date} · 无记录">${d.day}</div>`;
      return;
    }
    if (!d.eval){
      cells += `<div class="cell pend" data-day="${d.day}" title="${d.date} · 待评估"><span>${d.day}</span>${wxIcon(d.weather || 'PENDING', { size:12 })}</div>`;
      return;
    }
    const bg = emoColor(d.emotionType, d.emotionScore);
    const ink = emoInk(d.emotionScore);   // 墨色跟着档位翻转，不再写死阈值
    cells += `<div class="cell" data-day="${d.day}" style="background:${bg};color:${ink}" title="${d.date} · ${d.emotionType} ${d.emotionScore} · ${EMO_FAMILY[emoFamilyOf(d.emotionType)].name}"><span>${d.day}</span>${wxIcon(d.weather, { size:12 })}</div>`;
  });
  for (let i = (firstWeekday + days.length) % 7; i > 0 && i < 7; i++) cells += `<div class="cell void"></div>`;
  return h(`<div class="heat">${hd}${cells}</div>`);
}

/* ---------- 色系图例 ---------- */
function heatLegend(){
  return h(`<div class="heat-legend">${Object.entries(EMO_FAMILY).map(([k, v]) => {
    const g = FAMILY_HUE[k];
    const ramp = [0,1,2,3].map(t => `<i style="background:oklch(${(g.l[t]*100).toFixed(1)}% ${g.c[t]} ${g.h})"></i>`).join('');
    return `<span title="${v.list.join('、')}"><span class="ramp">${ramp}</span>${v.name}</span>`;
  }).join('')}<span><i style="background:var(--emo-none)"></i>待评估</span></div>`);
}
