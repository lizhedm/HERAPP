/* ===========================================================
   C 组 · 日卡片（10 屏）
   C1 封面态 · C2 一句话总结态 · C3 评估缺失降级 · C4 未同步日
   C5 长按动作面板 · C6 编辑总结 · C7 编辑备注 · C8 当日无消息
   C9 聊天记录不可见（总结态显示「内容已隐藏」，长按只剩收藏）
   C10 当天卡片（今天进行中，仅收藏与备注可用）
   ---------------------------------------------------------------
   V1.1 把卡片从<b>三态</b>改成<b>两态</b>：封面态 ⇄ 一句话总结态，
   原先居中的「日期数字态」整个取消了。这不只是少一屏 ——
   日期数字态原本承担「把日期做大、方便定位」的功能，取消后
   日期的唯一落点是封面态左下那条信息条，所以那条信息条的
   可读性从锦上添花变成了<b>必须保证</b>（见 C1 注释）。

   另两处容易当成改名而漏掉的实质变化：
   · 切换作用域是<b>按张独立</b>的：点一张只改这张，同屏可以同时
     存在封面态与总结态，界面不提供「全部切换」入口。所以 C1/C2
     不能再画成「整屏同一个态」—— 那是三态时代的画法。
   · 总结上限从 50 字提到 <b>120 字</b>，且要求「卡片内完整展示不截断」。
     120 字是卡片版式的硬约束而不是文案建议，见 C2 的实测注释。

   C1-C4、C8 是同一面卡片墙的几种状态，共用 cardStateScreen()。
   =========================================================== */

const G_C = '日卡片';

/** C1-C4 / C8 共用：卡片墙 + 一条说明当前状态的规则条 */
function cardStateScreen(ctx, { state, days, rule, legend, mix }){
  return monthBar()
    + `<div class="cardrule">
      <div class="cr-tx">${rule}</div>
      ${legend || ''}
      <span class="wspec abs">—</span>
    </div>`
    + `<div class="content flush tight">
      ${/* mix 用来做「同屏两种态」：V1.1 的切换是按张独立的，
           所以这一面墙本来就该是混合的。传 { 下标: 态 } 覆盖个别卡片，
           不传就整面同一个态（降级态、未同步态那几屏需要整面一致）。 */''}
      <div class="wall">${days.map((d, i) =>
        dayCard(d, (mix && mix[i]) || state, { cover:ctx.cover })).join('')}</div>
      <span class="wspec" style="margin:8px 18px 0">GridView.builder · crossAxisCount 2</span>
    </div>`;
}

reg({
  sid:'C1', title:'日卡片 · 封面态（默认态）', nav:'wall', group:G_C, cardState:'COVER',
  note:'默认态。封面铺满，左下一条信息条承载日期 + 天气图标 + 天气分数（压在半透明暗衬上保证插画上的可读性），标记角标移到右上，右下独立箭头进详情。进入月视图时按显示偏好 H3 的默认卡片状态初始化全部卡片。同屏第 3 张是总结态——V1.1 的切换按张独立，同屏混合是常态而非异常。',
  build(ctx){
    return cardStateScreen(ctx, {
      state:'COVER', days:MONTH.slice(0, 10),
      /* 第 3 张留成总结态：文档在 C1 的关键元素里写明「同屏第 3 张为总结态，
         示意两态按张独立切换」。这一条画不画出来，差别是开发会不会
         误实现成「切换 = 整面墙一起换」。 */
      mix:{ 2:'SUMMARY' },
      rule:'封面综合关系分 ＝ 亲密度 × 0.6 ＋ 情绪分 × 0.4 → L1 0-20 · L2 21-40 · L3 41-60 · L4 61-80 · L5 81-100',
      legend:`<div class="cr-ramp">${[1,2,3,4,5].map(lv => {
        const c = levelColor(lv);
        return `<span><i style="background:${c}"></i>L${lv}</span>`;
      }).join('')}</div>`
    });
  }
});

