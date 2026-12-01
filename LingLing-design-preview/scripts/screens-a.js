/* ===========================================================
   A 组 · 启动与同步（10 屏）
   A1  配置加载      A2  密码门禁 · 输入   A3  密码门禁 · 锁定
   A4  加载超时      A5  待配置            A6  鉴权失败
   A7  同步中        A8  已取消            A9  同步失败
   A10 部分成功
   ---------------------------------------------------------------
   V1.1 在 A1 之后插入了<b>访问密码门禁</b>（A2 输入 / A3 锁定），
   原先的 A2-A8 整组后移一位，并新增 A9 同步失败、A10 部分成功。
   门禁屏有一条硬约束：<b>未通过前不得呈现任何聊天、评分或总结内容</b>，
   所以这两屏不能复用任何带数据的构件，连背景都不能透出卡片墙。

   A1-A6、A9 是「整页态」，没有底部导航（还没进应用）；
   A7、A8、A10 已经进了应用，带导航，同步不阻塞浏览。
   =========================================================== */

const G_A = '启动与同步';

/* ---------- 品牌标记 ----------
   线框图写「LOGO」。不做一个假 logo，但也不能留一个写着 LOGO 的方块 ——
   那是线框图的语言。这里做一个确定能交付的东西，真 logo 到位后只换这一个构件。

   应用名在 V1.1 定为 LingLing（提交 c9c26b3 统一了需求、方案、线框图与构建脚本）。
   字母标记取 LL 而不是单字：LingLing 是拉丁字名，强行取一个汉字首字
   会和名字本身对不上。两个相同字母的重复本身就是这个名字的特征。
   标记只呈现应用名，不带副标题：一句解释性的说明文案落在品牌标记上
   既占位置又没有信息量，应用名本身已经是入口处唯一需要的标识。 */
function brandMark(sz = 'lg'){
  return `<div class="brand ${sz}">
    <span class="bm-box">LL</span>
    <div class="bm-tx"><b>LingLing</b></div>
  </div>`;
}

reg({
  sid:'A1', title:'启动页 · 配置加载', nav:null, group:G_A, chrome:'bare',
  note:'冷启动第一屏。读 sync / ai / thresholds / coverPools / cardDefaultState / displayPreference 六组配置，超时上限 8 秒。骨架条按真实读取项逐条点亮，不是装饰性 loading。',
  build(){
    const items = ['sync 后端与同步','ai 评估服务','thresholds 高光阈值','coverPools 封面资源池','cardDefaultState 卡片默认态','displayPreference 显示偏好'];
    return `<div class="boot">
      ${brandMark()}
      <div class="boot-prog">
        <div class="bp-bar"><i style="width:68%"></i></div>
        <p class="bp-tx">读取配置中…<span class="num">4 / 6</span></p>
      </div>
      <ul class="bootlist">${items.map((t, i) => `<li class="${i < 4 ? 'done' : i === 4 ? 'run' : ''}">
        <span class="bl-ic">${i < 4 ? ic('check', { size:13 }) : i === 4 ? ic('hour', { size:13 }) : ''}</span>
        <code>${t}</code>
      </li>`).join('')}</ul>
      <p class="boot-foot">超时上限 <b class="num">8s</b> · 配置有效后进入密码门禁（A2）· 超时进入配置加载超时（A4）</p>
      <span class="wspec">FutureBuilder · ConfigLoader</span>
    </div>`;
  }
});

/* ---------- 密码门禁的遮蔽输入框 ----------
   文档只说「输入内容以圆点遮蔽」，没说密码是几位、是否纯数字 ——
   所以<b>不</b>做成固定格数的 PIN 宫格：那会凭空给密码加一条长度约束，
   而密码是后端持有、每次同步刷新的，长度不由客户端决定。
   一个普通的单行遮蔽输入框才是文档的口径。

   圆点用 <i> 画而不是打「●」字符：四套主题的字族不同，
   同一个字符在不同字族下大小与基线都会跳，而圆点是纯几何形状，
   没有理由交给字体去渲染。 */
function pwField(n, opts = {}){
  if (opts.off) return `<div class="input pw off" aria-disabled="true">
    <span class="pw-ph">输入已暂时停用</span>
  </div>`;
  return `<div class="input pw${opts.err ? ' err' : ''}">
    ${n ? `<span class="pw-dots">${'<i></i>'.repeat(n)}</span>` : `<span class="pw-ph">请输入访问密码</span>`}
    <span class="caret"></span>
  </div>`;
}

