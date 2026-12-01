/* ===========================================================
   icons.js · 关系天气图标系统（12 枚）+ 情绪指示 + 封面插画位
   ---------------------------------------------------------------
   构造规则（这是一套可交付给工程的图标规范，不是临时占位）：
   · 栅格 24×24，可视区 inset 3（即 3-21），光学中心 (12,12)
   · 全部由圆、圆弧、直线构成，无自由曲线 → 可被精确复刻为 Flutter CustomPainter
   · 云体是唯一共享母形（WX_CLOUD），雨雪雷在同一云体下挂载降水元素，
     保证「阴 → 小雨 → 中雨 → 大雨 → 雷阵雨」是同一family的渐变而非 5 个孤立图形
   · 线宽 / 端点 / 填充由主题 token 驱动（--wx-sw / --wx-cap / --wx-join）
   =========================================================== */

/* 云母形：左 4.7 右 18.7 顶 8.4 底 17.6，视觉中心 x≈11.7 */
const WX_CLOUD = 'M5.8 17.6a4.6 4.6 0 0 1 1.2-7 6.6 6.6 0 0 1 10.6 1.1 4.2 4.2 0 0 1-.3 5.9z';

const n2 = (v) => Number(v).toFixed(2);
function polar(cx, cy, r, deg){ const a = deg * Math.PI / 180; return [cx + r * Math.cos(a), cy + r * Math.sin(a)]; }
function seg(x1, y1, x2, y2){ return `<line x1="${n2(x1)}" y1="${n2(y1)}" x2="${n2(x2)}" y2="${n2(y2)}"/>`; }
function ray(cx, cy, r1, r2, deg){
  const [x1, y1] = polar(cx, cy, r1, deg), [x2, y2] = polar(cx, cy, r2, deg);
  return seg(x1, y1, x2, y2);
}
/** 正多边形（雪花中心六边形） */
function poly(cx, cy, r, sides, rot = 0){
  return `<path d="${Array.from({ length: sides }, (_, i) => {
    const [x, y] = polar(cx, cy, r, rot + i * 360 / sides);
    return `${i ? 'L' : 'M'}${n2(x)} ${n2(y)}`;
  }).join('')}Z"/>`;
}
/** 半圆弧，左→右跨顶（彩虹色带） */
function arcTop(cx, cy, r){ return `<path d="M${n2(cx - r)} ${n2(cy)}A${r} ${r} 0 0 1 ${n2(cx + r)} ${n2(cy)}"/>`; }
/** 云体 + 位移缩放 */
function cloud(dx = 0, dy = 0, k = 1){
  return `<g transform="translate(${n2(dx)} ${n2(dy)})${k !== 1 ? ` scale(${k})` : ''}"><path d="${WX_CLOUD}"/></g>`;
}

