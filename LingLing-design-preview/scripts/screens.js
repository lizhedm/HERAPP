/* ===========================================================
   screens.js · 10 个核心屏 + 1 个附加屏
   每屏导出 { sid, title, note, nav, build(ctx) }
   ctx = { device, theme, cardState, month, sel }
   =========================================================== */

/* 种子 67171：从 20 万个候选月里筛出的样例月，同时覆盖
   L1-L5 全部 5 个封面等级 · 全部 12 种天气状态 · 6 个情绪色系（每系 ≥3 天）
   · 5 种高光类型 · 1 个评估失败日与 1 个评估进行中日（C4）· 3 个未同步日（C5）
   · 10 条用户已编辑总结（C3 来源标识）。
   用最差情况检验配色区分度与降级态，而不是挑一组好看的数据。

   换种子的原因：文档 V1.1 给封面加了第二级寻址（池内变体 V1-V4，见 5.2）。
   原种子 3337 的 31 天只落到 10 个子池，且 <b>V4 一次都没出现</b> ——
   生成器的情绪分与亲密度都从同一个 base 派生，天然正相关，
   而 V4 恰好要求「亲密度显著高于情绪」。
   于是插画位编号永远只显示 V1-V3，美术看这份设计稿会以为只有三种取向。
   新种子覆盖 13 / 18 个可达子池且四个变体齐全。
   筛选时额外加了一条硬约束：不允许任何一天落进 (L1,V4)/(L5,V1)
   这两个算术上不可达的格子 —— 真出现了就说明变体函数写错了。 */
const MONTH = buildMonth(2026, 3, 67171);
const MONTH_FIRST_WD = 6;          // 2026-03-01 是周日 → 周一起算偏移 6
/* 3 月 14 日作为详情页选中日。该日评估值手工对齐下方 CHAT 的真实语气
   （约好周六见面、语气轻快），避免「尴尬 72 分」配一段开心对话的内容矛盾。*/
const DAY_SEL = Object.assign(MONTH[13], {
  emotionType:'期待', emotionScore:84, intimacyScore:88, overallScore:89,
  msgCount:186, funMoments:2,
  /* 沟通比按 statsPanel() 里那组互动统计实算，不手填：
     条数 102/84、字数 2106/1376、段数 7、回复间隔中位数 2.4 分。
     日详情会同屏显示这两处，数字对不上就是硬伤。 */
  ...balanceOf({ a:102, b:84, wa:2106, wb:1376, segA:4, segB:3, repA:2.1, repB:2.6, ctA:.68, ctB:.61 }),
  summary:'约好周六去那家新店，顺便聊了生日安排',
  srcEdited:false,        // 这一句是 AI 原始总结，C3 态显示「AI」标
  favorite:true, note:true, unsync:false, eval:true, status:'SUCCESS'
});
/** 任何手工覆写后都要重跑派生字段，否则封面等级与天气会和分数脱节 */
function rederive(d){
  d.rel = relScore(d.intimacyScore, d.emotionScore);
  d.level = coverLevel(d.rel);
  d.weather = dayWeather(d);
  d.highlight = isHighlight(d);
  d.hlType = highlightType(d);
  return d;
}
rederive(DAY_SEL);

/* 3 月 19 日作为 D6「这天的对话偏单向」样例（V1.1 把这屏从低置信度改成低沟通比）。
   这里的内容必须跟着改口径：低置信度的现实成因是「消息太少，AI 没把握」，
   低沟通比的成因是「消息不少，但一方明显更投入」—— 两者的总结文案、
   消息条数、互动统计全都不一样。沿用旧的 7 条消息会和「偏单向」自相矛盾：
   7 条消息根本谈不上单向，那是样本不足（另见 26 日）。
   54 条、她 41 我 13、字数 900/160，算出沟通比 34 → 触发雾。 */
const DAY_ONEWAY = rederive(Object.assign(MONTH[18], {
  emotionType:'平静', emotionScore:54, intimacyScore:46, overallScore:49,
  msgCount:54, funMoments:0,
  summary:'聊了不少，多数时候是一方在说',
  srcEdited:false, favorite:false, note:false,
  ...balanceOf({ a:41, b:13, wa:900, wb:160, segA:9, segB:2, repA:1.8, repB:9.0, ctA:.62, ctB:.16 })
}));
const EVALED = MONTH.filter(d => d.eval);
const MONTH_AVG = Math.round(EVALED.reduce((a, d) => a + d.overallScore, 0) / EVALED.length);
/* 月关系天气按「有评估日期的天气综合分平均值」映射，且不应用雾与雪（7.1）。
   这与平均总分是两个数，顶栏需要分别标注，否则用户会以为天气是总分直接换算的。 */
