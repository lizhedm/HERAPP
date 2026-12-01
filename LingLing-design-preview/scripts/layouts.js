/* ===========================================================
   layouts.js · 三档断点的 shell 组装
   手机   : AppBar + content + NavigationBar
   平板   : NavigationRail（紧凑，仅图标）+ master | detail
   桌面   : 窗口栏 + NavigationRail（带标签）+ master | detail
   ---------------------------------------------------------------
   宽屏不是把手机布局拉宽。60 屏按「这一屏在宽屏下的右栏放什么」
   分成五类，由 screen.chrome / nav 决定：
   · bare  整页态（A1-A6 / A9）→ 宽屏居中单栏，不强行塞 master-detail
   · form  表单（C7/C8/F2/F3/F6/F9）→ 左列表上下文 + 右表单
   · wall  时间墙 → 左卡片墙 + 右日详情（master-detail 的最佳用例）
   · pref  喜好礼物 → 左列表 + 右条目详情
   · 其余  趋势 / 回忆 / 设置 → 左主体 + 右派生信息
   =========================================================== */

/** 时间墙类屏幕在宽屏下的右栏：日详情常驻 */
function detailPane(ctx){
  const d = DAY_SEL;
  return h(`<div class="pane pane-detail">
    ${appBar({ title:'3 月 14 日', sub:'周六 · 186 条消息 · 已评估', actions:['mark','more'], large:true })}
    <div class="content">
      ${evalCard(d)}
      ${statsFold(false)}
      <h3 class="sec-ttl">对话流 <b>186</b></h3>
      ${chatFlow()}
    </div>
  </div>`);
}

/** 喜好类屏幕在宽屏下的右栏：条目详情 */
function prefDetailPane(ctx){
  const p = PREFS[0];
  return h(`<div class="pane pane-detail">
    ${appBar({ title:p.name, sub:`${p.cat} · ${p.like ? '喜欢' : '不喜欢'} · ${p.star} 星`, actions:['edit','more'], large:true })}
    <div class="content">
      <div class="card">
        <h3 class="sec-ttl">喜好信息</h3>
        <div class="statgrid">
          <div class="statcell"><i>类型</i><b style="font-size:13px">${p.like ? '喜欢' : '不喜欢'}</b></div>
          <div class="statcell"><i>分类</i><b style="font-size:13px">${p.cat}</b></div>
          <div class="statcell"><i>星级</i><b>${starsIn(p.star, { sm:true })}</b></div>
          <div class="statcell"><i>共同喜好</i><b style="font-size:13px">${p.mutual}</b></div>
        </div>
        ${field({ label:'备注', children:`<p class="readonly">她说冷泡的更好喝，夏天常备。上次在那家店买过一罐，已经喝完了。</p>`, counter:'34 / 200' })}
      </div>
      <div class="card">
        <h3 class="sec-ttl">关联礼物 <b>1</b></h3>
        ${giftItem(giftBy('草莓蛋糕'))}
        <button class="btn text">${ic('plus', { size:14 })} 再加入一个礼物条目</button>
        <p class="hint">一个喜好可生成多个礼物条目，礼物保留 preferenceId 关联字段。</p>
      </div>
      <div class="btn-row">
        <button class="btn">编辑</button>
        <button class="btn">加入礼物清单</button>
      </div>
    </div>
  </div>`);
}

/** 礼物类屏幕在宽屏下的右栏：礼物详情（复用 F12 的内容结构） */
function giftDetailPane(ctx){
  const s = SCREENS.F12;
  return h(`<div class="pane pane-detail">${s ? s.build(ctx) : ''}</div>`);
}

