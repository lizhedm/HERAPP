/* ===========================================================
   B 组 · 时间墙（7 屏）
   B0 无数据 · B1 年视图 · B2 月份宫格 · B3 月视图卡片墙 · B4 周定位态
   B5 月视图 · 纪念日标签 · B6 月视图 · 正序/倒序切换
   =========================================================== */

const G_B = '时间墙';

reg({
  sid:'B0', title:'时间墙 · 无数据', nav:'wall', group:G_B,
  note:'首次启动且无任何已同步日期。同步由配置驱动，用户侧手动入口统一收在设置页，所以这里只给「查看同步状态」一个出口，不给「立即同步」。',
  build(){
    return appBar({ title:'时间墙', large:true })
      + `<div class="content">${emptyState({
        kind:'none',
        title:'还没有聊天记录',
        desc:'应用会按配置自动同步聊天记录，同步完成后这里会按年月展示。',
        actions:['查看同步状态']
      })}</div>`;
  }
});

reg({
  sid:'B1', title:'时间墙 · 年视图', nav:'wall', group:G_B,
  note:'同步成功后的默认落地屏。年视图不展示年度关系天气（周期天气只在月份格、月视图顶部与趋势页出现）——所以这里用 12 格记录量迷你条代替天气，一眼看出该年哪几个月有数据。',
  build(){
    return appBar({ title:'时间墙', sub:'按年倒序 · 点年份进入月份选择', actions:['search'], large:true, xl:true })
      + `<div class="content">
        ${YEARS.map(y => {
          const ms = yearMonths(y.year);
          return `<div class="yearcard">
            <span class="yc-y num">${y.year}</span>
            <div class="yc-main">
              <p>有记录 ${y.months} 个月 · 共 ${y.days} 天</p>
              <div class="yc-nums">
                <div><i>平均总分</i><b class="num">${y.avg}</b></div>
                <div><i>平均亲密度</i><b class="num">${y.intimacy}</b></div>
              </div>
              <div class="yc-spark" title="12 个月的记录量">${ms.map(m =>
                `<i class="${m.empty ? 'off' : ''}" style="height:${m.empty ? 3 : Math.round(6 + (m.days / 31) * 12)}px" title="${m.m} 月${m.empty ? ' 无记录' : ` ${m.days} 天`}"></i>`
              ).join('')}</div>
            </div>
            ${ic('chevR', { size:17, cls:'go' })}
            <span class="wspec abs">Card · InkWell</span>
          </div>`;
        }).join('')}
        <button class="btn wide">更早年份…</button>
        <p class="hint">年度均分按该年有评估日期计算，进行中日期不计入。</p>
      </div>`;
  }
});

reg({
  sid:'B2', title:'年内月份选择页', nav:'wall', group:G_B,
  note:'12 格宫格，3 列 × 4 行。点年份先到这里，再点某月进月视图，不直接落到某个月。无记录月是真禁用态：去掉阴影与边框实色，在视觉上退到底层，不只是变灰。',
  build(){
    const ms = yearMonths(2026);
    const has = ms.filter(m => !m.empty).length;
    return `${periodNav({ label:'2026 年', sub:`有记录 ${has} 个月 · 共 62 天` })}`
      + appBar({ title:'选择月份', sub:'点击有记录的月份进入月视图', lead:'back' })
      + `<div class="content">
        <div class="mgrid">${ms.map(m => {
          if (m.empty) return `<div class="mcell off" aria-disabled="true">
            <span class="mc-m num">${m.m}<em>月</em></span>
            <span class="mc-d">无记录</span>
          </div>`;
          return `<button class="mcell${m.m === 3 ? ' on' : ''}">
            <span class="mc-m num">${m.m}<em>月</em></span>
            <span class="mc-d">${m.days} 天</span>
            <span class="mc-wx">${wxIcon(m.weather, { size:17 })}<b class="mc-avg num">${m.avg}</b></span>
          </button>`;
        }).join('')}</div>
        <p class="hint">月份格的天气按该月有评估日期的<b>天气综合分</b>平均值映射（总分×0.4 + 情绪分×0.25 + 亲密度×0.15 + 沟通比×0.2），不应用雾与雪规则。</p>
        <span class="wspec">GridView.count · crossAxisCount 3</span>
      </div>`;
  }
});