reg({
  sid:'C2', title:'日卡片 · 一句话总结态', nav:'wall', group:G_C, cardState:'SUMMARY',
  note:'C1 点击主体后，仅该张卡片翻到这一面。总结占主体，顶行日期+天气+情绪，右上角来源标识：用户改过「已编辑」，未改「AI」——这条标识是文档硬要求，不是装饰。上限 120 字要求在卡片内完整展示不截断，这里放了一张实打实 120 字的样例去压版式。',
  build(ctx){
    /* 文档给的 120 字不是文案建议，而是<b>卡片版式的硬约束</b>：
       「卡片宽 179pt、可用高 193pt，13pt 字号下可排 10 行每行约 12 字」。
       所以这屏必须摆一张真的 120 字卡片 —— 样例总结只有 11-16 字，
       拿它们验「不截断」等于什么都没验：短文本永远不会溢出。
       这张卡片是 __sum 探针的测量对象，见下面的长度断言。 */
    const long120 = '今天从下午一直聊到深夜，先是复盘了上周那场不太愉快的争执，各自讲了当时真实的想法，'
                  + '后来话题转到明年春天想一起去的那趟旅行，从路线聊到预算，最后还顺手把生日那天的安排也定了下来'
                  + '，临睡前各自躺着又补了几句，是很久没有过的那种把话说透了的踏实一天';
    /* 断言长度正好是上限。第一版我手写了两段中文就标成「120 字」，
       实际只有 87 字 —— 中文字数靠眼睛数必然数错，而少 33 字的样例
       压不到版式边界，那张卡会轻松装下，于是「不截断」被验成了通过。
       这行断言的作用是：以后谁改了文案，长度一旦偏离就当场报错，
       而不是让一张不足字数的卡片继续冒充上限样例。 */
    if (long120.length !== 120)
      throw new Error(`C2 上限样例应为 120 字，实为 ${long120.length} 字`);
    const days = MONTH.slice(0, 10).map((d, i) =>
      i === 0 ? Object.assign({}, d, { summary:long120, srcEdited:false }) : d);
    return cardStateScreen(ctx, {
      state:'SUMMARY', days,
      /* 第 2 张留成封面态：和 C1 互为镜像，两屏都在说同一件事 ——
         同屏可以同时存在两种态。 */
      mix:{ 1:'COVER' },
      rule:`总结上限 120 字，13px 字号，卡片内完整展示不截断。真机 2 列下卡片宽 173.5pt、每行 11 字，120 字实测 12 行，卡片比例因此是 1:1.62 而不是文档估算的 4:5。首张为 ${long120.length} 字实测样例。`,
      legend:`<div class="cr-ramp src">
        <span><b class="dc-src ed">已编辑</b>用户改过</span>
        <span><b class="dc-src">AI</b>AI 原始总结</span>
      </div>`
    });
  }
});

reg({
  sid:'C3', title:'日卡片 · 评估缺失降级（异常/首次）', nav:'wall', group:G_C, cardState:'SUMMARY',
  note:'评估未完成 / 失败时的卡片表现。封面降级为默认占位、天气显示待评估、总结按三种情形给不同浅灰文案。两态仍然可切——不能因为评估缺失就让卡片变成死的。点箭头按评估状态分流：评估中去 D3，失败去 D4。',
  build(ctx){
    /* 造三种情形各一张：评估进行中 / 评估失败 / 未同步 */
    const run  = Object.assign({}, MONTH[14], { eval:false, status:'RUNNING',    unsync:false });
    const fail = Object.assign({}, MONTH[15], { eval:false, status:'FAILED',     unsync:false });
    const nosy = Object.assign({}, MONTH[16], { eval:false, status:'NOT_SYNCED', unsync:true  });
    const ok   = MONTH.slice(0, 3);
    return cardStateScreen(ctx, {
      state:'SUMMARY', days:[run, fail, nosy, ...ok],
      rule:'总结为空时按三种情形显示不同浅灰文案，不共用一句「暂无数据」。点箭头分流：评估中 → D3 评估中 · 评估失败 → D4 评估失败。',
      legend:`<div class="cr-ramp src">
        <span><b class="cr-k">评估未完成</b>今天还没有总结</span>
        <span><b class="cr-k">评估失败</b>总结生成失败</span>
        <span><b class="cr-k">未同步日</b>这天还没有同步</span>
      </div>`
    });
  }
});