reg({
  sid:'A2', title:'密码门禁 · 输入访问密码', nav:null, group:G_A, chrome:'bare',
  note:'配置加载成功后、免输入有效期外必经。本地比对密码哈希，不发起网络请求，断网照常工作。校验通过后 10 分钟内重进直接放行；有效期按单调时钟计时，改设备系统时间不延长。硬约束：未通过前不展示任何聊天、评分或总结内容——所以这屏没有复用任何带数据的构件。',
  build(){
    return `<div class="gate">
      ${brandMark()}
      <div class="gate-body">
        <p class="gate-ask">请输入访问密码</p>
        ${/* 主态取「正在输入」：这是通过门禁的主路径，也是唯一能看见
             圆点遮蔽处理的状态。上一次输错的剩余次数会一直挂着，
             因为它是通往 A3 锁定的唯一预告 —— 用户只有看到「还可尝试 2 次」
             才知道再错两次会被锁 60 秒。 */''}
        ${pwField(6)}
        <p class="gate-err">${ic('warn', { size:12 })} 密码错误 · 还可尝试 <b class="num">2</b> 次</p>
        <button class="btn wide fill">进入</button>
      </div>
      ${/* 第二态单独摆出来：文档把「输入框为空时按钮置灰」和「密码错误后清空输入框」
           列为两条，但它们在界面上是<b>同一帧</b> —— 清空之后按钮必然是灰的。
           合成一帧说明比分两屏画更准确，也省掉一个重复的 sid。 */''}
      <div class="gate-alt">
        <span class="ga-lb">输错后回到空输入：按钮随之置灰</span>
        <div class="ga-row">
          ${pwField(0, { err:true })}
          <button class="btn fill" disabled>进入</button>
        </div>
      </div>
      <p class="boot-foot">密码正确进入<b>同步中</b>（A7）· 连续错 <b class="num">5</b> 次进入门禁锁定（A3）</p>
      <span class="wspec">TextField · obscureText</span>
    </div>`;
  }
});

reg({
  sid:'A3', title:'密码门禁 · 连续错误锁定', nav:null, group:G_A, chrome:'bare',
  note:'A2 连续输错 5 次后锁定 60 秒。锁定状态与错误次数存本地，重启应用后继续生效——这屏不是「关掉重开就能绕过」的前端提示。锁定结束后再次输错立即重新锁定 60 秒。页面同样不展示任何数据内容。',
  build(){
    const left = 38, total = 60;
    return `<div class="gate">
      ${brandMark()}
      <div class="gate-body">
        <p class="gate-ask locked">${ic('lock', { size:13 })} 密码错误次数过多</p>
        ${/* 倒计时是这屏唯一会动的东西，也是用户唯一能做的事（等）。
             做成大字号数字 + 递减条：只给一个数字读不出「还剩多久」的比例，
             只给一根条读不出确切秒数。条用 A1 的 .bp-bar —— 同一种
             「确定进度」语义就该是同一个构件，不另造一个。 */''}
        <div class="gate-count">
          <b class="num">${left}</b><em>秒后可重新输入</em>
        </div>
        <div class="bp-bar dep"><i style="width:${Math.round(left / total * 100)}%"></i></div>
        ${pwField(0, { off:true })}
        <button class="btn wide fill" disabled>进入</button>
      </div>
      <p class="boot-foot">倒计时结束后输入框恢复，回到<b>密码门禁</b>（A2）· 锁定期 <b class="num">60s</b></p>
      <span class="wspec">Timer.periodic · TextField enabled:false</span>
    </div>`;
  }
});

reg({
  sid:'A4', title:'配置加载超时 CONFIG_TIMEOUT', nav:null, group:G_A, chrome:'bare',
  note:'A1 超过 8 秒的分支。文案与按钮按线框图定稿；点「重新加载」重新计时，不走退避。',
  build(){
    return fullError({
      icon:'clock', tone:'warn',
      title:'配置加载超时',
      body:'配置加载超时，请检查应用配置文件后重新启动。',
      meta:[['已等待','8.0s'],['上限','8.0s']],
      actions:['重新加载','查看配置说明']
    });
  }
});

reg({
  sid:'A5', title:'待配置 PENDING_CONFIG', nav:null, group:G_A, chrome:'bare',
  note:'配置缺失或关键字段为空。配置由代码 / 配置文件维护，本屏不提供任何表单——只能重新加载与查看说明。这是刻意的：避免用户以为能在前端填后端地址。',
  build(){
    return fullError({
      icon:'slider', tone:'info',
      title:'未检测到有效配置',
      body:'请在应用配置文件中填写后端地址与鉴权信息，然后重新启动应用。本页不提供配置表单。',
      meta:[['缺失字段','sync.baseUrl'],['缺失字段','ai.apiKey']],
      actions:['重新加载配置','查看配置说明']
    });
  }
});

reg({
  sid:'A6', title:'鉴权失败 AUTH_FAILED', nav:null, group:G_A, chrome:'bare',
  note:'同步请求返回 401 / 403。Token 由配置文件维护，本屏操作限于重试同步与离线查看已同步内容。',
  build(){
    return fullError({
      icon:'lock', tone:'err',
      title:'鉴权失败',
      body:'配置文件中的 Token 已失效，请更新配置文件后重新启动应用。已同步到本地的内容仍可离线查看。',
      meta:[['响应码','401'],['已同步','27 天']],
      actions:['重试同步','离线查看已同步内容']
    });
  }
});