/* B3 / B4 的卡片墙复用 screens.js 的 monthBar + wall */
reg({
  sid:'B3', title:'月视图 · 日卡片墙', nav:'wall', group:G_B,
  note:'核心屏。2 列卡片墙，三种手势分工：轻点主体切三态 · 长按出面板 · 点右下角进详情。顶部切换器点年月文字返回月份选择页（虚下划线即为可点提示）。',
  build(ctx){
    return monthBar() + wallLegend(ctx.cardState)
      + `<div class="content flush tight">${wall(ctx.cardState, ctx.cover)}</div>`;
  }
});

reg({
  sid:'B4', title:'月视图 · 周定位态', nav:'wall', group:G_B,
  note:'从趋势页月粒度数据点跳入。该周 7 张卡片加描边高亮并自动滚到第一张；跨月的周在起始日所属月份展示，落在其他月份的日期不加高亮。',
  build(ctx){
    const wkDays = [9, 10, 11, 12, 13, 14, 15];
    return monthBar()
      + `<div class="weekbar">
        <div class="wk-tx">
          <b>2026 年第 11 周</b>
          <em>03/09 - 03/15 · ${wxIcon('PARTLY_CLOUDY', { size:14 })} 多云 · 均分 82</em>
        </div>
        <button class="btn sm">显示全月</button>
        <span class="wspec abs">Chip</span>
      </div>`
      + `<div class="content flush tight">
        ${wall(ctx.cardState, ctx.cover, { wk:wkDays, noSel:true })}
        <p class="hint" style="margin:8px 18px 0">周摘要行的天气按该周有评估日期的天气综合分平均值映射。点「显示全月」清除高亮与周摘要行，回到 B3。</p>
      </div>`;
  }
});

reg({
  sid:'B5', title:'月视图 · 纪念日标签', nav:'wall', group:G_B,
  note:'B3 当月某日命中纪念日时，日卡片底部贴彩色标签。同一纪念日在所有日期、所有屏颜色一致；单卡最多 3 个，超出折叠为「+N」；封面态与总结态都展示，当天卡、无消息日、未同步日同样可展示。',
  build(ctx){
    return monthBar()
      + `<div class="content">
        <div class="cardrule">
          <div class="cr-tx">纪念日以彩色标签贴在日卡片底部。同一纪念日处处同色，单卡最多 <b>3</b> 个、超出折叠为「+N」，封面态与总结态都展示。</div>
          <span class="wspec abs">—</span>
        </div>
        <div class="annv-demo">
          ${/* static:true —— 两张是版式示意、共用同一 MONTH，避免轻点把两张一起翻 */''}
          ${dayCard(MONTH[10], 'COVER',   { cover:ctx.cover, static:true, annv:['恋爱三周年','每月纪念'] })}
          ${dayCard(MONTH[11], 'SUMMARY', { cover:ctx.cover, static:true, annv:['结婚纪念日','初次见面','每月纪念','恋爱三周年'] })}
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">标签配色 · 同一纪念日恒同色</h3>
          <div class="annv-key">${ANNIVERSARIES.map(a => {
            const c = annvColorOf(a);
            return `<span class="ak-row">
              <i style="background:${c.bg};color:${c.fg}">${esc(a.name.slice(0, 1))}</i>
              <b>${esc(a.name)}</b>
              <em>${annvMeta(a).slice(1).join(' · ')}</em>
            </span>`;
          }).join('')}</div>
          <p class="hint">颜色按创建顺序从预置调色板轮转分配，与时间线（G6）读取同一份纪念日数据、保持一致。标签只读、点击不跳转；进入日详情仍走卡片右下角箭头。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'B6', title:'月视图 · 正序 / 倒序切换', nav:'wall', group:G_B,
  note:'B3 顶部月份切换器旁切排列顺序。默认倒序（月末在上），与年视图、月份选择页口径一致。排序只改卡片排列顺序，不改每张卡各自的两态状态、纪念日标签与周定位高亮；偏好跨会话保留、不回写后端。',
  build(ctx){
    const days = MONTH.slice().reverse();   // 倒序：月末在上
    return monthBar()
      + `<div class="sortbar">
        <span class="sb-lb">排列顺序</span>
        ${segIn(['正序','倒序'], 1)}
        <span class="sb-hint">默认倒序 · 月末在上</span>
        <span class="wspec abs">SegmentedButton</span>
      </div>`
      + `<div class="content flush tight">
        <div class="wall">${days.map(d =>
          dayCard(d, ctx.cardState, { cover:ctx.cover, sel:d.day === DAY_SEL.day })).join('')}</div>
        <p class="hint" style="margin:8px 18px 0">切到「正序」后月初在上。仅改变排列顺序，卡片状态、纪念日标签与周定位高亮都不变。</p>
      </div>`;
  }
});
