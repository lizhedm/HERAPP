/* ===========================================================
   parts.js · 全部屏共用的构件
   ---------------------------------------------------------------
   原则：线框图里反复出现的东西只实现一次。
   同一个构件在 A10 与 H7、F5 与 F11、F7 与 F14 共用，
   保证「两处使用同一组件」这类文档约束在原型里也成立，而不是只写在注释里。
   =========================================================== */

/* ---------- 状态条 ----------
   A7-A10、D3-D6、D8 都要一条状态条。线框图用 ⏳ ⚠ ↻ ⓘ ⏱ 区分，
   这里统一成「图标 + 标题 + 说明 + 可选操作」的一个构件，
   语气分四档：info / run / warn / err，颜色只做强调，不单独承载语义。 */
function statusBar2({ tone = 'info', icon, title, desc, action, sub }){
  const icons = { info:'info', run:'hour', warn:'refresh', err:'warn' };
  return h(`<div class="stbar ${tone}">
    <span class="st-ic">${ic(icon || icons[tone], { size:17 })}</span>
    <div class="st-tx">
      <b>${title}</b>
      ${desc ? `<span>${desc}</span>` : ''}
      ${sub ? `<em class="num">${sub}</em>` : ''}
    </div>
    ${action ? `<button class="btn sm${action.fill ? ' fill' : ''}">${action.label}</button>` : ''}
    <span class="wspec abs">MaterialBanner</span>
  </div>`);
}

/* ---------- 空状态 ----------
   B0 / E4 / F7 / F14 / G4 / F13空 六处都要，文案各不相同（文档明确要求区分）。
   线框图里画的是一个写着「空」的方块。不画假插画，改成：
   情绪色系里取最中性的灰褐系做一个几何构图，
   形状由 kind 决定 —— 空列表是空网格，无匹配是筛过的网格，未同步是断开的线。 */
function emptyState({ kind = 'none', title, desc, actions = [] }){
  const art = {
    none:  `<i class="e1"></i><i class="e2"></i><i class="e3"></i><i class="e4"></i>`,
    filter:`<i class="e1"></i><i class="e2 off"></i><i class="e3"></i><i class="e4 off"></i>`,
    unsync:`<i class="eu"></i>`,
    done:  `<i class="ed"></i>`
  }[kind] || '';
  return h(`<div class="empty">
    <div class="em-art ${kind}">${art}</div>
    <h3>${title}</h3>
    ${desc ? `<p>${desc}</p>` : ''}
    ${actions.length ? `<div class="em-acts">${actions.map((a, i) =>
      `<button class="btn${i === 0 ? ' fill' : ''}">${a}</button>`).join('')}</div>` : ''}
    <span class="wspec">Center · EmptyState</span>
  </div>`);
}

/* ---------- 整页异常态（A4/A5/A6/A9） ----------
   四屏结构完全一致：图标 / 标题 / 正文 / 两个按钮 / 可选元信息。
   线框图用 ! ⚙ ✕ ⚠ 四个字符区分，这里用同一个构件 + 不同图标与语气。 */
function fullError({ icon, tone = 'err', title, body, meta = [], actions = [] }){
  return h(`<div class="fullerr">
    <div class="fe-ic ${tone}">${ic(icon, { size:30 })}</div>
    <h2>${title}</h2>
    <p>${body}</p>
    ${meta.length ? `<dl class="fe-meta">${meta.map(([k, v]) =>
      `<div><dt>${k}</dt><dd class="num">${v}</dd></div>`).join('')}</dl>` : ''}
    <div class="fe-acts">${actions.map((a, i) =>
      `<button class="btn wide${i === 0 ? ' fill' : ''}">${a}</button>`).join('')}</div>
    <span class="wspec">Scaffold · ErrorView</span>
  </div>`);
}

/* ---------- 失败日期列表（A10 与 H7 同一组件） ----------
   文档 3.x 明确「两处使用同一组件，保证重试粒度一致」。
   这里就只写一次，两屏都调它。 */