reg({
  sid:'C4', title:'日卡片 · 未同步日', nav:'wall', group:G_C, cardState:'COVER',
  note:'该日期在服务端存在、本地尚未拉取。整体置灰、两态不适用，右下角降到最轻的轮廓态。单日同步入口在日详情 D7b，不在卡片上——避免在卡片墙上做网络操作。与 C8「当日无消息」是两种不同呈现：这屏显示「未同步」占位文字并提供同步入口，C8 不显示任何占位文字。',
  build(ctx){
    const mix = MONTH.slice(0, 4).concat(
      MONTH.slice(4, 10).map(d => Object.assign({}, d, { unsync:true, eval:false, status:'NOT_SYNCED' })));
    return cardStateScreen(ctx, {
      state:'COVER', days:mix,
      rule:'未同步日置灰并标注「未同步」。卡片主体是占位区（长按仍可编辑总结与备注），右下角按钮降到最轻的轮廓态。'
    });
  }
});

reg({
  sid:'C5', title:'日卡片长按 · 底部动作面板', nav:'wall', group:G_C,
  note:'B3 / C1-C3 长按唤起。仅三项：收藏切换、编辑总结、添加备注。不含「重新评估」——那个入口按文档只在日详情 D1 提供。手机从底部升起；平板与桌面改为锚定菜单，贴着被长按的那张卡弹出（右侧放不下则翻到左侧），因为在 1112/1280 宽上，从屏幕底部升起的面板与被操作的卡片已经相距半屏。',
  back:'B3',
  build(ctx){
    return monthBar() + wallLegend(ctx.cardState)
      + `<div class="content flush tight">${wall(ctx.cardState, ctx.cover)}</div>`;
  },
  overlay(ctx){
    const d = DAY_SEL;
    /* anchor 指向被长按的那张卡：宽屏下菜单要贴着它弹出。
       手机上这个参数无效（底部面板没有锚点概念），不必分支。 */
    return sheet(ctx, {
      anchor:'.daycard.sel', place:'card',
      title:'3 月 14 日 · 周六',
      sub:`${WX[d.weather].name} · 总分 ${d.overallScore} · L${d.level} · ${d.emotionType} ${d.emotionScore}`,
      rows:[
        { icon:'mark', label:d.favorite ? '取消收藏' : '收藏这一天', sub:'写入 DayCardUserData.favorite' },
        { icon:'edit', label:'编辑一句话总结', sub:'上限 120 字 · 用户总结优先展示', go:true },
        { icon:'note', label:d.note ? '编辑备注' : '添加备注', sub:'上限 200 字 · 非空时卡片显示备注标记', go:true }
      ]
    });
  }
});

