/* ===========================================================
   D 组 · 日详情（12 屏）
   D1 对话流 · D1a / D1b 消息形态 · D2 统计展开
   D3 评估中 · D4 评估失败 · D5 待重评 · D6 单向对话
   D7a 当日无消息 · D7b 该日未同步 · D8 当天进行中 · D9 聊天记录不可见
   ---------------------------------------------------------------
   骨架一致：状态条 → 评估区 → 统计折叠 → 对话流 → 只读亮点。
   差别全在「评估区拿不到数据时怎么表现」和「对话流里每条消息长什么样」。
   所以这里只写一个 dayDetail()，各屏传不同的参数 ——
   这样差异一目了然，也不会出现某一屏漏掉某个区块的情况。
   D1a、D1b 不是另一个页面，是 D1 对话流遇到对应消息类型时的形态。
   =========================================================== */

const G_D = '日详情';

/* D1 右上 ⋯ 菜单的内容（文档列了 5 项） */
const D_MENU = [
  { icon:'refresh', label:'重新评估',   sub:'入口仅在日详情提供' },
  { icon:'star4',   label:'标记为高光', sub:'手动高光类型固定为综合高光' },
  { icon:'edit',    label:'编辑总结',   sub:'上限 120 字', go:true },
  { icon:'note',    label:'编辑备注',   sub:'上限 200 字', go:true },
  { icon:'mark',    label:'收藏这一天', sub:'写入 DayCardUserData.favorite' }
];

/** 互动统计折叠头。D1 收起、D2 展开，其余屏可展开（与 AI 评估相互独立）。
    副标题只说用户用得上的两件事：不经 AI（数据去向）、即时可见（不必等评估）。
    不写「本地计算」—— 算在哪是实现口径，对用户不构成信息。 */
function statsFold(open, note){
  return `<button class="foldhead${open ? ' on' : ''}">
    <span class="fh-ic">${ic(open ? 'chevD' : 'chevR', { size:15 })}</span>
    <span class="fh-tx"><b>互动统计</b><em>${note || '12 项 · 不经 AI · 即时可见'}</em></span>
    <span class="fh-n num">12</span>
    <span class="wspec abs">ExpansionTile</span>
  </button>`;
}

/** 亮点 / 有趣内容：只读，不可编辑（文档明确） */
function readonlyTags(){
  return `<div class="card">
    <h3 class="sec-ttl">亮点 <b>2</b><span class="ro">只读</span></h3>
    <div class="chips"><span class="chip soft">一起确定了旅行日期</span><span class="chip soft">她主动提了生日安排</span></div>
    <h3 class="sec-ttl" style="margin-top:9px">有趣内容 <b>2</b><span class="ro">只读</span></h3>
    <div class="chips"><span class="chip soft">互相吐槽表情包</span><span class="chip soft">给猫起了三个名字</span></div>
    <p class="hint">亮点与有趣内容由 AI 生成，<b>不可编辑</b>。有趣内容 ≥ 2 条是「有趣对话」高光的触发条件之一。</p>
  </div>`;
}

/** 九屏共用骨架 */
function dayDetail(ctx, o){
  const chat = o.chat === undefined ? chatFlow() : o.chat;
  return appBar({ title:o.title, sub:o.sub, lead:'back', actions:o.actions || ['mark','more'], large:true })
    + `<div class="content">
      ${o.status || ''}
      ${o.evalArea || ''}
      ${o.stats === false ? '' : statsFold(!!o.statsOpen, o.statsNote)}
      ${o.statsOpen ? statsPanel() : ''}
      ${o.body || ''}
      ${chat ? `<details class="chatfold" open><summary class="sec-ttl">${ic('chevD', { size:15 })} 对话流 <b>${o.msgN}</b></summary>${chat}</details>` : ''}
      ${o.noteText ? `<div class="card"><h3 class="sec-ttl">备注<span class="ro">只读</span></h3><p class="readonly">${esc(o.noteText)}</p></div>` : ''}
      ${o.tags === false ? '' : readonlyTags()}
      ${o.foot || ''}
    </div>`;
}