const MONTH_WX_AVG = Math.round(EVALED.reduce((a, d) => a + weatherScore(d), 0) / EVALED.length);
const MONTH_WX = scoreWeather(MONTH_WX_AVG);
/* 本月每天实际落到的 (等级,变体) 子池，供 H6 排产表标注命中天数。
   由真实渲染用的 MONTH 推出，不手填 —— 换了种子这张表会跟着变，
   否则规则页会和卡片墙对不上账。 */
const POOL_HITS = (() => {
  const m = new Map();
  for (const d of MONTH){
    if (!d.eval || d.unsync) continue;
    const k = `${d.level}-${coverVariant(d.intimacyScore, d.emotionScore)}`;
    m.set(k, (m.get(k) || 0) + 1);
  }
  return m;
})();

const SCREENS = {};
/* 注册一屏。必须校验必填字段，否则缺字段的屏会以 SCREENS['undefined'] 落库：
   登记成功、能被渲染、但 buildNav 读 s.title 时整页崩在启动阶段，
   而崩的位置离真正的错误（某个 reg 调用掉了首行）隔着两个文件。
   在这里当场抛错，报错信息直接指向出问题的那一屏。 */
function reg(s){
  for (const k of ['sid', 'title', 'group']){
    if (!s[k]) throw new Error(`reg() 缺少 ${k}：${s.sid || s.title || '(无法识别,检查 reg({ 后是否掉了首行)'}`);
  }
  if (SCREENS[s.sid]) throw new Error(`reg() 屏号重复：${s.sid}`);
  SCREENS[s.sid] = s;
  return s;
}

/* ---------- 复用片段 ---------- */
/* 月视图顶部。线框图是一行「◀ 2026年11月 ▶」加一行摘要文字。
   这里把两件事做实：
   1 切换器用图标按钮，中间可点（点年月返回月份选择页，B3 的规则），
     用虚下划线提示「这块是可点的」—— 没有提示用户不会知道
   2 本月天气不是一个表情，是这个月 31 天的结论。给它一个真正的位置：
     大号图标 + 天气名 + 算出它的那个均值，三件一起出现才能对上账 */
function monthBar(){
  const wx = WX[MONTH_WX];
  const hlN = MONTH.filter(d => d.highlight).length;
  const descending = S.monthDescending !== false;
  return h(`<div class="monthbar">
    <div class="mb-nav">
      ${periodNav({ label:'2026 年 3 月', sub:`${wxIcon(MONTH_WX)} ${wx.name} · 均分 ${MONTH_AVG} · 亲密度 ${Math.round(EVALED.reduce((a, d) => a + d.intimacyScore, 0) / EVALED.length)}`, upLink:true })}
      <button class="month-sort-toggle" type="button" title="当前${descending ? '倒序，点击切换为正序' : '正序，点击切换为倒序'}" aria-label="切换为${descending ? '正序' : '倒序'}">${ic(descending ? 'orderDown' : 'orderUp', { size:19 })}</button>
    </div>
    <div class="mb-body">
      <div class="mb-wx" title="本月关系天气 ${wx.name} · 天气综合分均值 ${MONTH_WX_AVG}">
        ${wxIcon(MONTH_WX, { size:22 })}
        <span class="mb-wxn">${wx.name}</span>
      </div>
      <div class="mb-stat">
        <div><i>已同步</i><b class="num">28</b></div>
        <div><i>已评估</i><b class="num">${EVALED.length}</b></div>
        <div><i>高光</i><b class="num">${hlN}</b></div>
        <div><i>待处理</i><b class="num">4</b></div>
      </div>
    </div>
    <span class="wspec abs">SliverAppBar</span>
  </div>`);
}
/* 卡片墙不按星期对齐（星期网格在情绪日历），这里给封面等级图例代替周标尺 */
function wallLegend(state){
  const names = { COVER:'封面', SUMMARY:'一句话总结' };
  const ramp = [1,2,3,4,5].map(lv => {
    const c = levelColor(lv);
    return `<i style="background:${c}" title="L${lv} · ${LEVEL_NOTE[lv]}"></i>`;
  }).join('');
  return h(`<div class="walllegend">
    <span class="wl-ramp">封面等级 <span class="ramp">${ramp}</span> L1→L5</span>
    ${/* 「按张」三个字是有信息量的：它告诉看图的人切换作用域是单张，
         不是整面墙。少了这两个字，这行字和三态时代长得一模一样。 */''}
    <span class="wl-state">默认态 <b>${names[state] || names.COVER}</b> · 轻点卡片<b>按张</b>切换</span>
  </div>`);
}
function wall(state, cover, opts = {}){
  const ordered = S.monthDescending === false ? MONTH : [...MONTH].reverse();
  return h(`<div class="wall">${ordered.map(d =>
      dayCard(d, state, { sel: opts.noSel ? false : d.day === DAY_SEL.day, cover,
        wk: opts.wk ? opts.wk.includes(d.day) : false })).join('')}</div>
    <span class="wspec" style="margin:8px 18px 0">GridView.builder · SliverGrid · crossAxisCount 2</span>`);
}