/* ---------- 12 枚图标的几何定义 ---------- */
const WX_ART = {
  /* 彩虹：三道同心色带，靠不透明度分层而非三种色（保持单色系统一致） */
  RAINBOW: `<g class="wx-band">${arcTop(12, 19.4, 9.4)}${arcTop(12, 19.4, 6.9)}${arcTop(12, 19.4, 4.4)}</g>`,

  /* 晴：实心日轮 + 8 道等分光芒。外径 9.2 保证含线宽后仍在 3-21 安全区内 */
  SUNNY: `<circle class="wx-disc" cx="12" cy="12" r="4.3"/>` +
    Array.from({ length: 8 }, (_, i) => ray(12, 12, 6.7, 9.2, i * 45)).join(''),

  /* 多云：日轮偏左上露出 + 云体压在右下。光芒只留 3 道，避免与云体打架 */
  PARTLY_CLOUDY: `<circle class="wx-disc" cx="8.8" cy="8.8" r="3"/>` +
    [205, 250, 295].map(d => ray(8.8, 8.8, 4.6, 6.2, d)).join('') +
    cloud(2.6, 2.4, .84),

  /* 阴：双层云，后层只露顶弧 → 与「多云」区分靠层叠而非形状 */
  CLOUDY: `<path class="wx-back" d="M4.4 11.4a5.4 5.4 0 0 1 9.4-3"/>` + cloud(.4, 1.4, .96),

  /* 大风：三道气流，端头回卷成涡 */
  WINDY: `<path d="M3.4 9.6h8.8a2.5 2.5 0 1 0-2.5-2.5"/>` +
    `<path d="M3.4 14.1h10.4a2.7 2.7 0 1 1-2.7 2.7"/>` +
    seg(5.4, 18.6, 11.6, 18.6),

  /* 小雨：云抬高 2.6，两道短落点 */
  LIGHT_RAIN: cloud(0, -2.6) + seg(9.6, 17.4, 9.6, 20.2) + seg(14.4, 17.4, 14.4, 20.2),
  /* 中雨：三道等长 */
  RAIN: cloud(0, -2.6) + [8.4, 12, 15.6].map(x => seg(x, 17, x, 20.8)).join(''),
  /* 大雨：四道斜向、更长 → 密度即雨量 */
  HEAVY_RAIN: cloud(0, -3) + [7.6, 10.5, 13.4, 16.3].map(x => seg(x + 1.1, 16.6, x - .5, 21.2)).join(''),
  /* 雷阵雨：云体 + 折线闪电（三折，保持硬边几何） */
  THUNDERSTORM: cloud(0, -3) + `<path class="wx-bolt" d="M13.2 15.8 9.9 19.9h2.4L10.6 23"/>`,

  /* 雪：六臂 + 中心六边形。消息稀少但情绪尚好 → 安静而有结构 */
  SNOW: [0, 60, 120].map(d => seg(...polar(12, 12, 7.4, d), ...polar(12, 12, 7.4, d + 180))).join('') +
    poly(12, 12, 2.3, 6, 30),

  /* 雾：四道平行横线，自上而下递减不透明度 */
  FOG: [[4.2, 14.6, 9], [7.6, 20.2, 12.4], [4.2, 15.4, 15.8], [8.4, 17.6, 19.2]]
    .map(([x1, x2, y], i) => `<g opacity="${[1, .74, .55, .38][i]}">${seg(x1, y, x2, y)}</g>`).join(''),

  /* 待评估：虚线环 + 中心点（与已评估的实心图形形成「未完成」的语义对比） */
  PENDING: `<circle class="wx-dash" cx="12" cy="12" r="7.4"/><circle class="wx-disc" cx="12" cy="12" r="1.5"/>`
};

/* ===========================================================
   界面图标集 · 与天气图标同一套栅格规则
   ---------------------------------------------------------------
   线框图里的 ⚙ ⋯ ✎ ★ 📝 🔍 ▦ ◠ ❖ ⏳ ⚠ ◀ ▶ › 都是示意用的
   现成字符与 emoji。它们字重不一、光学中心不一、跨端渲染不一致，
   直接上线会让界面显得是拼来的。这里按与天气图标相同的规则重绘：
   · 24×24 栅格，可视区 inset 4（即 4-20），光学中心 (12,12)
   · 只用直线、圆、圆弧 → 可 1:1 复刻为 Flutter CustomPainter
   · 线宽 / 端点由主题 token 驱动，色域方案自动切平端直角
   · 语义上应当是实体的（选中点、高光星、省略号）才给填充
   =========================================================== */