/** 趋势类的右栏：周期洞察 */
function trendPane(ctx){
  const hls = MONTH.filter(d => d.highlight).sort((a, b) => b.day - a.day).slice(0, 3);
  return h(`<div class="pane pane-detail">
    ${appBar({ title:'周期洞察', sub:'由曲线与日历派生 · 点条目跳对应日期', large:true })}
    <div class="content">
      <div class="card">
        <h3 class="sec-ttl">本月摘要</h3>
        <div class="statgrid">
          <div class="statcell"><i>平均总分</i><b class="num">${MONTH_AVG}</b></div>
          <div class="statcell"><i>月关系天气</i><b style="font-size:14px">${wxIcon(MONTH_WX, { size:16 })} ${WX[MONTH_WX].name}</b></div>
          <div class="statcell"><i>有评估天数</i><b class="num">${EVALED.length}<em>/31</em></b></div>
          <div class="statcell"><i>高光日</i><b class="num">${MONTH.filter(d => d.highlight).length}</b></div>
        </div>
        <p class="hint">周 / 月天气按有评估日期的天气综合分平均值映射，不应用雾与雪规则。进行中日期不计入。</p>
      </div>
      <div class="card flat">
        <h3 class="sec-ttl">色系图例</h3>
        ${heatLegend()}
      </div>
      <h3 class="sec-ttl">本月高光 <b>${MONTH.filter(d => d.highlight).length}</b></h3>
      <div class="list hl-list">${hls.map(d => hlCard(d, { cover:ctx.cover })).join('')}</div>
    </div>
  </div>`);
}

/** 回忆类的右栏：该高光对应的日详情 */
function memPane(ctx){
  const d = MONTH.filter(x => x.highlight).sort((a, b) => b.day - a.day)[0];
  return h(`<div class="pane pane-detail">
    ${appBar({ title:`3 月 ${d.day} 日`, sub:`${d.hlType} · 自动生成`, actions:['mark','more'], large:true })}
    <div class="content">
      ${evalCard(d)}
      <div class="card">
        <h3 class="sec-ttl">高光快照字段</h3>
        <div class="chips">${['日期','总分','情绪类型','情绪分','亲密度','总结','亮点','封面等级','天气','高光类型'].map(f =>
          `<span class="chip soft">${f}</span>`).join('')}</div>
        <p class="hint">快照在达标时生成并固化。该日重新评估后若仍达标会刷新快照；删除后再次达标会重新生成。</p>
      </div>
      ${readonlyTags()}
    </div>
  </div>`);
}

/** 设置类屏幕在宽屏下的左栏：设置项索引 */
function settingsIndex(cur, ctx){
  const theme = THEMES.find(t => t.id === ctx.theme) || THEMES[0];
  const rows = [
    ['同步状态', '上次同步 11-13 23:00 · 部分成功', null],
    ['失败日期列表', '3 条待处理', 'H7'],
    ['主题', theme.name, 'H2'],
    ['显示偏好', '5 项配置', 'H3'],
    ['隐私说明', '本地加密 · AI 脱敏', 'H4'],
    ['封面与天气规则说明', '两套综合分 · 12 级天气', 'H5'],
    ['关于', '版本 1.1.0', 'H6']
  ];
  return appBar({ title:'设置', large:true, xl:true })
    + `<div class="content tight">
      <div class="list">${rows.map(([t, sub, sid]) => `<div class="item${sid === cur ? ' on' : ''}">
        <div class="it-main"><div class="it-ttl"><h4>${t}</h4></div>
        <div class="it-sub"><span>${sub}</span></div></div>
        ${ic('chevR', { size:16, cls:'go' })}
      </div>`).join('')}</div>
      <p class="hint">宽屏下设置是标准的「索引 + 详情」：左侧常驻条目列表，右侧是当前条目的内容。</p>
    </div>`;
}

/** 表单类屏幕在宽屏下的左栏：给表单一个上下文，而不是空着半屏 */
function formContextPane(sid, ctx){
  if (sid === 'C7' || sid === 'C8'){
    return monthBar() + wallLegend(ctx.cardState)
      + `<div class="content flush tight">${wall(ctx.cardState, ctx.cover)}</div>`;
  }
  if (sid === 'F9'){
    return `<div class="tabs"><button>喜好</button><button class="on">礼物</button></div>`
      + appBar({ title:'喜好与礼物', actions:['archive','search'], large:true })
      + `<div class="content">
        ${listHead('按计划日期升序', GIFTS.length)}
        <div class="list">${GIFTS.map(g => giftItem(g, { on:g.name === '蓝牙耳机' })).join('')}</div>
      </div>`;
  }
  // F2 / F3 / F6 都从喜好列表进入
  return `<div class="tabs"><button class="on">喜好</button><button>礼物</button></div>`
    + appBar({ title:'喜好与礼物', actions:['search'], large:true })
    + `<div class="content">
      ${listHead('按星级降序', PREFS.length)}
      <div class="list">${PREFS.map((p, i) => prefItem(p, { on:i === 0 })).join('')}</div>
    </div>`;
}