function failedList({ lastTry, showHead = true }){
  return h(`${showHead ? `<div class="sumrow">
      <div><i>成功</i><b class="num">27<em>天</em></b></div>
      <div><i>失败</i><b class="num bad">${FAILED_DATES.length}<em>天</em></b></div>
      ${lastTry ? `<div><i>上次尝试</i><b class="num sm">${lastTry}</b></div>` : ''}
    </div>` : ''}
    <div class="list">${FAILED_DATES.map(f => `<div class="item">
      <div class="it-main">
        <div class="it-ttl"><h4 class="num">${f.date}</h4></div>
        <div class="it-sub"><span>${f.reason}</span></div>
      </div>
      <button class="btn sm">重试</button>
    </div>`).join('')}</div>
    <button class="btn wide fill">重试全部失败项（${FAILED_DATES.length}）</button>
    <p class="hint">重试粒度同时支持单日与批量。本列表与设置页「失败日期」为同一组件，两处行为一致。</p>`);
}

/* ---------- 表单字段 ----------
   F2 / F6 / F9 / C7 / C8 的表单。线框图用「　」示意输入框、「▾」示意下拉。
   统一成一组构件，并把 M3 的三种输入形态做出来：
   filled 输入框 / 下拉 / 分段单选 / 星级 / 开关。 */
function field({ label, req, children, err, counter, hint }){
  return h(`<div class="field${err ? ' has-err' : ''}">
    ${label ? `<label>${label}${req ? '<b class="req">必填</b>' : ''}</label>` : ''}
    ${children}
    ${err ? `<p class="err-tx">${ic('warn', { size:13 })}${err}</p>` : ''}
    ${counter ? `<div class="counter num">${counter}</div>` : ''}
    ${hint ? `<p class="hint">${hint}</p>` : ''}
  </div>`);
}
function textIn(val, ph, opts = {}){
  return `<div class="input${val ? '' : ' ph'}${opts.area ? ' area' : ''}${opts.err ? ' err' : ''}">${val || ph}${opts.caret ? '<span class="caret"></span>' : ''}</div>`;
}
function selectIn(val, opts = {}){
  return `<button class="input sel${opts.dim ? ' dim' : ''}"><span>${val}</span>${ic('chevD', { size:15 })}</button>`;
}
/** 分段单选（M3 SegmentedButton）。线框图的「喜欢 / 不喜欢」「周 / 月 / 年」都是这个 */
function segIn(items, curIdx, opts = {}){
  /* 类名是 segd 不是 seg：工作台顶栏的切换器已经占用了 .seg，
     同名会让 app.css 的外壳样式串进设备内部（见 parts.css 的注释）。 */
  return `<div class="segd${opts.wide ? ' wide' : ''}">${items.map((t, i) =>
    `<button class="${i === curIdx ? 'on' : ''}">${t}</button>`).join('')}</div>`;
}
/** 单选行（H3 的默认卡片状态用的是竖排单选，不是分段） */
function radioRows(items, curIdx){
  return `<div class="radios">${items.map(([t, sub], i) => `<label class="radio${i === curIdx ? ' on' : ''}">
    <span class="rd"></span>
    <span class="rd-tx"><b>${t}</b>${sub ? `<em>${sub}</em>` : ''}</span>
  </label>`).join('')}</div>`;
}
function switchRow(label, on, sub){
  return `<div class="swrow">
    <div class="sw-tx"><b>${label}</b>${sub ? `<em>${sub}</em>` : ''}</div>
    <span class="sw${on ? ' on' : ''}"><i></i></span>
  </div>`;
}
/** 星级：1-5，默认 3。实心与空心形状相同只差填充，不靠颜色区分 */
function starsIn(n, opts = {}){
  return `<div class="starsin${opts.sm ? ' sm' : ''}" role="img" aria-label="星级 ${n} / 5">${
    [1,2,3,4,5].map(i => `<span class="sr${i <= n ? ' on' : ''}">${ic('star4', { size: opts.sm ? 12 : 19 })}</span>`).join('')
  }${opts.sm ? '' : `<em class="num">${n}</em>`}</div>`;
}
/** 表单底部的取消 / 保存。saveOff = 必填未填时的禁用态 */
function formFoot(saveOff, labels = ['取消','保存']){
  return `<div class="formfoot">
    <button class="btn">${labels[0]}</button>
    <button class="btn fill"${saveOff ? ' disabled' : ''}>${labels[1]}</button>
    <span class="wspec abs">BottomAppBar</span>
  </div>`;
}