reg({
  sid:'D1', title:'日详情 · 对话流 SUCCESS', nav:'wall', group:G_D, detail:true,
  note:'核心屏。对话流标题显示消息条数，默认展开，点击标题可反复折叠消息列表；备注、统计、亮点不随它折叠。右上 ⋯ 是五项操作的唯一入口。非文本消息的形态见 D1a、D1b。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 14 日', sub:'周六 · 186 条消息 · 已评估', msgN:186,
      evalArea:evalCard(DAY_SEL),
      noteText:'周末一起去看看那家店，记得提前预约。'
    });
  },
  overlay(ctx){
    if (ctx.enteredDayDetail) return '';
    /* ⋯ 菜单画出来，否则「五项操作的唯一入口」只是一句注释。
       宽屏锚在 AppBar 最后一个图标按钮（就是那个 ⋯）下方 ——
       这是桌面与平板上「从哪点开的，就从哪展开」的基本预期。 */
    return sheet(ctx, { anchor:'.appbar .iconbtn:last-of-type', place:'below-end',
      title:'3 月 14 日 · 操作', rows:D_MENU });
  }
});

/* ---------- D1a / D1b：消息形态 ----------
   两屏各覆盖一半类型，合起来是 4.10 的整张表。
   样例取自真实导出的日文件（2026-11-11），不是编的：
   引用回复、1080×1440 的图、7 秒语音、48 秒视频、
   世博源的链接、13.7 KB 的表格、待收款的转账、17 分钟的视频通话、
   一条撤回。金额、时长、尺寸都按文档的换算规则从字段算出来，
   所以这屏同时是换算规则的验收样例。 */
reg({
  sid:'D1a', title:'日详情 · 消息形态：引用、图片、语音、视频、表情', nav:'wall', group:G_D, detail:true,
  note:'D1 对话流内遇到这些类型时的形态，不是另一个页面。全部不可点击：日文件没有媒体字节。引用正文取 appmsg/title，被引用文本完整展示并自然换行；语音时长由 voicelength 毫秒四舍五入到秒，视频时长直接用 playlength 秒。',
  build(ctx){
    const quote = '你的朋友圈很有趣，大家都在认真记录生活。上周分享的那段旅行照片和路线我都看完了，也想和你一起去走走。';
    return dayDetail(ctx, {
      title:'11 月 11 日', sub:'周三 · 消息形态 · 上',
      evalArea:'', stats:false, tags:false,
      chat:`<div class="msgs">
        <div class="timesep num">2026-11-11 · 周三</div>
        ${quoteMsg(1, '09:26', { who:'李安娜', quote, text:'哈哈哈，职业风也是一种独特风格' })}
        ${mediaMsg(0, '09:31', { kind:'image', label:'图片', meta:'1080 × 1440' })}
        ${voiceMsg(1, '09:33', '0:07')}
        ${mediaMsg(0, '09:40', { kind:'video', label:'视频', meta:'▶ 0:48' })}
        ${stickerMsg(1, '09:41')}
        <p class="hint">文本引用完整展示；被引用内容是图片、语音、视频、表情、文件时改写为「[图片]」一类占位，不展示其中的 XML。表情的 desc 是编码串，不解码。字段缺失的视频只标「视频」，不标 0:00。</p>
      </div>`
    });
  }
});