const ICON = {
  /* — 方向 — */
  chevR:'<path d="M10 6l6 6-6 6"/>',
  chevL:'<path d="M14 6l-6 6 6 6"/>',
  chevD:'<path d="M6 9.6l6 6 6-6"/>',
  back :'<path d="M10.6 5.2 3.8 12l6.8 6.8"/><path d="M3.8 12h16.4"/>',
  orderDown:'<path d="M12 4.5v15M6.5 14l5.5 5.5 5.5-5.5"/>',
  orderUp:'<path d="M12 19.5v-15M6.5 10l5.5-5.5 5.5 5.5"/>',

  /* — 操作 — */
  more :'<circle class="wx-disc" cx="5.6" cy="12" r="1.7"/><circle class="wx-disc" cx="12" cy="12" r="1.7"/><circle class="wx-disc" cx="18.4" cy="12" r="1.7"/>',
  search:'<circle cx="10.8" cy="10.8" r="5.8"/><path d="M15 15l5 5"/>',
  filter:'<path d="M3.8 7.2h16.4M6.8 12h10.4M10 16.8h4"/>',
  edit :'<path d="M4.6 19.4l.8-3.6L15.8 5.4a1.9 1.9 0 0 1 2.8 2.8L8.2 18.6z"/><path d="M14.4 6.8l2.8 2.8"/>',
  check:'<path d="M4.8 12.6l4.6 4.6L19.2 7.4"/>',
  close:'<path d="M6.2 6.2l11.6 11.6M17.8 6.2L6.2 17.8"/>',
  plus :'<path d="M12 4.6v14.8M4.6 12h14.8"/>',
  trash:'<path d="M4.8 7.4h14.4"/><path d="M9.4 7.4V5h5.2v2.4"/><path d="M6.6 7.4l.9 12h9l.9-12"/>',

  /* — 状态 — */
  warn :'<path d="M12 4.2 21 19.6H3z"/><path d="M12 9.6v4.4"/><circle class="wx-disc" cx="12" cy="17" r="1.1"/>',
  info :'<circle cx="12" cy="12" r="8.2"/><path d="M12 11.2v5.6"/><circle class="wx-disc" cx="12" cy="7.8" r="1.1"/>',
  clock:'<circle cx="12" cy="12" r="8.2"/><path d="M12 7.2V12l3.6 2.4"/>',
  hour :'<path d="M7.4 4.4h9.2v2.8L12 12l4.6 4.8v2.8H7.4v-2.8L12 12 7.4 7.2z"/>',
  refresh:'<path d="M19.6 12a7.6 7.6 0 1 1-2.3-5.4"/><path d="M17.5 3.2v3.8h-3.8"/>',
  sync :'<path d="M4.6 10.6A7.6 7.6 0 0 1 17.6 7"/><path d="M17.8 3.4V7h-3.6"/><path d="M19.4 13.4A7.6 7.6 0 0 1 6.4 17"/><path d="M6.2 20.6V17h3.6"/>',
  cancel:'<circle cx="12" cy="12" r="8.2"/><path d="M8.6 8.6l6.8 6.8"/>',

  /* — 对象 — */
  star4:'<path class="wx-disc" d="M12 3.2l2.4 6.4 6.4 2.4-6.4 2.4L12 20.8l-2.4-6.4L3.2 12l6.4-2.4z"/>',
  mark :'<path d="M7 4.6h10v14.8L12 15.8 7 19.4z"/>',
  note :'<path d="M6.2 4.6h8.2L18 8.2v11.2H6.2z"/><path d="M8.8 11.4h6.4M8.8 14.6h4.2"/>',
  image:'<rect x="4.2" y="5.6" width="15.6" height="12.8" rx="1.6"/><circle cx="9" cy="10" r="1.6"/><path d="M4.8 17.4l4.8-4.8 3 3 2.6-2.4 3.6 3.8"/>',
  cal  :'<rect x="4.2" y="5.8" width="15.6" height="13.6" rx="1.8"/><path d="M4.2 10.2h15.6"/><path d="M8.6 3.6v3.4M15.4 3.6v3.4"/>',
  doc  :'<path d="M6.4 4.4h7.2l4 4v11.2H6.4z"/><path d="M13.6 4.4v4h4"/>',
  lock :'<rect x="5.4" y="10.8" width="13.2" height="8.8" rx="2"/><path d="M8.4 10.8V8.6a3.6 3.6 0 0 1 7.2 0v2.2"/>',
  link :'<path d="M9.6 14.4l4.8-4.8"/><path d="M12.8 6.8l1.6-1.6a3.5 3.5 0 0 1 4.9 4.9l-1.6 1.6"/><path d="M11.2 17.2l-1.6 1.6a3.5 3.5 0 0 1-4.9-4.9l1.6-1.6"/>',
  archive:'<rect x="4.2" y="5" width="15.6" height="3.8" rx="1.2"/><path d="M5.8 8.8h12.4v10.4H5.8z"/><path d="M10 12.8h4"/>',
  tag  :'<path d="M12.6 4.4H19.4v6.8l-8.4 8.4-6.8-6.8z"/><circle class="wx-disc" cx="15.6" cy="8.2" r="1.3"/>',
  gift :'<rect x="4.4" y="9" width="15.2" height="3.4" rx="1"/><path d="M5.9 12.4h12.2v7.2H5.9z"/><path d="M12 9v10.6"/><path d="M12 9C12 6.6 10.6 5 9 5a2 2 0 0 0 0 4z"/><path d="M12 9c0-2.4 1.4-4 3-4a2 2 0 0 1 0 4z"/>',
  theme:'<circle cx="12" cy="12" r="8.2"/><path d="M12 3.8v16.4"/><path d="M3.8 12h16.4"/>',
  slider:'<path d="M3.8 8.2h9M17.2 8.2h3M3.8 15.8h3.6M12.2 15.8h8"/><circle cx="14.6" cy="8.2" r="2.4"/><circle cx="9.4" cy="15.8" r="2.4"/>',
  eye  :'<path d="M3 12s3.6-5.8 9-5.8S21 12 21 12s-3.6 5.8-9 5.8S3 12 3 12z"/><circle cx="12" cy="12" r="2.8"/>',
  unsync:'<path d="M6.6 16.4a4.4 4.4 0 0 1 .8-6.8 6.2 6.2 0 0 1 9.4.6"/><path d="M4.4 4.4l15.2 15.2"/>',
  /* 对话流的消息形态（4.10）。与界面图标同一套 24 栅格、同一组 token：
     消息类型图标和界面图标会出现在同一屏里，笔画口径不一致会一眼看出来。 */
  play   :'<path d="M8.2 5.6v12.8l10.2-6.4z"/>',
  voice  :'<path d="M4.6 10.2v3.6M8.2 7.6v8.8M11.8 5.2v13.6M15.4 8.4v7.2M19 10.8v2.4"/>',
  sticker:'<circle cx="12" cy="12" r="8"/><path d="M8.6 10.2v.6M15.4 10.2v.6"/><path d="M8.8 14.6c.9 1.2 2 1.8 3.2 1.8s2.3-.6 3.2-1.8"/>',
  file   :'<path d="M6.6 4.4h6.6l4.2 4.2v11H6.6z"/><path d="M13.2 4.4v4.2h4.2"/>',
  pin    :'<path d="M12 21.2v-6.4"/><path d="M8.2 14.8h7.6l-1.2-2.2.6-5.2h1.4V5.2H7.4v2.2h1.4l.6 5.2z"/>',
  pay    :'<rect x="3.6" y="6.4" width="16.8" height="11.2" rx="2"/><path d="M3.6 10.4h16.8"/><path d="M7 14.4h3.2"/>',
  packet :'<path d="M5.4 6.6h13.2v12.2H5.4z"/><path d="M5.4 6.6c2.2 2.4 4.4 3.6 6.6 3.6s4.4-1.2 6.6-3.6"/><circle cx="12" cy="12.6" r="1.7"/>',
  phone  :'<path d="M7.2 4.6h2.6l1.4 3.2-1.8 1.2a9.6 9.6 0 0 0 4.6 4.6l1.2-1.8 3.2 1.4v2.6c0 .8-.6 1.6-1.4 1.6C9.8 17.4 6.6 14.2 6.6 6c0-.8.8-1.4 1.6-1.4z"/>',
  cam    :'<rect x="3.4" y="7" width="12.4" height="10" rx="2"/><path d="M15.8 10.6l4.8-2.6v8l-4.8-2.6z"/>',

  /* — 底部导航 5 项 — */
  nWall :'<rect x="4.4" y="4.4" width="6.2" height="6.2" rx="1.4"/><rect x="13.4" y="4.4" width="6.2" height="6.2" rx="1.4"/><rect x="4.4" y="13.4" width="6.2" height="6.2" rx="1.4"/><rect x="13.4" y="13.4" width="6.2" height="6.2" rx="1.4"/>',
  nTrend:'<path d="M3.8 17.4l4.6-5.8 3.6 2.8 8.2-7.8"/><circle class="wx-disc" cx="8.4" cy="11.6" r="1.4"/><circle class="wx-disc" cx="12" cy="14.4" r="1.4"/>',
  nPref :'<path d="M12 19.8S4.2 14.9 4.2 9.8a4.1 4.1 0 0 1 7.8-1.7 4.1 4.1 0 0 1 7.8 1.7c0 5.1-7.8 10-7.8 10z"/>',
  nMem  :'<path d="M12 3.4l2.4 6.2 6.2 2.4-6.2 2.4L12 20.6l-2.4-6.2L3.4 12l6.2-2.4z"/>',
  nSet  :'<circle cx="12" cy="12" r="3.3"/>' +
    Array.from({ length: 8 }, (_, i) => ray(12, 12, 5.6, 8.4, i * 45)).join('')
};