reg({
  sid:'C6', title:'编辑一句话总结', nav:'wall', group:G_C, chrome:'form',
  note:'由 C5 长按面板或 D1 日详情进入。上限 120 字（V1.1 从 50 字提上来，与 AI 输出同限制），超出禁用保存并提示。带「恢复为 AI 总结」与 AI 原始总结只读对照区。无评估的日期也允许编辑总结。',
  back:'C5',
  build(ctx){
    const LIMIT = 120;   // 与 C2 卡片版式同一个数，改一处要一起改
    const cur = '今天聊了旅行计划，互相分享了很多期待';
    return appBar({ title:'编辑总结', sub:'3 月 14 日 · 周六', lead:'back' })
      + `<div class="content">
        ${field({
          label:'一句话总结', req:false,
          children:textIn(esc(cur), '', { area:true, caret:true }),
          counter:`${cur.length} / ${LIMIT}`,
          hint:'用户总结优先展示。保存后卡片的来源标识变为「已编辑」。'
        })}
        <button class="btn">${ic('refresh', { size:15 })} 恢复为 AI 总结</button>
        <div class="card flat">
          <h3 class="sec-ttl">AI 原始总结 <b class="dc-src">AI</b></h3>
          <p class="readonly">${esc(DAY_SEL.summary)}</p>
          <p class="hint">只读对照。点上方「恢复为 AI 总结」会用这段替换输入框内容，超过 120 字时先截断到 120 字再填入；保存后清除用户总结，卡片改展示 AI 总结，标识回「AI」。AI 原始总结为空时该按钮置灰。</p>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">超限与未保存</h3>
          ${/* 超限样例必须是<b>真的</b>超限的字符串，计数器由它实算。
               这里连着踩过两次同一个坑：
               上一版挂的是「54 / 50」+ 一段 54 字文本，上限提到 120 之后
               那段文本其实合法了；换文本时我又手数错，写了段 104 字的
               当成超限样例 —— 它会渲染成「104 / 120」却带着红色错误态，
               自己跟自己打架。中文字数数不准是常态，所以下面用断言兜，
               不靠「我觉得这段挺长」。 */''}
          ${(() => {
            const over = '今天从下午一直聊到深夜，先复盘了上周那场不太愉快的争执，各自讲了当时真实的想法，'
                       + '后来话题转到明年春天想一起去的那趟旅行，从路线聊到预算，最后还顺手把生日那天的安排也定了下来，'
                       + '临睡前各自躺着又补了几句，是很久没有过的那种把话彻底说透了的踏实一天，想留个记录';
            if (over.length <= LIMIT)
              throw new Error(`C6 超限样例只有 ${over.length} 字，未超过 ${LIMIT}`);
            return field({
              label:`超出 ${LIMIT} 字时`, children:textIn(esc(over), '', { area:true, err:true }),
              err:`总结不超过 ${LIMIT} 字`, counter:`${over.length} / ${LIMIT}`
            });
          })()}
          ${/* 文档在 C6 的去向里写的是「→ C7a 未保存二次确认」，但 C7a 按
               「子屏跟随父屏」的编号规则属于 C7（备注），C6 的子屏应当是 C6a。
               这是 V1.1 把父屏整体前移一位时漏改的后缀 —— 文档里 C5/C6/C7
               三个父屏都前移了，去向里的 C7a / C8a 两个后缀没跟着动。
               这里按编号规则写 C6a，不照抄文档的 C7a：照抄会让「C7a」
               同时指向总结未保存和备注未保存两个不同弹窗。 */''}
          <p class="hint">超限时保存按钮为禁用态。有改动点返回会出二次确认（C6a · 文档此处误写作 C7a）。</p>
        </div>
      </div>
      ${formFoot(false)}`;
  }
});

reg({
  sid:'C7', title:'添加 / 编辑备注', nav:'wall', group:G_C, chrome:'form',
  note:'由 C5 长按面板或 D1 日详情进入。上限 200 字。备注非空时日卡片两态均显示备注标记。未保存退出需二次确认，文案「备注尚未保存，确认放弃修改？」——这里把那个确认也画出来。',
  back:'C5',
  build(ctx){
    const cur = '这天她提到想去北海道看雪，记一下，冬天可以安排。';
    return appBar({ title:'备注', sub:'3 月 14 日 · 周六', lead:'back' })
      + `<div class="content">
        ${field({
          label:'备注', children:textIn(esc(cur), '', { area:true, caret:true }),
          counter:`${cur.length} / 200`
        })}
        <div class="notice">
          <span class="ic">${ic('note', { size:15 })}</span>
          <div>备注非空时，日卡片的<b>两态均显示备注标记</b>。标记只表示「有备注」，不显示内容——卡片上没有展开备注的空间。</div>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">标记预览</h3>
          ${/* 两态各一张。第三张给无消息日（C8）：按文档「用户写入总结或备注后
               恢复全不透明」，备注是让一张弱化卡回到正常呈现的两个途径之一，
               所以这里正是该把它画出来的地方 —— 否则那条规则只存在于文字里。 */''}
          <div class="wall" style="--wall-cols:3">
            ${/* static:true —— 这三张是版式示意，共用同一个 day 号。
                 不标 static 的话轻点任意一张会把三张一起翻（按张切换的
                 结果是按 day 记的），而这屏要展示的正是三种不同呈现。 */''}
            ${['COVER','SUMMARY'].map(st =>
              dayCard(Object.assign({}, DAY_SEL, { note:true }), st, { cover:ctx.cover, static:true })).join('')}
            ${dayCard(Object.assign({}, DAY_SEL, { note:true, noMsg:true }), 'COVER', { cover:ctx.cover, static:true })}
          </div>
          <p class="hint">两态下备注标记都在右上角标区，与高光、收藏并排，顺序固定。第三张是无消息日写入备注后的样子——弱化样式解除，恢复全不透明。</p>
        </div>
      </div>
      ${formFoot(false)}`;
  },
  overlay(){
    return dialog({
      title:'备注尚未保存',
      body:'确认放弃修改？',
      notes:['已输入的内容不会保留','原备注保持不变'],
      cancel:'继续编辑', ok:'放弃修改'
    });
  }
});

