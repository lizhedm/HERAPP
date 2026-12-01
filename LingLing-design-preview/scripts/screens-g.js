/* ===========================================================
   G 组 · 回忆（10 屏）
   顶部两个 Tab：时间线 / 高光，默认落在「时间线」。
   G1 高光列表 · G2 删除确认 · G3 类型筛选态 · G4 无高光
   G5 聊天记录不可见（隐藏总结与类型标签）
   G6 时间线 Tab · G7 时间线空状态 · G8 新增/编辑纪念日
   G9 选择日期（公历/农历） · G10 纪念日管理
   =========================================================== */

const G_G = '回忆';

/** 回忆页顶部 Tab。时间线在前、默认选中——它是回忆模块的默认落地。 */
function memTabs(cur){
  return `<div class="tabs">
    <button class="${cur === 0 ? 'on' : ''}">时间线</button>
    <button class="${cur === 1 ? 'on' : ''}">高光</button>
  </div>`;
}

function memoryHeader(cur, opts = {}){
  return appBar({ title:'回忆', large:true, ...opts }) + memTabs(cur);
}

/** 高光条目。封面缩略图用的是日卡片同一套 coverVars —— 列表因此自带一条情绪色带 */
function hlCard(d, opts = {}){
  return h(`<div class="hlcard${opts.on ? ' on' : ''}">
    <div class="hl-cover" style="${coverVars(d)};${artVars(d.emotionScore)}">
      ${coverArt(d, opts.cover || 'auto')}
      <span class="dc-veil"></span>
      <span class="hl-lv">L${d.level}</span>
    </div>
    <div class="hl-body">
      <div class="hl-top">
        <span class="hl-date num">3 月 ${String(d.day).padStart(2, '0')} 日</span>
        ${opts.hidden ? '<span class="hl-type dim">已隐藏</span>' : `<span class="hl-type">${d.hlType}</span>`}
      </div>
      ${opts.hidden ? `<p class="hl-sum dim">内容已隐藏</p>` : `<p class="hl-sum">${esc(d.summary)}</p>`}
      <div class="hl-meta">
        <span>${wxIcon(d.weather, { size:13 })}</span>
        <span class="num">${d.overallScore} / ${d.intimacyScore}</span>
        <span>${emoDot(d)}${d.emotionType} ${d.emotionScore}</span>
      </div>
    </div>
    <span class="wspec abs">Card</span>
  </div>`);
}

function hlChips(curId){
  return `<div class="chips scroll">${HL_TYPES.map(t =>
    `<span class="chip${t.id === curId ? ' on' : ''}" title="${t.rule || '不筛选'}">${t.name}</span>`).join('')}</div>`;
}

reg({
  sid:'G1', title:'回忆 · 高光列表', nav:'mem', group:G_G,
  note:'按日期倒序。每条含封面缩略、日期、类型标签、天气、总分/亲密度、情绪与总结摘要——高光快照的全部字段。长按删除，删除后原始日数据保持完整。',
  build(ctx){
    const hls = MONTH.filter(d => d.highlight).sort((a, b) => b.day - a.day);
    return memoryHeader(1, { sub:`${hls.length} 条 · 按日期倒序`, actions:['search'] })
      + `<div class="content">
        ${hlChips('ALL')}
        <div class="list hl-list">${hls.map(d => hlCard(d, { cover:ctx.cover })).join('')}</div>
        <p class="hint">触发阈值：总分 ≥ <b>85</b> 且情绪分 ≥ <b>70</b>，或总分 ≥ <b>90</b>。阈值从配置读取，不硬编码。</p>
        <span class="wspec">ListView.builder</span>
      </div>`;
  }
});

reg({
  sid:'G5', title:'回忆 · 聊天记录不可见', nav:'mem', group:G_G,
  note:'12.4 本机把聊天记录设为不可见后的高光列表。高光类型由总结与亮点判定（综合高光、有趣对话），条目里的总结也是原文的概括，所以类型标签和总结一起去掉，只留日期、分数、天气与情绪。封面保留：它由情绪分生成，不含原文。',
  build(ctx){
    const hls = MONTH.filter(d => d.highlight).sort((a, b) => b.day - a.day);
    return memoryHeader(1, { sub:`${hls.length} 条 · 内容已隐藏`, actions:['search'] })
      + `<div class="content">
        ${hlChips('ALL')}
        <div class="notice">
          <span class="ic">${ic('lock', { size:15 })}</span>
          <div><b>聊天记录当前设为不可见。</b>高光的总结与类型标签已隐藏，日期、分数、天气与情绪照常展示。</div>
        </div>
        <div class="list hl-list">${hls.map(d => hlCard(d, { cover:ctx.cover, hidden:true })).join('')}</div>
      </div>`;
  }
});