/* ===========================================================
   浮层：按断点分流，而不是一套样式缩放
   -----------------------------------------------------------
   手机用底部面板不是因为好看，是因为屏幕只有 390×844、拇指落在下缘。
   这两个前提在平板和桌面都不成立：
     · 你长按的是左上角那张卡，面板却从 1112px 外的底部升起 —— 动作与对象脱钩
     · 为了不空旷把它收成 480px 居中，结果既不贴着对象，也不像桌面控件
   所以宽屏不能「把底部面板改小居中」一刀切，要按浮层的性质分流。
   M3 与 HIG 在这点上给的是同一组答案：
     上下文动作（长按某张卡 / AppBar 的 ⋯）→ 锚定菜单，贴着触发点
     筛选、取值这类要边看边调的          → 侧边面板，非模态，结果保持可见
     破坏性确认                          → 仍然居中模态（这里就是要拦人），只收窄宽度
   下面的 sheet / filterSheet / statePick 都接 ctx，由它们自己决定呈现方式，
   屏幕侧只描述「这是什么浮层」，不描述「长什么样」。
   =========================================================== */

/* 手机：模态底部面板

   结构上<b>三段固定</b>：抓手 + 标题常驻顶部，「取消」常驻底部，
   只有中间的操作项列表滚动（.sheet-body）。
   原先是把所有行直接挂在 .sheet 下、让 .sheet 自己 overflow-y:auto，
   内容短的时候看不出问题 —— 但那是「内容恰好没超过 76%」的侥幸，
   不是正确的结构。压力测试把条目按真机上限膨胀后：
     C6 标题滚到底时上移 575px，D1 上移 1178px —— 标题直接滚出视野，
     用户滚到中间就不知道这个面板在操作哪一天；
     「取消」落在 1390 / 1993px，而设备只有 844px 高 —— 必须盲滚才能退出。
   这正是用户反复提的那件事的另一种形态：内容在可见范围之外。
   筛选面板（.sheet.tall）早就是 head/foot 固定 + body 单独滚，
   这里把同一套结构补齐，两类浮层行为一致。 */
function bottomSheet({ title, sub, rows, cancel = '取消' }){
  return h(`<div class="scrim"></div>
    <div class="sheet">
      <span class="sheet-grip"></span>
      ${title ? `<div class="sheet-head"><b>${title}</b>${sub ? `<em>${esc(sub)}</em>` : ''}</div>` : ''}
      <div class="sheet-body rows">
        ${rows.map(r => `<button class="sheet-row${r.danger ? ' danger' : ''}">
          <span class="ic">${ic(r.icon, { size:18 })}</span>
          <span class="tx"><b>${r.label}</b>${r.sub ? `<em>${r.sub}</em>` : ''}</span>
          ${r.go ? ic('chevR', { size:15, cls:'go' }) : ''}
        </button>`).join('')}
      </div>
      <div class="sheet-foot plain">
        <button class="sheet-row cancel">${cancel}</button>
      </div>
      <span class="wspec abs">showModalBottomSheet</span>
    </div>`);
}

/* 宽屏：锚定菜单。位置由 placeOverlays() 按 anchor 的真实 rect 算，
   对应 Flutter showMenu 要的 RelativeRect —— 不写死坐标，卡片换位置菜单跟着走。
   刻意不给暗 scrim、不给「取消」行：
   暗罩是模态的信号，而菜单本来就是轻量、点外面即关；
   桌面端再放一个占 44px 高的「取消」是手机习惯的惯性，Esc 和点空白就是取消。 */
function menu({ title, sub, rows, anchor, place = 'end' }){
  return h(`<div class="ovl-catch"></div>
    <div class="menu" data-anchor="${anchor}" data-place="${place}">
      ${title ? `<div class="menu-head"><b>${title}</b>${sub ? `<em>${sub}</em>` : ''}</div>` : ''}
      <div class="menu-rows">
        ${rows.map(r => `<button class="menu-row${r.danger ? ' danger' : ''}">
          <span class="ic">${ic(r.icon, { size:17 })}</span>
          <span class="tx"><b>${r.label}</b>${r.sub ? `<em>${r.sub}</em>` : ''}</span>
          ${r.go ? ic('chevR', { size:14, cls:'go' }) : ''}
        </button>`).join('')}
      </div>
      <span class="wspec abs">showMenu · RelativeRect</span>
    </div>`);
}

/** 上下文动作面板。手机底部升起，宽屏锚在触发元素旁。 */
function sheet(ctx, o){
  return ctx.device === 'phone' ? bottomSheet(o) : menu(o);
}