/* ---------- 组装 ---------- */
function renderDevice(sid, ctx){
  const s = SCREENS[sid];
  const dev = ctx.device;
  const cls = ['device'];
  if (ctx.grid) cls.push('showgrid');
  if (ctx.spec) cls.push('showspec');

  // 浮层挂在 .device 层（对应 Flutter 的 Overlay），不被 .app 的 overflow 裁切
  let ov = s.overlay ? s.overlay(ctx) : '';
  /* 常驻侧板是例外：它不是浮层，是第三栏。
     若仍挂在 .device 层绝对定位，它会压在右栏内容上 —— 那还是个浮层，
     只是换了个方向盖住东西。要让它真正「不遮挡」，必须进 .app 的 flex 流，
     由它挤压其他栏的宽度。所以这里把它从浮层队列摘出来，交给下面拼装。
     Flutter 侧对应的也不是 Overlay，而是 Row 里多一个定宽子项。 */
  let sidePanel = '';
  if (ov.includes('class="sidepanel"')){ sidePanel = ov; ov = ''; }
  // 某些屏的卡片默认态是固定的（C1/C2/C3），不跟随 Tweaks
  const c = s.cardState ? Object.assign({}, ctx, { cardState:s.cardState }) : ctx;

  let app = '';
  if (dev === 'phone'){
    app = `<div class="app"><div class="pane">${s.build(c)}</div></div>${s.nav ? navBar(s.nav) : ''}`;
  } else if (s.chrome === 'bare'){
    /* 整页态在宽屏下居中，不做 master-detail —— 一个「鉴权失败」没有第二栏可放。
       强行分栏会让右边空着半屏，那比单栏更糟。 */
    app = `<div class="app">${s.nav ? navRail(s.nav) : ''}
      <div class="pane pane-center"><div class="centerbox">${s.build(c)}</div></div>
    </div>`;
  } else {
    let master, detail;
    if (s.chrome === 'form'){
      master = formContextPane(sid, c);
      detail = `<div class="pane pane-detail pane-form">${s.build(c)}</div>`;
    } else if (s.nav === 'wall'){
      if (s.detail){
        /* 日详情类：左边放卡片墙做定位，右边是这一屏本身的内容 */
        master = monthBar() + wallLegend(c.cardState)
          + `<div class="content flush tight">${wall(c.cardState, c.cover)}</div>`;
        detail = `<div class="pane pane-detail">${s.build(c)}</div>`;
      } else {
        master = s.build(c);
        detail = detailPane(c);
      }
    } else if (s.nav === 'pref'){
      master = s.build(c);
      /* 礼物类的右栏给礼物详情，喜好类给喜好详情 —— 右栏必须和左栏在讲同一件事 */
      const giftSide = ['F8','F10','F11','F13','F14'].includes(sid);
      detail = sid === 'F12' ? prefDetailPane(c) : giftSide ? giftDetailPane(c) : prefDetailPane(c);
    } else if (s.nav === 'trend'){
      master = s.build(c);
      detail = trendPane(c);
    } else if (s.nav === 'mem'){
      master = s.build(c);
      detail = memPane(c);
    } else if (s.nav === 'set'){
      master = settingsIndex(s.sid, c);
      detail = `<div class="pane pane-detail">${s.build(c)}</div>`;
    } else {
      master = s.build(c);
      detail = detailPane(c);
    }
    /* 筛选侧板展开时，右侧详情栏让位：一屏同时要「列表 + 条件 + 详情」三栏，
       在 834 宽上会把每栏都压到没法读。详情是此刻最不相关的那一栏
       —— 你正在调筛选，关心的是列表怎么变，不是某一条的细节。 */
    app = `<div class="app${sidePanel ? ' has-side' : ''}">${navRail(s.nav || 'wall')}
      <div class="pane pane-master">${master}</div>
      ${sidePanel || detail}
    </div>`;
  }
  return h(`<div class="${cls.join(' ')}" data-d="${dev}" data-density="${ctx.density}">
    ${statusBar(dev)}${app}${ov}
  </div>`);
}
