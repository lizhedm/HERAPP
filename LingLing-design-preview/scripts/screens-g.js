/* ===========================================================
   G 组 · 回忆（5 屏）
   G1 高光列表 · G2 删除确认 · G3 类型筛选态 · G4 无高光
   G5 聊天记录不可见（隐藏总结与类型标签）
   =========================================================== */

const G_G = '回忆';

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
    return appBar({ title:'回忆', sub:`${hls.length} 条 · 按日期倒序`, actions:['search'], large:true, xl:true })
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
    return appBar({ title:'回忆', sub:`${hls.length} 条 · 内容已隐藏`, actions:['search'], large:true, xl:true })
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
    return appBar({ title:'回忆', sub:`${hls.length} 条 · 按日期倒序`, actions:['search'], large:true, xl:true })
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
    return appBar({ title:'回忆', sub:'按类型筛选', actions:['search'], large:true, xl:true })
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
    return appBar({ title:'回忆', large:true, xl:true })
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