reg({
  sid:'G2', title:'删除高光确认', nav:'mem', group:G_G,
  note:'长按触发。三条影响说明必须同时给：聊天与评估数据完整保留 / 删除为终态 / 重新评估若仍达标会再次自动生成。少给第三条用户会以为删掉就永久没了。',
  back:'G1',
  build(ctx){
    const hls = MONTH.filter(d => d.highlight).sort((a, b) => b.day - a.day);
    return memoryHeader(1, { sub:`${hls.length} 条 · 按日期倒序`, actions:['search'] })
      + `<div class="content">
        ${hlChips('ALL')}
        <div class="list hl-list">${hls.map((d, i) => hlCard(d, { cover:ctx.cover, on:i === 0 })).join('')}</div>
      </div>`;
  },
  overlay(ctx){
    const d = MONTH.filter(x => x.highlight).sort((a, b) => b.day - a.day)[0];
    return dialog({
      title:'删除高光回忆',
      body:`确认删除 3 月 ${d.day} 日的高光回忆？`,
      notes:[
        '该日聊天记录与评估数据保持完整',
        '删除为终态，标记 HighlightMemory.deleted',
        '该日期重新评估后若仍满足触发条件，会重新自动生成'
      ],
      cancel:'取消', ok:'删除'
    });
  }
});