/* ---------- A7-A10 的同步面板 ----------
   五个阶段：manifest → 比对 → 拉取 → 统计 → 评估。
   线框图用 ✓ 与 ● 区分完成与进行中。这里把「进行中」做成真的在动的
   进度环，并把评估的并发 3 与上限 300 这两个硬约束写在面板里 ——
   它们直接决定了用户要等多久。 */
function syncPanel(){
  return `<div class="card syncpanel">
    <div class="sp-head">
      <div class="sp-ring" style="--p:40"><b class="num">12</b><em>/ 30</em></div>
      <div class="sp-tx">
        <b>同步中</b>
        <span>拉取已完成，正在 AI 评估</span>
        <em>并发 3 · 按日期倒序 · 单次上限 300 个日期</em>
      </div>
    </div>
    <ul class="stagelist">${SYNC_STAGES.map(([t, st]) => `<li class="${st}">
      <span class="sl-ic">${st === 'done' ? ic('check', { size:13 }) : ic('hour', { size:13 })}</span>
      <span class="sl-tx">${t}</span>
    </li>`).join('')}</ul>
    <button class="btn wide">取消同步</button>
    <p class="hint">取消后停止发起新请求、中断传输中的请求，<b>已完整落盘的日文件保留</b>；清空待执行评估队列，正在执行的单日评估保留至结束。</p>
    <span class="wspec abs">StreamBuilder · SyncState</span>
  </div>`;
}

reg({
  sid:'A7', title:'同步中 SYNCING', nav:'wall', group:G_A,
  note:'同步不阻塞浏览：已同步日期可正常点开，底部导航全部可用。当天为进行中日期，不进评估队列。',
  build(ctx){
    const done = MONTH.slice(0, 12);
    return appBar({ title:'时间墙', sub:'同步进行中 · 已同步内容可继续浏览', actions:['sync'], large:true })
      + `<div class="content">
        ${syncPanel()}
        <h3 class="sec-ttl">已同步 <b>${done.length}</b></h3>
        <div class="wall">${done.map(d => dayCard(d, ctx.cardState, { cover:ctx.cover })).join('')}</div>
        <p class="hint">同步期间卡片随评估完成逐张落定封面、天气与总结，不需要退出重进。</p>
      </div>`;
  }
});

reg({
  sid:'A8', title:'同步已取消 CANCELLED', nav:'wall', group:G_A,
  note:'已同步与未同步日卡片并存。「继续同步」从未完成日期断点续传，不重新拉取已落盘日期。',
  build(ctx){
    const mix = MONTH.slice(0, 12).concat(MONTH.slice(12, 16).map(d => Object.assign({}, d, { unsync:true, eval:false, status:'NOT_SYNCED' })));
    return appBar({ title:'时间墙', sub:'2026 年 3 月', actions:['sync'], large:true })
      + `<div class="content">
        ${statusBar2({ tone:'warn', icon:'cancel', title:'同步已取消',
          desc:'已同步 12 天，剩余 18 天未同步', action:{ label:'继续同步', fill:true } })}
        <div class="sumrow">
          <div><i>已同步</i><b class="num">12<em>天</em></b></div>
          <div><i>未同步</i><b class="num">18<em>天</em></b></div>
          <div><i>已评估</i><b class="num">9<em>天</em></b></div>
        </div>
        <div class="wall">${mix.map(d => dayCard(d, ctx.cardState, { cover:ctx.cover })).join('')}</div>
        <p class="hint">未同步日点右下角进入日详情，可在那里「同步这一天」（D7b）。</p>
      </div>`;
  }
});

reg({
  sid:'A9', title:'同步失败 FAILED', nav:null, group:G_A, chrome:'bare',
  note:'整页失败态。四类失败原因（网络不可用 / 请求超时 / 服务端错误 / 重试次数耗尽）+ 最近一次成功同步时间。',
  build(){
    return fullError({
      icon:'warn', tone:'err',
      title:'同步失败',
      body:'请求超时。已同步到本地的内容不受影响，可离线查看。',
      meta:[['失败原因','请求超时'],['上次成功','11-12 23:00'],['已重试','3 / 3']],
      actions:['重试同步','离线查看已同步内容']
    });
  }
});

reg({
  sid:'A10', title:'部分成功 PARTIAL_SUCCESS', nav:'wall', group:G_A,
  note:'向用户暴露失败日期列表，重试粒度同时支持单日与批量。本屏与设置页 H7 使用同一个 failedList 组件——原型里也是同一个函数，不是两份相似代码。',
  build(){
    return appBar({ title:'同步结果', sub:'成功 27 天 · 失败 3 天', lead:'back', large:true })
      + `<div class="content">
        ${statusBar2({ tone:'warn', icon:'warn', title:'部分日期同步失败',
          desc:'成功的日期已可正常浏览，失败日期可单独或批量重试' })}
        <h3 class="sec-ttl">失败日期 <b>${FAILED_DATES.length}</b></h3>
        ${failedList({ lastTry:'11-13 23:00' })}
        <button class="btn wide">继续浏览</button>
      </div>`;
  }
});