reg({
  sid:'D1b', title:'日详情 · 消息形态：链接、文件、位置、转账、红包、通话、系统', nav:'wall', group:G_D, detail:true,
  note:'D1 对话流内遇到这些类型时的形态。卡片与居中行都不可点击，不打开链接、文件、地图或支付页。转账状态只看 paysubtype：1 待收款、3 已收款、4 已退还；红包不展示金额；通话与系统消息居中，不属于任何一方。',
  build(ctx){
    return dayDetail(ctx, {
      title:'11 月 11 日', sub:'周三 · 消息形态 · 下',
      evalArea:'', stats:false, tags:false,
      chat:`<div class="msgs">
        <div class="timesep num">2026-11-11 · 周三</div>
        ${cardMsg(0, '10:02', { ico:'link', title:'世博源', sub:'世博大道1368号', kind:'链接' })}
        ${cardMsg(1, '10:16', { ico:'file', title:'尽职调查问题清单.xlsx', sub:'13.7 KB', kind:'文件' })}
        ${cardMsg(0, '11:05', { ico:'pin', title:'晶晨半导体', sub:'上海市浦东新区康桥镇康桥绿洲E5栋', kind:'位置' })}
        ${cardMsg(1, '14:20', { ico:'pay', title:'￥520.00', sub:'待收款', kind:'转账' })}
        ${cardMsg(0, '18:02', { ico:'packet', title:'微信红包', kind:'红包' })}
        ${centerMsg('20:19 · 视频通话 · 通话时长 17:09')}
        ${centerMsg('「玲玲」撤回了一条消息')}
        ${unsupportedMsg(1, '21:04')}
        <div class="card flat">
          <h3 class="sec-ttl">取数与禁区</h3>
          <dl class="cmp">
            <div><dt>链接</dt><dd>标题与摘要取 appmsg/title、des，<b>不显示网址</b>。标题为「当前版本不支持展示该内容，请升级至最新版本。」时整卡改为「链接 · 当前无法展示内容」</dd></div>
            <div><dt>文件</dt><dd>大小由 totallen 字节换算，KB 及以上保留 1 位小数</dd></div>
            <div><dt>转账</dt><dd>金额用 feedesc，缺失时显示「微信转账」，不从 des 里截</dd></div>
            <div><dt>红包</dt><dd>只显示「微信红包」，不从任何字段推断金额</dd></div>
            <div><dt>解析失败</dt><dd>显示「暂不支持展示这条消息」，<b>不回退为 XML 原文</b></dd></div>
          </dl>
        </div>
      </div>`
    });
  }
});

reg({
  sid:'D2', title:'日详情 · 互动统计展开', nav:'wall', group:G_D, detail:true,
  note:'12 项按固定顺序图形化：占比用双色堆叠条、时间用时间轴、其余数值卡片。相邻消息间隔超过 30 分钟视为新对话段。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 14 日', sub:'互动统计 · 不经 AI', msgN:186,
      evalArea:`<div class="legend"><span class="a"><i></i>她</span><span class="b"><i></i>我</span></div>`,
      statsOpen:true, chat:null, tags:false,
      foot:`<p class="hint">统计结果同时作为 AI 提示词输入的一部分。评估失败时统计仍然可用——两者相互独立。</p>`
    });
  }
});

reg({
  sid:'D3', title:'日详情 · 评估中 RUNNING', nav:'wall', group:G_D, detail:true,
  note:'首次评估或点击重新评估后。评估结果区是骨架占位，对话流与统计正常——统计是本地算的，不等 AI。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 15 日', sub:'周日 · 64 条消息 · 评估中', msgN:64,
      actions:['mark','more'],
      status:statusBar2({ tone:'run', icon:'hour', title:'评估中…', desc:'队列并发 3，按日期倒序，预计 20 秒内完成' }),
      evalArea:`<div class="card">
        <h3 class="sec-ttl">评估结果</h3>
        <div class="skel">
          <i class="tall"></i><i class="w7"></i><i class="w5"></i><i class="w4"></i>
        </div>
        <p class="hint">天气、情绪、总分、亲密度、封面等级与一句话总结会在评估完成时<b>一次性落定</b>，不逐项出现。</p>
        <span class="wspec abs">Shimmer · Skeleton</span>
      </div>`,
      statsNote:'与 AI 评估相互独立 · 现在就能看',
      tags:false
    });
  }
});