/** 渲染一枚界面图标。size 只影响盒子；线宽、端点随主题 token 变化 */
function ic(name, opts = {}){
  const k = ICON[name] ? name : 'info';
  const sz = opts.size || 18;
  return `<span class="uii${opts.cls ? ' ' + opts.cls : ''}" style="--ui-size:${sz}px"${opts.label ? ` role="img" aria-label="${opts.label}"` : ' aria-hidden="true"'}
    ><svg viewBox="0 0 24 24" data-ic="${k}">${ICON[k]}</svg></span>`;
}

/** 渲染一枚天气图标。size 只影响盒子，笔画粗细由主题 token 控制 */
function wxIcon(type, opts = {}){
  const k = WX_ART[type] ? type : 'PENDING';
  const meta = WX[k] || WX.PENDING;
  const cls = ['wxi', opts.cls || ''].filter(Boolean).join(' ');
  return `<span class="${cls}" style="${opts.size ? `--wx-size:${opts.size}px` : ''}" title="${meta.name}" aria-label="关系天气 ${meta.name}" role="img"
    ><svg viewBox="0 0 24 24" data-wx="${k}">${WX_ART[k]}</svg></span>`;
}

/* ---------- 情绪指示 ----------
   线框图用 emoji（😊😌）表达情绪。emoji 在 Flutter 跨端渲染不一致、
   且 30 种情绪无法一一对应，故改为「色系圆点 + 名称」：
   颜色来自需求 9.4 的 6 色系，明度来自情绪分 4 档，与情绪日历同一套编码。 */