/* ---------- 评估卡（D1/D5/D6 复用） ---------- */
function evalCard(d, opts = {}){
  const wx = WX[d.weather];
  const fam = EMO_FAMILY[emoFamilyOf(d.emotionType)];
  return h(`<div class="card evalcard">
    <div class="ev-top">
      <div class="ring" style="--p:${d.overallScore}"><b class="num">${d.overallScore}</b><i>总分</i></div>
      <div class="ev-meta">
        <p class="ev-sum">${esc(d.summary)}</p>
        <div class="ev-tags">
          <span class="pill"><span class="dot" style="background:${emoColor(d.emotionType, d.emotionScore)}"></span>${d.emotionType}<b>${d.emotionScore}</b></span>
          <span class="pill">亲密度<b>${d.intimacyScore}</b></span>
          <span class="pill">${wxIcon(d.weather, { size: 14 })} ${wx.name}</span>
        </div>
      </div>
    </div>
    <div class="bars">
      <div class="bar-row"><span>情绪分</span><div class="bar-track"><div class="bar-fill" style="width:${d.emotionScore}%;background:${emoColor(d.emotionType, d.emotionScore)}"></div></div><span class="num">${d.emotionScore}</span></div>
      <div class="bar-row"><span>亲密度</span><div class="bar-track"><div class="bar-fill" style="width:${d.intimacyScore}%"></div></div><span class="num">${d.intimacyScore}</span></div>
      ${/* 沟通比的来源与上面两条不同：它由互动统计算出、不是 AI 输出，
            所以 AI 评估失败时这一条照样有值。
            界面上不标注「本地」—— 那是实现口径，对用户不构成信息：
            用户不关心算在哪，要知道的是「这个数算不算进综合分」，
            而下方的算式已经回答了 —— 综合关系分只由亲密度与情绪分构成，
            沟通比不在式子里，这比挂一个角标更能说明它的位置。
            缺失时按 6.4 显示「--」而不是 0：
            0 的意思是「完全单向」，缺失的意思是「消息太少，算不出来」。 */''}
      <div class="bar-row">
        <span>沟通比</span>
        <div class="bar-track">${d.balance == null ? '' : `<div class="bar-fill" style="width:${d.balance}%;background:var(--tertiary)"></div>`}</div>
        <span class="num">${d.balance == null ? '--' : d.balance}</span>
      </div>
    </div>
    <p class="hint">综合关系分 ${d.rel} = 亲密度 ${d.intimacyScore}×0.6 + 情绪分 ${d.emotionScore}×0.4 → 封面 <b>L${d.level}</b>（${LEVEL_NOTE[d.level]}）· 情绪归入${fam.name}</p>
    ${/* 6.4 末条：沟通比 < 40 时出提示行 + 一句原因说明。
          原因不能只说「偏单向」—— 那是结论的同义反复。取四个分项里最低的一项
          当原因，这也正是 DayBalance 把四个分项各自留存的用处。 */''}
    ${opts.oneWay ? `<div class="notice warn"><span class="ic">${wxIcon('FOG', { size: 15 })}</span><div><b>这天的对话偏单向</b>（沟通比 ${d.balance} < 40），日天气按规则显示为「雾」。封面与分数仍按评估结果展示。<br><em>${balanceReason(d)}</em></div></div>` : ''}
    <span class="wspec abs">Card · EvaluationPanel</span>
  </div>`);
}