reg({
  sid:'C9', title:'日卡片 · 聊天记录不可见', nav:'wall', group:G_C, cardState:'SUMMARY',
  note:'12.4 本机把聊天记录设为不可见后的月视图。总结态不再显示总结正文，统一改为「内容已隐藏」并去掉来源标识——总结是聊天内容的概括，标识又会暗示这天有没有被改过。封面态不受影响：封面是情绪分算出来的插画，不含原文。长按面板只剩收藏与取消，见本屏的浮层。',
  build(ctx){
    /* 只把一部分日子标成 hidden，而不是整面墙：隐藏是设备级开关，
       真实情况下要么全隐要么全不隐。这里故意混着摆，是为了让
       「内容已隐藏」和正常总结在同一面墙上对照 —— 单独一屏全是
       同一句灰字，看不出它替换掉的是什么。 */
    const hid = new Set([0, 2, 5]);
    const days = MONTH.slice(0, 8).map((d, i) => hid.has(i)
      ? Object.assign({}, d, { hidden:true }) : d);
    return cardStateScreen(ctx, {
      state:'SUMMARY', days,
      mix:{ 1:'COVER', 4:'COVER' },
      rule:'聊天记录不可见时，总结态的正文替换为「内容已隐藏」，来源标识去掉。封面态照常——封面由情绪分生成，不含聊天原文。同屏的封面卡就是对照。',
      legend:`<div class="cr-ramp src">
        <span><b class="cr-k">内容已隐藏</b>总结态 · 不含原文</span>
        <span><b class="cr-k">封面态</b>不受影响</span>
      </div>`
    });
  },
  overlay(ctx){
    const d = DAY_SEL;
    return sheet(ctx, {
      anchor:'.daycard.sel', place:'card',
      title:'3 月 14 日 · 周六',
      sub:'内容不可见 · 编辑总结与备注已隐藏',
      rows:[
        { icon:'mark', label:d.favorite ? '取消收藏' : '收藏这一天', sub:'写入 DayCardUserData.favorite' }
      ]
    });
  }
});