function emoDot(d, opts = {}){
  const fam = EMO_FAMILY[emoFamilyOf(d.emotionType)];
  const c = emoColor(d.emotionType, d.emotionScore);
  const label = `${d.emotionType} ${d.emotionScore} · ${fam.name}`;
  return `<span class="emod${opts.lg ? ' lg' : ''}" style="--emo:${c}" title="${label}" aria-label="情绪 ${label}" role="img"></span>`;
}

/* ---------- 封面插画位 ----------
   最终形态是接入原创插画资源池。文档 V1.1 把寻址改成两级（5.2）：
     等级 L1-L5 定主池 → 池内变体 V1-V4 定子池 → 日期哈希在子池内轮换
   所以插画位编号必须是三段 L?-V?-NN，不能只写 L?-NN ——
   编号就是美术的排产清单，少一段等于把 90 张的需求说成 60 张。

   这里给三种可切换的呈现，便于评估「有插画 / 无插画」两种现实：
   · slot 插画位（默认）：标出资源编号、裁切安全区，底色是插画未就绪时的情绪占位色
   · auto 程序化降级：用情绪色系与等级参数生成几何封面，资源缺失时可直接上线
   · flat 纯色块：只保留情绪色，用于检验信息层级在最弱视觉下是否仍成立 */
function coverAssetId(d){
  const v = coverVariant(d.intimacyScore, d.emotionScore);
  /* 子池编 5 张（文档 5.2），所以哈希要 %5，不是 %12。
     日期哈希只要稳定就行，真机按日期字符串哈希。 */
  const n = (d.day * 7 + d.level * 13 + v * 29) % 5 + 1;
  return `L${d.level}-V${v}-${String(n).padStart(2, '0')}`;
}

function coverArt(d, mode){
  const vars = coverVars(d);
  if (mode === 'flat') return `<div class="dc-art flat" style="${vars}"></div>`;
  if (mode === 'auto'){
    return `<div class="dc-art auto" style="${vars}"><i class="l1"></i><i class="l2"></i><i class="l3"></i></div>`;
  }
  return `<div class="dc-art slot" style="${vars}">
    <span class="cv-tick tl"></span><span class="cv-tick tr"></span>
    <span class="cv-tick bl"></span><span class="cv-tick br"></span>
    <span class="cv-id">${coverAssetId(d)}</span>
  </div>`;
}