/* ---------- 对话流 ---------- */
const CHAT = [
  ['她','今天公司楼下那家店终于开门了',  '20:12', 0],
  ['我','上次你说的那家？',               '20:13', 1],
  ['她','对！排了二十分钟',               '20:13', 0],
  ['她','不过真的好吃，下次带你去',       '20:14', 0],
  ['我','那必须去。周末？',               '20:16', 1],
  ['她','周六下午吧，我那天没事',         '20:18', 0],
  ['我','定了',                           '20:18', 1],
  ['她','顺便把生日那天的事也一起聊聊',   '21:02', 0]
];
/* 4.10：时间标在气泡<b>外</b>，不塞进气泡里。
   连续同一人的消息只在第一条带时间与头像，后面的归组——
   否则 8 条消息会变成 8 个时间戳，对话段的节奏反而看不见。 */
function chatFlow(){
  let out = `<div class="timesep num">2026-03-14 · 周六</div>`;
  let prev = null;
  CHAT.forEach(([who, text, t, me], i) => {
    if (i === 7){
      out += `<div class="timesep num">21:02 · 新对话段（间隔 &gt; 30 分钟）</div>`;
      prev = null;
    }
    out += textMsg(me, text, t, prev === me);
    prev = me;
  });
  return h(`<div class="msgs">${out}<span class="wspec" style="align-self:center">ListView · reverse</span></div>`);
}

/* ---------- 消息形态（4.10 / D1a / D1b） ----------
   日文件里非 TEXT 的 content 是微信 XML，原样上屏会把 CDN 地址、
   密钥和签名暴露出来。所以对话流只解析文档点名的字段，
   每种类型一个固定形态，解析失败走 unsupportedMsg。
   这些形态全部不可点击：日文件没有媒体字节，也没有可打开的
   本地文件、地图或支付页，做成可点的卡片是在承诺一个不存在的跳转。 */
function textMsg(me, text, t, grouped){
  return `<div class="msg${me ? ' me' : ''}${grouped ? ' grp' : ''}">
    ${grouped ? '' : `<span class="mt num">${t}</span>`}
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub">${esc(text)}</div>
  </div>`;
}
/** 引用回复：正文取 appmsg/title，引用条取 refermsg/displayname + 摘要。
    摘要是纯文本时截到 40 个码点；被引用内容本身是 XML 时不展示，
    能识别就写「[图片]」一类占位，识别不了写「[消息]」。 */
function quoteMsg(me, t, { who, quote, text }){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub quote">
      <span class="q-bar"><b>${esc(who)}</b><em>${esc(quote)}</em></span>
      <span class="q-tx">${esc(text)}</span>
    </div>
  </div>`;
}
/** 图片 / 视频共用斜线占位框：不加载媒体，只标类型与尺寸或时长。
    视频时长字段缺失时只写「视频」，不写 0:00 —— 0:00 会被读成
    「这条视频是 0 秒」，而缺失的意思是「不知道多长」。 */
function mediaMsg(me, t, { kind, label, meta }){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub media ${kind}">
      <span class="md-ph">${ic(kind === 'video' ? 'play' : 'image', { size:16 })}</span>
      <span class="md-lb">${esc(label)}${meta ? `<em class="num">${esc(meta)}</em>` : ''}</span>
    </div>
  </div>`;
}
/** 语音条：voicelength 是毫秒，四舍五入到秒再排成 m:ss。无转写。 */
function voiceMsg(me, t, dur){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub voice">
      ${ic('voice', { size:15 })}<b>语音</b><em class="num">${dur}</em>
    </div>
  </div>`;
}
/** 表情：固定大小的占位块。emoji 的 desc 是编码串，不解码、不展示。 */
function stickerMsg(me, t){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub sticker">${ic('sticker', { size:20 })}<b>表情</b></div>
  </div>`;
}
/** 卡片型消息：链接 / 文件 / 位置 / 转账 / 红包。
    结构统一为「主行 + 可选副行 + 类型标注」，差别只在取哪个字段。 */