reg({
  sid:'G3', title:'回忆 · 类型筛选态', nav:'mem', group:G_G,
  note:'选中类型 chip 高亮 + 结果数量 + 过滤后列表 + 类型判定优先级速查。把优先级表放在筛选态里是对的：用户正是在这里会问「为什么这天算高亲密不算综合高光」。',
  build(ctx){
    const all = MONTH.filter(d => d.highlight);
    const hit = all.filter(d => d.hlType === '高亲密').sort((a, b) => b.day - a.day);
    const shown = hit.length ? hit : all.sort((a, b) => b.day - a.day).slice(0, 2);
    return memoryHeader(1, { sub:'按类型筛选', actions:['search'] })
      + `<div class="content">
        ${hlChips('INTIMACY')}
        ${listHead('高亲密 · 按日期倒序', shown.length)}
        <div class="list hl-list">${shown.map(d => hlCard(d, { cover:ctx.cover })).join('')}</div>
        <div class="card flat">
          <h3 class="sec-ttl">类型判定优先级</h3>
          <ol class="priolist">${HL_TYPES.filter(t => t.rule).map((t, i) => `<li>
            <span class="pl-n num">${i + 1}</span>
            <span class="pl-tx"><b>${t.name}</b><em>${t.rule}</em></span>
          </li>`).join('')}</ol>
          <p class="hint">按顺序依次判定，<b>前一条命中即停止</b>。手动标记的高光类型固定为综合高光。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'G4', title:'回忆 · 无高光', nav:'mem', group:G_G,
  note:'空状态向用户暴露具体阈值数字（85 / 70 / 90），数字从配置读取不硬编码——用户看到门槛才知道「为什么我一条都没有」。',
  build(ctx){
    return memoryHeader(1)
      + `<div class="content">${emptyState({
        kind:'none',
        title:'还没有高光回忆',
        desc:'总分达到 85 且情绪分达到 70，或总分达到 90 的日期会自动成为高光回忆。',
        actions:['去时间墙看看']
      })}
      <p class="hint">也可以在任意日详情里手动「标记为高光」，手动高光的类型固定为综合高光。</p>
      </div>`;
  }
});

/* ───────────── 时间线 Tab 与纪念日管理（G6–G10） ───────────── */

/** 时间线条目。竖线由 .timeline 的左边框贯穿，圆点绝对定位落在线上。
    纪念日条目：圆点取该纪念日色，卡片显示名称 + 倒数/正数。
    备注条目：圆点中性色，日期行 + 备注卡片；同一天若带纪念日，再合并一张纪念日卡。 */
function tlItem(it){
  if (it.kind === 'annv'){
    const c = annvColorOf(annvByName(it.name));
    return `<div class="tl-item">
      <span class="tl-dot" style="background:${c.fg}"></span>
      <div class="tl-card">
        <span class="tl-tag" style="background:${c.bg};color:${c.fg}">纪念日</span>
        <div class="tl-tx"><b>${esc(it.name)}</b><em>${annvDeltaText(it.delta)} · ${it.dateLabel}</em></div>
      </div>
    </div>`;
  }
  let group = `<div class="tl-card note">
    <span class="tl-tag note">备注</span>
    <p class="tl-note">${esc(it.text)}</p>
  </div>`;
  if (it.annv){
    const c = annvColorOf(annvByName(it.annv.name));
    group += `<div class="tl-card">
      <span class="tl-tag" style="background:${c.bg};color:${c.fg}">纪念日</span>
      <div class="tl-tx"><b>${esc(it.annv.name)}</b><em>${annvDeltaText(it.annv.delta)}</em></div>
    </div>`;
  }
  return `<div class="tl-item">
    <span class="tl-dot note"></span>
    <div class="tl-group">
      <div class="tl-date num">${it.dateLabel}</div>
      ${group}
    </div>
  </div>`;
}

/** 时间线右上角的「管理纪念日」入口。G6/G7 都有，统一成一个小链接按钮。 */
function mgmtLink(){
  return `<div class="tl-top"><button class="mgmt-link">管理纪念日 ${ic('chevR', { size:13 })}</button></div>`;
}

reg({
  sid:'G6', title:'回忆 · 时间线 Tab', nav:'mem', group:G_G,
  note:'底部导航「回忆」的默认落地屏（时间线在前）。竖线纵向贯穿各日期节点，未来纪念日在上显示倒数，按日期倒序的备注在下。只渲染有备注或纪念日的日期；同一天同时有备注与纪念日时合并为一个日期分组。右上角「管理纪念日」进入 G10。',
  build(){
    return memoryHeader(0, { sub:'时间线 · 只展示有备注或纪念日的日期' })
      + `<div class="content">
        ${mgmtLink()}
        <div class="timeline">${TIMELINE.map(tlItem).join('')}</div>
        <p class="hint">只展示有备注或纪念日的日期；纪念日收录今天及未来 90 天内的发生日，备注展示全部已填写备注的日期。聊天记录设为不可见时，备注条目隐藏正文并显示「内容已隐藏」，纪念日条目照常展示。</p>
        <span class="wspec">CustomScrollView · SliverList</span>
      </div>`;
  }
});

reg({
  sid:'G7', title:'回忆 · 时间线空状态', nav:'mem', group:G_G,
  note:'时间线没有任何条目时（未来 90 天无纪念日且未添加任何备注）。只要存在任意一条备注或纪念日，即展示列表而非空态。「去添加纪念日」直达 G8。',
  build(){
    return memoryHeader(0)
      + `<div class="content">
        ${mgmtLink()}
        ${emptyState({
          kind:'none',
          title:'这段时间没有即将到来的纪念日',
          desc:'未来 90 天没有纪念日或还未添加备注。添加纪念日后会出现在这里。',
          actions:['去添加纪念日']
        })}
      </div>`;
  }
});

/** 纪念日表单（G8 / G9 共用）。dim=true 给 G9 的弹窗做背景虚化。
    与线框图逐字段对齐：名称（≤20）· 目标日（打开 G9）· 重复类型 · 间隔 x · 实时预览。 */
function annvForm(dim){
  return `<div${dim ? ' class="dim"' : ''}>
    ${field({
      label:'事件名称', req:true,
      children:textIn('恋爱纪念日', '', { caret:true }),
      counter:'5 / 20',
      hint:'名称必填，最多 20 个字。'
    })}
    ${field({
      label:'目标日', req:true,
      children:`<button class="input sel js-date"><span>2026-12-13（公历）</span>${ic('cal', { size:15 })}</button>`,
      hint:'点「选择日期」在弹窗内选择目标日，并切换公历 / 农历。'
    })}
    ${field({
      label:'重复设置',
      children:segIn(['不重复', '每周', '每月', '每年'], 3)
    })}
    ${field({
      label:'间隔',
      children:`<div class="every-row">每 <span class="every-in num">1</span> 年重复</div>`,
      hint:'重复设置为「不重复」时不展示间隔，只在该目标日当天命中。'
    })}
    <details class="fold milestone-fold">
      <summary>固定天数纪念日</summary>
      <div class="fold-body"><div class="chips">
        ${[100, 200, 300, 520, 1000, 1314].map(days => `<label class="chip"><input type="checkbox">${days}天</label>`).join('')}
      </div></div>
    </details>
    <div class="card flat">
      <h3 class="sec-ttl">实时预览</h3>
      <p class="hint">目标日在未来显示「距离还有 12 天」；目标日在过去显示「已过 N 天」。重复纪念日按最近一次发生日计算。农历目标日保留原值，发生日按当年公历日期计算。</p>
    </div>
  </div>`;
}

reg({
  sid:'G8', title:'新增 / 编辑纪念日', nav:'mem', group:G_G,
  note:'由 G6 时间线、G7 空状态或 G10 管理页进入。名称必填 ≤20 字、目标日必填、间隔 x 为正整数。固定天数纪念日默认折叠，可多选 100/200/300/520/1000/1314 天，与原有重复规则独立。实时预览按最近发生日计算。编辑态底部多一个删除入口（二次确认）。',
  back:'G6',
  build(){
    return appBar({ title:'新增纪念日', lead:'back', large:true })
      + `<div class="content">${annvForm(false)}</div>`
      + formFoot(false);
  }
});

reg({
  sid:'G9', title:'选择日期 · 公历 / 农历', nav:'mem', group:G_G,
  note:'G8 点「选择日期」后弹出的居中日期选择弹窗（不是另一个页面）。顶部公历/农历分段切换；点击年份或月份打开纵向滚轮快速选择，农历月份含闰月；月份切换 + 星期表头 + 选中日高亮。确定回填目标日，取消不改原值。',
  back:'G8',
  build(){
    /* 表单背景虚化：只铺字段，不挂 formFoot —— 弹窗盖住底部，按钮被遮住没必要画 */
    return appBar({ title:'新增纪念日', lead:'back', large:true })
      + `<div class="content">${annvForm(true)}</div>`;
  },
  overlay(){
    /* 2026-12 网格：12 月 1 日是周二 → 周一起算偏移 1。
       前导 1 格（上月 30）+ 本月 1-31 + 三尾随（下月 1-3），共 35 格，
       与线框图逐格一致。选中日 13 号（圆底）。 */
    const year = 2026, month = 11;                          // 11 = 12 月（0 基）
    const firstWd = (new Date(year, month, 1).getDay() + 6) % 7;  // 周一=0
    const dayCount = new Date(year, month + 1, 0).getDate();
    const prevCount = new Date(year, month, 0).getDate();
    const cells = [];
    for (let i = 0; i < firstWd; i++) cells.push({ n: prevCount - firstWd + 1 + i, out:true });
    for (let d = 1; d <= dayCount; d++) cells.push({ n:d, sel:d === 13 });
    const tail = (7 - (cells.length % 7)) % 7;
    for (let i = 1; i <= tail; i++) cells.push({ n:i, out:true });
    const wk = ['一','二','三','四','五','六','日'];
    return h(`<div class="scrim"></div>
      <div class="dialog picker">
        <div class="pk-head">
          <b>选择目标日</b>
          <span class="pk-seg">${segIn(['公历', '农历'], 0)}</span>
        </div>
        <div class="pk-month">
          <button class="pk-nav">${ic('chevL', { size:16 })}</button>
          <b><span style="text-decoration:underline;text-underline-offset:3px">2026 年</span>　<span style="text-decoration:underline;text-underline-offset:3px">12 月</span></b>
          <button class="pk-nav">${ic('chevR', { size:16 })}</button>
        </div>
        <div class="pk-grid">
          ${wk.map(w => `<span class="pk-hd">${w}</span>`).join('')}
          ${cells.map(c => `<span class="pk-cell${c.out ? ' out' : ''}${c.sel ? ' sel' : ''}">${c.n}</span>`).join('')}
        </div>
        <p class="hint">切到农历后按农历日期选择，确定后保留农历日期。</p>
        <div class="pk-acts">
          <button class="btn pk-cancel">取消</button>
          <button class="btn fill pk-ok">确定</button>
        </div>
        <span class="wspec abs">showDialog · CalendarDatePicker</span>
      </div>`);
  }
});

reg({
  sid:'G10', title:'纪念日管理', nav:'mem', group:G_G,
  note:'G6 点「管理纪念日」进入。顶部搜索框按名称查询，为空时展示全部。「＋ 新增纪念日」进 G8。列表按目标日倒序，每项显示名称、目标日（农历加标记）、重复设置与倒数/正数，并提供编辑与删除。纪念日为唯一数据源，改动实时同步到时间线与时间墙标签。',
  back:'G6',
  build(){
    return appBar({ title:'纪念日管理', lead:'back', large:true })
      + `<div class="content">
        ${searchBar('搜索纪念日名称')}
        <button class="btn fill wide add-annv">${ic('plus', { size:16 })} 新增纪念日</button>
        ${listHead('全部纪念日 · 按目标日倒序', ANNIVERSARIES.length)}
        <div class="list">${ANNIVERSARIES.map(a => `<div class="item mgmt-item">
          <div class="it-main">
            <div class="it-ttl"><h4>${esc(a.name)}</h4></div>
            <div class="it-sub"><span>${annvMeta(a).join(' · ')}</span></div>
          </div>
          <div class="mgmt-acts">
            <button class="mgmt-edit">编辑</button>
            <button class="mgmt-del">删除</button>
          </div>
        </div>`).join('')}</div>
        <p class="hint">改动实时同步到时间线与时间墙标签。删除只移除该纪念日及其标签，备注、评估与其他纪念日不受影响。农历录入在此保留原日期并加「农历」标记。</p>
        <span class="wspec">ListView.separated</span>
      </div>`;
  }
});