reg({
  sid:'D4', title:'日详情 · 评估失败 FAILED', nav:'wall', group:G_D, detail:true,
  note:'AI 调用失败或 JSON 解析失败。已有评估数据保留不被清空，同步与对话流继续可用。无评估也允许编辑总结。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 16 日', sub:'周一 · 48 条消息 · 评估失败', msgN:48,
      status:statusBar2({ tone:'err', icon:'warn', title:'评估失败',
        desc:'AI 返回内容解析失败', action:{ label:'重试评估', fill:true } }),
      evalArea:`<div class="card">
        <h3 class="sec-ttl">评估结果</h3>
        ${emptyState({ kind:'none', title:'本次没有评估结果', desc:'已有的历史评估数据不会被清空。对话流与互动统计不受影响，可以继续浏览。' })}
        <p class="hint">卡片墙上该日的总结状态显示「总结生成失败」。你仍可手动写一句话总结（无评估的日期也允许编辑）。</p>
      </div>`,
      tags:false,
      foot:`<div class="btn-row"><button class="btn">写一句话总结</button><button class="btn">添加备注</button></div>`
    });
  }
});

reg({
  sid:'D5', title:'日详情 · 待重评 STALE', nav:'wall', group:G_D, detail:true,
  note:'聊天文件变更后进入。评估缓存键 = 日期 + 文件哈希 + 提示词版本号。STALE 期间沿用上次成功评估的分数、天气、封面与情绪参与各处计算，卡片角标显示「待重评」。',
  build(ctx){
    const d = MONTH[9];
    return dayDetail(ctx, {
      title:'3 月 10 日', sub:'周二 · 92 条消息 · 待重评', msgN:92,
      status:statusBar2({ tone:'warn', icon:'refresh', title:'待重评',
        desc:'聊天文件已更新，当前评估基于旧版本', sub:'promptVersion v1 → 当前 v2',
        action:{ label:'重新评估', fill:true } }),
      evalArea:evalCard(d) + `<p class="hint stale">以上为上次成功评估的结果（evalVersion 3）。重新评估会覆盖 AI 原始结果并把 evalVersion 加 1；用户改过的总结不会被覆盖。</p>`,
      tags:false,
      foot:`<div class="card flat">
        <h3 class="sec-ttl">提示词版本策略</h3>
        <p class="hint">新版本只对其生效后<b>新同步</b>的日期生效。历史日期保留原结果与原 promptVersion，手动点「重新评估」时才使用当前版本——不会在后台悄悄改写历史。</p>
      </div>`
    });
  }
});

reg({
  sid:'D6', title:'日详情 · 单向对话提示', nav:'wall', group:G_D, detail:true,
  note:'沟通比 < 40 时。日天气强制映射为雾（优先级 2，高于综合分区间）。封面与分数仍按评估结果展示——不否定数据，只说明这天的对话偏单向。沟通比由互动统计算出、不是 AI 输出，因此单独一行；但界面上不标注「本地」——那是实现口径，用户要的是「这个数怎么来的」，由下方算式回答。',
  build(ctx){
    const d = DAY_ONEWAY;
    const p = d.balanceParts, s = d.balanceStats;
    return dayDetail(ctx, {
      title:'3 月 19 日', sub:`周四 · 54 条消息 · 沟通比 ${d.balance}`, msgN:54,
      evalArea:evalCard(d, { oneWay:true }),
      /* 对话样例必须<b>自己就能看出单向</b>：她连说四句、我一句「嗯」，
         才对得上「沟通比 34」。原先这屏是低置信度，样例是 3 条单字消息——
         那是样本不足（26 日那种），7 条消息根本谈不上单向。 */
      chat:`<div class="msgs">
        <div class="timesep num">2026-03-19 · 周四</div>
        ${textMsg(0, '昨天那个会开到九点多', '08:41', false)}
        ${textMsg(0, '本来以为两小时就能结束', '08:41', true)}
        ${textMsg(0, '结果又临时加了一轮评审', '08:43', true)}
        ${textMsg(1, '嗯', '12:20', false)}
        ${textMsg(0, '今天应该能早点走', '19:55', false)}
      </div>`,
      tags:false,
      /* 四个分项逐条列出，并把算分用的双方实际数值摆在旁边。
         只给一个「沟通比 34」是不可追溯的结论；列到分项和原始数值，
         用户才能自己判断这个分数是否成立。 */
      foot:`<div class="card flat">
        <h3 class="sec-ttl">沟通比分项 <b>4 项</b></h3>
        <div class="balparts">
          ${[['effort', `她 ${s.a} 条 / 我 ${s.b} 条 · 字数 ${s.wa.toLocaleString()} / ${s.wb}`],
             ['initiation', `发起对话段 ${s.segA} / ${s.segB}`],
             ['response', `回复间隔中位数 ${s.repA} 分 / ${s.repB} 分`],
             ['continuation', `被接话率 ${Math.round(s.ctA * 100)}% / ${Math.round(s.ctB * 100)}%`]
            ].map(([k, detail]) => `<div class="bp-row${p[k] === Math.min(...Object.values(p)) ? ' low' : ''}">
              <span class="bp-nm">${BAL_NAME[k].name}<em>×${BAL_W[k].toFixed(2)}</em></span>
              <div class="bar-track"><div class="bar-fill" style="width:${p[k]}%"></div></div>
              <b class="num">${p[k]}</b>
              <span class="bp-dt">${detail}</span>
            </div>`).join('')}
        </div>
        <p class="hint">沟通比 = Σ(分项权重 × 对等度) ÷ Σ(权重) = <b class="num">${d.balance}</b>，低于 40 故天气判定为雾。对等度 = 2 × min(甲,乙) ÷ (甲+乙) × 100，只看双方是否对等，<b>不看消息多少</b>——少量但来回对等的一天同样得高分。</p>
      </div>`
    });
  }
});