reg({
  sid:'C8', title:'日卡片 · 当日无消息（弱化样式）', nav:'wall', group:G_C, cardState:'COVER',
  note:'V1.1 新增。该日期已同步、文件内消息为空：只显示日期一项，不展示封面、天气、情绪、分数与总结区；整卡不透明度 40%，不要边框与投影——与有消息卡片的层次差异完全来自投影的有无。点主体无响应（两态不适用），箭头仍可进 D7a。写入总结或备注后恢复全不透明。',
  build(ctx){
    /* 这屏的设计意图是「让注意力落在有消息的卡片上」，所以它必须和
       有消息的卡片<b>混在一面墙上</b>看才有意义：单独摆一屏全是弱化卡，
       看起来只会像整屏都没加载完，恰恰验不出弱化的效果。
       这里按真实月份的疏密关系摆 —— 一个月里零星几天没聊天。 */
    const quiet = new Set([1, 4, 5, 9]);
    const days = MONTH.slice(0, 10).map((d, i) => quiet.has(i)
      ? Object.assign({}, d, { noMsg:true, unsync:false, eval:false, status:'SUCCESS',
          msgCount:0, summary:'', highlight:false, hlType:null, favorite:false, note:false })
      : d);
    /* 末位那张给「已写入备注」：文档规定写入内容后该日期不再属于弱化样式。
       这条规则必须和弱化卡同屏才看得出区别 —— 它是一张恢复了全不透明、
       带备注标记、但依然没有封面与分数的卡片，两边都不像。 */
    days.push(Object.assign({}, MONTH[11], { noMsg:true, unsync:false, eval:false,
      status:'SUCCESS', msgCount:0, summary:'', highlight:false, hlType:null,
      favorite:false, note:true }));
    return cardStateScreen(ctx, {
      state:'COVER', days,
      rule:'无消息日只显示日期：底色取主题最浅中性色、整卡不透明度 40%、无边框无投影。不显示占位文字——这是与「未同步日」（C4 显示「未同步」并给同步入口）的区别。末位那张已写入备注，弱化样式解除。',
      legend:`<div class="cr-ramp src">
        <span><b class="cr-k">无消息</b>已同步 · 文件为空 · 无占位文字</span>
        <span><b class="cr-k">未同步</b>服务端有 · 本地无 · 显示「未同步」</span>
        <span><b class="cr-k">已写入</b>有总结或备注 · 恢复全不透明</span>
      </div>`
    });
  }
});

reg({
  sid:'C10', title:'日卡片 · 当天进行中', nav:'wall', group:G_C,
  note:'月视图中「今天」这张卡。今天还没结束，所以不展示总结、天气评分、情绪、互动统计与对话流——任何「一天」的结论此刻都立不住。可用操作仅收藏与备注，其余在长按面板里置灰。跨入次日并完成同步与评估后，该卡片转为普通日卡片、按两态正常展示。',
  build(ctx){
    const today = { day:1, date:'2026-12-01', dateLabel:'12月1日', note:true, annv:['恋爱三周年'] };
    return periodNav({ label:'2026 年 12 月', sub:`${wxIcon('PARTLY_CLOUDY', { size:13 })} 多云 · 均分 80 · 亲密度 78` })
      + `<div class="content flush tight">
        <div class="daywall-demo">
          ${todayCard(today)}
          <div class="daycard is-yesterday" data-day="30" title="11月30日 · 昨天">
            <div class="dc-body"><span class="dc-big num">30</span><span class="dc-flag">昨天</span></div>
            ${cardGo({ day:30, date:'11月30日' }, true)}
          </div>
        </div>
        <div class="card flat" style="margin:12px 16px 0">
          <h3 class="sec-ttl">当天卡片可用操作</h3>
          <div class="ops">
            <div class="ops-avail">
              <b>可用</b>
              <span class="op">${ic('mark', { size:13 })} 收藏 / 取消收藏</span>
              <span class="op">${ic('note', { size:13 })} 添加备注</span>
            </div>
            <div class="ops-off">
              <b>置灰</b>
              <span class="op">编辑总结</span><span class="op">重新评估</span>
              <span class="op">互动统计</span><span class="op">对话流</span>
            </div>
          </div>
          <p class="hint">「今天」按设备本地日期判定。跨入次日并完成同步与评估后，该卡片转为普通日卡片、按两态正常展示。置灰项只影响操作入口，不影响卡片上的纪念日标签与备注图标。</p>
        </div>
      </div>`;
  },
  overlay(ctx){
    return sheet(ctx, {
      anchor:'.st-TODAY', place:'card',
      title:'12 月 1 日 · 今天',
      sub:'今天进行中 · 仅收藏与备注可用',
      rows:[
        { icon:'mark', label:'收藏这一天', sub:'写入 DayCardUserData.favorite' },
        { icon:'note', label:'添加备注', sub:'上限 200 字 · 非空时卡片显示备注标记', go:true }
      ]
    });
  }
});