function cardMsg(me, t, { ico, title, sub, kind }){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub mcard">
      <span class="mc-ic">${ic(ico, { size:16 })}</span>
      <span class="mc-tx"><b>${esc(title)}</b>${sub ? `<em>${esc(sub)}</em>` : ''}</span>
      <span class="mc-k">${esc(kind)}</span>
    </div>
  </div>`;
}
/** 通话与系统消息居中，不使用左右气泡：它们不属于任何一方。 */
function centerMsg(text){
  return `<div class="sysline">${esc(text)}</div>`;
}
/** 字段解析失败的兜底。绝不回退成 XML 原文。 */
function unsupportedMsg(me, t){
  return `<div class="msg${me ? ' me' : ''}">
    <span class="mt num">${t}</span>
    <div class="av">${me ? '我' : '她'}</div>
    <div class="bub unsupported">暂不支持展示这条消息</div>
  </div>`;
}

/* ---------- 互动统计 12 项 ---------- */
function statsPanel(){
  return h(`<div class="card">
    <h3 class="sec-ttl">互动统计 <b>12 项</b></h3>
    <div class="statgrid">
      <div class="statcell"><i>① 消息总条数</i><b class="num">186</b></div>
      <div class="statcell"><i>② 消息总字数</i><b class="num">3,482</b></div>
    </div>
    <div class="statgrid" style="grid-template-columns:1fr">
      <div class="statcell wide">
        <i>③④ 双方消息条数与占比</i>
        <div class="stack" style="margin-top:4px"><div class="a" style="flex:102">她 102 · 54.8%</div><div class="b" style="flex:84">我 84 · 45.2%</div></div>
      </div>
      <div class="statcell wide">
        <i>⑤⑥ 双方消息字数与占比</i>
        <div class="stack" style="margin-top:4px"><div class="a" style="flex:2106">她 2,106 · 60.5%</div><div class="b" style="flex:1376">我 1,376 · 39.5%</div></div>
      </div>
    </div>
    <div class="statgrid g3">
      <div class="statcell"><i>⑦ 平均每条字数</i><b class="num">18.7</b></div>
      <div class="statcell"><i>⑧ 她 平均</i><b class="num">20.6</b></div>
      <div class="statcell"><i>⑧ 我 平均</i><b class="num">16.4</b></div>
    </div>
    <div class="statcell wide">
      <i>⑨ 首次 / 最后消息时间</i>
      <div class="axis" style="margin-top:14px">
        <span class="cap num">09:24</span>
        <div class="line"><em>跨度 11 小时 54 分</em></div>
        <span class="cap num">21:18</span>
      </div>
    </div>
    <div class="statgrid g3">
      <div class="statcell"><i>⑩ 连续对话段</i><b class="num">7<em>段</em></b></div>
      <div class="statcell"><i>⑪ 最长连续</i><b class="num">48<em>条</em></b></div>
      <div class="statcell"><i>⑫ 回复间隔中位数</i><b class="num">2.4<em>分</em></b></div>
    </div>
    <p class="hint">相邻两条消息间隔超过 <b>30 分钟</b>视为新对话段。统计结果作为 AI 提示词输入的一部分。</p>
    <span class="wspec abs">Wrap · StatCell</span>
  </div>`);
}

/* ---------- 12 级天气判定表（H6 规则页 / 审计共用） ----------
   顺序即优先级：前一条命中即停止。 */
const WX_ORDER = [
  ['PENDING',       '1', '未同步 / 评估未完成 / 消息 0 条'],
  ['FOG',           '2', '沟通比 < 40'],
  ['SNOW',          '3', '消息 < 10 且情绪分 ≥ 50'],
  ['RAINBOW',       '4', '95-100'],
  ['SUNNY',         '5', '85-94'],
  ['PARTLY_CLOUDY', '6', '75-84'],
  ['CLOUDY',        '7', '65-74'],
  ['WINDY',         '8', '55-64'],
  ['LIGHT_RAIN',    '9', '45-54'],
  ['RAIN',         '10', '35-44'],
  ['HEAVY_RAIN',   '11', '25-34'],
  ['THUNDERSTORM', '12', '0-24']
];