/* ---------- 确认弹窗（F4 删除 / G2 删除 / C7a C8a 未保存） ----------
   这一类三个断点都保持居中模态，不改成锚定菜单：
   删除不可恢复，模态打断正是它的功能。只有宽度要管
   —— 原先 width:84% 在桌面是 1075px，两行字拉成一条横幅，
   读起来要扫过整个屏幕，反而削弱了「停一下」的作用。 */
function dialog({ title, body, notes = [], cancel = '取消', ok = '删除', danger = true }){
  return h(`<div class="scrim"></div>
    <div class="dialog">
      <h3>${title}</h3>
      <p>${body}</p>
      ${notes.length ? `<ul class="dlg-notes">${notes.map(n => `<li>${n}</li>`).join('')}</ul>` : ''}
      <div class="dlg-acts">
        <button class="btn">${cancel}</button>
        <button class="btn fill${danger ? ' danger' : ''}">${ok}</button>
      </div>
      <span class="wspec abs">AlertDialog</span>
    </div>`);
}

/* ---------- 筛选（F5 喜好 / F11 礼物 同一组内容，两种呈现） ----------
   文档：常用 3 组默认展开，其余收进「更多筛选」折叠区，各维度多选。

   筛选是「边调边看」的操作，衡量它的标准只有一条：改完条件能不能立刻看到结果。
   手机上做不到 —— 390 宽放不下列表 + 条件两栏，只能模态盖住，
   于是必须有「查看 N 条结果」这个按钮把人送回列表。
   平板 834 / 桌面 1280 放得下，就不该再借这个妥协：
   改成右侧常驻面板（非模态，无暗罩），列表保持可见，
   勾一个条件列表立即重排，那颗「查看结果」按钮也就不需要了 —— 结果一直在眼前。
   这是 M3 对 >600dp 的建议，也是 HIG 的 inspector 模式。 */
function filterGroups(groups, more, moreN){
  const grp = g => `<div class="fgroup">
    <h4>${g.name}<em>多选</em></h4>
    <div class="chips">${g.items.map(([t, on]) =>
      `<span class="chip${on ? ' on' : ''}">${t}</span>`).join('')}</div>
    ${g.expand ? `<button class="btn text sm">展开全部（${g.expand}）</button>` : ''}
  </div>`;
  return `${groups.map(grp).join('')}
    <button class="foldbtn">${ic('chevD', { size:15 })}更多筛选（${moreN} 项）</button>
    <div class="foldbody">${more.map(grp).join('')}</div>`;
}

function filterSheet(ctx, { groups, more, count, moreN }){
  const body = filterGroups(groups, more, moreN);
  if (ctx.device === 'phone'){
    return h(`<div class="scrim"></div>
      <div class="sheet tall">
        <span class="sheet-grip"></span>
        <div class="sheet-head"><b>筛选</b><button class="btn text sm">重置筛选</button></div>
        <div class="sheet-body">${body}</div>
        <div class="sheet-foot">
          <button class="btn wide fill">查看 ${count} 条结果</button>
          <p class="hint">筛选条件写入 FilterState，跨会话保留。</p>
        </div>
        <span class="wspec abs">DraggableScrollableSheet</span>
      </div>`);
  }
  /* 宽屏：贴右缘的常驻面板。关闭按钮放在面板自己的头部，
     不借用暗罩来承担「点外面关闭」—— 没有暗罩，外面是可以正常操作的内容。 */
  return h(`<aside class="sidepanel">
    <div class="sp-head">
      <div class="sp-ttl"><b>筛选</b><em>共 ${count} 条匹配</em></div>
      <div class="sp-acts">
        <button class="btn text sm">重置</button>
        <button class="iconbtn" aria-label="收起筛选">${ic('close', { size:17 })}</button>
      </div>
    </div>
    <div class="sp-body">${body}</div>
    <div class="sp-foot">
      <p class="hint">改动即时生效，左侧列表同步重排；条件写入 FilterState，跨会话保留。</p>
    </div>
    <span class="wspec abs">常驻 inspector · 非模态</span>
  </aside>`);
}