reg({
  sid:'D7a', title:'日详情 · 当日无消息', nav:'wall', group:G_D, detail:true,
  note:'该日期已同步，文件内消息为空。已保存的非空备注仍以只读区展示，可继续编辑。',
  build(ctx){
    return appBar({ title:'3 月 20 日', sub:'周五 · 已同步 · 无消息', lead:'back', actions:['more'], large:true })
      + `<div class="content">
        ${emptyState({
          kind:'done',
          title:'这天没有聊天记录',
          desc:'该日期已同步，文件内消息为空。可以手写一句话总结或添加备注，这天仍然会出现在卡片墙上。',
          actions:['写一句话总结','添加备注']
        })}
        <div class="card"><h3 class="sec-ttl">备注<span class="ro">只读</span></h3><p class="readonly">这天一起散步，记下路边新开的店。</p></div>
        <div class="card flat">
          <h3 class="sec-ttl">与「未同步」的区别</h3>
          <dl class="cmp">
            <div><dt>当日无消息</dt><dd>已同步、文件为空 → 可写总结与备注，<b>没有</b>同步按钮</dd></div>
            <div><dt>该日未同步</dt><dd>服务端有、本地没有 → 提供「同步这一天」</dd></div>
          </dl>
        </div>
      </div>`;
  }
});

reg({
  sid:'D7b', title:'日详情 · 该日未同步', nav:'wall', group:G_D, detail:true,
  note:'该日期在服务端存在，本地尚未拉取。单日重试同步与 A10 的单日重试使用同一服务能力。同步后有消息去 D1，为空去 D7a，失败停留本屏。',
  build(ctx){
    return appBar({ title:'3 月 14 日', sub:'周六 · 未同步', lead:'back', actions:['more'], large:true })
      + `<div class="content">
        ${emptyState({
          kind:'unsync',
          title:'这天还没有同步',
          desc:'该日期在服务端存在，本地尚未拉取。可以只拉取这一天，不必重跑整次同步。',
          actions:['同步这一天','写一句话总结']
        })}
        <div class="card flat">
          <h3 class="sec-ttl">同步后的三种结果</h3>
          <dl class="cmp">
            <div><dt>有消息</dt><dd>落定对话流与统计 → 进入评估队列 → 日详情</dd></div>
            <div><dt>文件为空</dt><dd>转为「当日无消息」空状态</dd></div>
            <div><dt>同步失败</dt><dd>停留本屏并提示失败原因，可再次重试</dd></div>
          </dl>
          <p class="hint">与同步结果页（A10）的单日「重试」是同一个服务能力，保证两处行为一致。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'D8', title:'日详情 · 当天进行中', nav:'wall', group:G_D, detail:true,
  note:'按后端时区计算的当天。评估在次日生成，所以分数显示「--」而不是 0——0 是一个有效分数，不能用来表示「还没有」。进行中日期不计入年/月均分、周期天气与趋势曲线。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 17 日', sub:'周二 · 进行中 · 42 条消息', msgN:42,
      actions:['mark','more'],
      status:statusBar2({ tone:'info', icon:'clock', title:'今天还在进行中',
        desc:'评估在次日生成，今天先看聊天与统计' }),
      evalArea:`<div class="card">
        <h3 class="sec-ttl">评估结果</h3>
        <div class="statgrid">
          <div class="statcell"><i>天气</i><b style="font-size:13px">${wxIcon('PENDING', { size:15 })} 待评估</b></div>
          <div class="statcell"><i>情绪</i><b style="font-size:13px">待评估</b></div>
          <div class="statcell"><i>总分</i><b class="num pend">--</b></div>
          <div class="statcell"><i>亲密度</i><b class="num pend">--</b></div>
        </div>
        <p class="hint">分数用 <code>--</code> 而不是 0 —— 0 是一个有效分数。封面为默认占位封面，天气按优先级 1 显示待评估。</p>
      </div>`,
      statsNote:'按当前已同步消息实时计算 · 42 条 · 1,860 字',
      chat:`<div class="msgs">
        <div class="timesep num">2026-03-17 · 周二 · 进行中</div>
        ${textMsg(0, '午饭吃什么', '11:48', false)}
        ${textMsg(1, '楼下那家吧', '11:50', false)}
        ${textMsg(0, '行，我十二点下来', '11:51', false)}
      </div>`,
      tags:false,
      foot:`<div class="btn-row"><button class="btn">写一句话总结</button><button class="btn">添加备注</button></div>
        <div class="card flat">
          <h3 class="sec-ttl">跨入次日后</h3>
          <p class="hint">进入评估队列 → 封面、天气、情绪、总结一次性落定 → 达标则生成高光。日期归属以<b>后端切分日文件的时区</b>为权威，设备时区变化不改变归属与统计结果。</p>
        </div>`
    });
  }
});

reg({
  sid:'D9', title:'日详情 · 聊天记录不可见', nav:'wall', group:G_D, detail:true,
  note:'12.4 设为不可见后的日详情。隐藏消息、亮点、有趣内容、一句话总结与备注正文。保留日期、天气、情绪、分数与互动统计；右上菜单只剩重新评估与收藏。',
  build(ctx){
    return dayDetail(ctx, {
      title:'3 月 14 日', sub:'周六 · 186 条消息 · 内容已隐藏',
      actions:['mark','more'], msgN:0,
      evalArea:evalCard(DAY_SEL),
      chat:'', tags:false,
      body:`<div class="notice">
        <span class="ic">${ic('lock', { size:15 })}</span>
        <div><b>聊天记录当前设为不可见</b>，可在设置中更改。消息、亮点、有趣内容、一句话总结与备注已隐藏；日期、天气、情绪、分数与互动统计照常展示。</div>
      </div>`
    });
  },
  overlay(ctx){
    /* 不可见时菜单只剩两项。重新评估保留：评估结果写入后仍按隐藏规则呈现，
       入口本身不泄露内容。 */
    return sheet(ctx, { anchor:'.appbar .iconbtn:last-of-type', place:'below-end',
      title:'3 月 14 日 · 操作',
      sub:'内容不可见 · 编辑总结与备注已隐藏',
      rows:[
        { icon:'refresh', label:'重新评估', sub:'结果写入后仍按隐藏规则呈现' },
        { icon:'mark',    label:'收藏这一天', sub:'写入 DayCardUserData.favorite' }
      ] });
  }
});