/* ---------- 列表项 ---------- */
/** 喜好条目（F1 / F7 / 宽屏右栏复用）。data.js 的对象结构 */
function prefItem(p, opts = {}){
  return h(`<div class="item${opts.on ? ' on' : ''}">
    <div class="it-thumb${p.img ? '' : ' ph'}">${p.img ? ic('image', { size:17 }) : '无图'}</div>
    <div class="it-main">
      <div class="it-ttl">
        <h4>${p.name}</h4>
        <span class="tag ${p.like ? 'like' : 'dislike'}">${p.like ? '喜欢' : '不喜欢'}</span>
        ${p.danger ? '<span class="tag warn">雷区</span>' : ''}
      </div>
      <div class="it-sub">
        <span>${p.cat}</span><span>${p.mutual}</span>
        ${p.gift ? `<span class="hasgift">${ic('gift', { size:12 })}已加礼物</span>` : ''}
      </div>
    </div>
    <div class="it-end">${starsIn(p.star, { sm:true })}</div>
  </div>`);
}
/** 礼物条目（F8 / F13 / F14 / 宽屏右栏复用） */
function giftItem(g, opts = {}){
  const dt = g.sent ? `送出 ${g.sent}` : g.plan ? `计划 ${g.plan}` : '无日期';
  return h(`<div class="item${opts.on ? ' on' : ''}">
    <div class="it-thumb ph">${ic('gift', { size:17 })}</div>
    <div class="it-main">
      <div class="it-ttl"><h4>${g.name}</h4>
        <span class="st ${GIFT_STATE_KEY[g.st]}">${g.st}</span></div>
      <div class="it-sub">
        <span>${g.cat}</span><span>${g.lv}</span><span>${g.occ}</span>
        ${g.src ? `<span class="fromsrc">${ic('link', { size:12 })}${g.src}</span>` : '<span class="dim">无关联喜好</span>'}
      </div>
    </div>
    <div class="it-end">
      ${g.pr ? `<span class="prio p${{ '高':'3','中':'2','低':'1' }[g.pr]}">${g.pr}</span>` : ''}
      <span class="num sm">${dt}</span>
    </div>
  </div>`);
}
/** 设置行 */
function setRow({ label, value, go = true, on = false, ico }){
  return `<div class="item${on ? ' on' : ''}">
    ${ico ? `<span class="it-ico">${ic(ico, { size:18 })}</span>` : ''}
    <div class="it-main"><div class="it-ttl"><h4>${label}</h4></div></div>
    <div class="it-end">${value ? `<span class="rowval">${value}</span>` : ''}
      ${go ? ic('chevR', { size:16, cls:'go' }) : ''}</div>
  </div>`;
}

/* ---------- 周期切换器 ----------
   线框图用 ◀ ▶ 字符。换成图标按钮，并把「点中间文字可返回上一层」
   这条交互显式做出来（B3 规则：点年月文字返回月份选择页）。 */
function periodNav({ label, sub, upLink = false }){
  return `<div class="pnav">
    <button class="pn-btn" aria-label="上一个周期">${ic('chevL', { size:17 })}</button>
    <button class="pn-cur${upLink ? ' up' : ''}">
      <b>${label}</b>${sub ? `<em>${sub}</em>` : ''}
    </button>
    <button class="pn-btn" aria-label="下一个周期">${ic('chevR', { size:17 })}</button>
  </div>`;
}

/* ---------- 只读说明页的段落（H4 / H6） ---------- */
function docSections(secs){
  return `<div class="docs">${secs.map(([t, ...lines]) => `<section>
    <h4>${t}</h4>${lines.map(l => `<p>${l}</p>`).join('')}
  </section>`).join('')}</div>`;
}

/* ---------- 主题预览瓦片（H2） ----------
   每格是一个真正按该主题渲染的微缩卡片墙，不是贴图。
   data-theme 写在瓦片上，CSS 变量级联会让内部自动换主题 ——
   这也顺便证明了主题切换只改呈现、不改数据。 */
function themeTile(t, cur, days){
  return `<button class="ttile${t.id === cur ? ' on' : ''}" data-theme="${t.id}" data-theme-pick="${t.id}">
    <div class="tt-prev">
      <div class="tt-wall">${days.map(d => `<div class="tt-card" style="${coverVars(d)};${artVars(d.emotionScore)}">
        <span class="tt-veil"></span>
        <span class="tt-date num">${d.day}</span>
        <span class="tt-wx">${wxIcon(d.weather, { size:11 })}</span>
      </div>`).join('')}</div>
      <div class="tt-chrome"><span class="tt-bar"></span><span class="tt-bar sm"></span></div>
    </div>
    <div class="tt-meta">
      <b>${t.name}</b>
      ${t.id === cur ? `<span class="tt-ck">${ic('check', { size:13 })}</span>` : ''}
      <em>${t.feat}</em>
      <code>${t.id}</code>
    </div>
  </button>`;
}
