/* ===========================================================
   H 组 · 设置（12 屏）
   H1 设置首页 · H2 主题选择 · H3 显示偏好
   H4 隐私说明 · H5 规则说明 · H6 关于 · H7 失败日期列表
   H8 内容密码校验 · H9 聊天记录可见性
   H10 检查更新 · H11 下载中 · H12 下载完成·安装
   ---------------------------------------------------------------
   H2 是这一版的新增重点：四套主题从「设计备选」变成了
   产品功能（文档 12.2 / 枚举 14.26）。H2 即主题选择器，切换后直接返回设置首页，
   主题效果在月视图等真实页面上查看，不单设对照屏。
   H8 / H9 是 12.4：聊天记录可见性由独立的内容密码保护，
   与 A2 的访问密码默认值相同但各自保存、各自计数。
   H10–H12 是 12.8：关于页「检查更新」→ 展示新版本信息 →
   应用内下载并展示进度 → 完成后启动系统安装器覆盖升级。
   =========================================================== */

const G_H = '设置';

reg({
  sid:'H1', title:'设置首页', nav:'set', group:G_H,
  note:'四个分组：同步 / 偏好 / 说明 / 其他。失败天数不为零时才显示「查看失败日期」。「立即同步」是 A7/A9/A10 重试流程的用户侧唯一落点。聊天记录可见性在偏好组里，当前状态直接写在行上，点进去先过内容密码。',
  build(ctx){
    const cur = THEMES.find(t => t.id === ctx.theme) || THEMES[0];
    return appBar({ title:'设置', large:true })
      + `<div class="content tight">
        <h3 class="sec-ttl">同步</h3>
        <div class="card">
          <div class="syncstat">
            <div class="ss-tx">
              <b>同步状态</b>
              <span>上次同步 11-13 23:00</span>
            </div>
            <span class="st tobuy">部分成功</span>
          </div>
          <div class="sumrow">
            <div><i>已同步</i><b class="num">27<em>天</em></b></div>
            <div><i>失败</i><b class="num bad">3<em>天</em></b></div>
          </div>
          <div class="btn-row">
            <button class="btn">查看失败日期</button>
            <button class="btn fill">${ic('sync', { size:15 })} 立即同步</button>
          </div>
          <p class="hint">失败天数为 0 时「查看失败日期」不显示。同步由配置的开关与定时间隔驱动，本页是用户侧唯一的手动触发入口。</p>
        </div>
        <div class="card">
          <div class="syncstat"><div class="ss-tx"><b>待同步 2 条</b><span>离线编辑将在联网后自动提交</span></div></div>
          <button class="btn">立即重试</button>
        </div>

        <h3 class="sec-ttl">偏好</h3>
        <div class="list">
          ${setRow({ label:'主题', value:cur.name, ico:'theme' })}
          ${setRow({ label:'显示偏好', value:'5 项', ico:'slider' })}
          ${setRow({ label:'聊天记录可见性', value:'可见', ico:'eye' })}
        </div>
        <p class="hint">聊天记录可见性<b>仅本机生效</b>，不随用户偏好回写后端，更改需要内容密码。一台设备设为不可见不影响其他设备。</p>

        <h3 class="sec-ttl">说明</h3>
        <div class="list">
          ${setRow({ label:'隐私说明', ico:'lock' })}
          ${setRow({ label:'封面与天气规则说明', ico:'doc' })}
        </div>

        <h3 class="sec-ttl">其他</h3>
        <div class="list">
          ${setRow({ label:'关于', value:'1.1.0', ico:'info' })}
          ${setRow({ label:'锁定', value:'立即需要密码', ico:'lock' })}
        </div>
        <span class="wspec">ListView · SettingsGroup</span>
      </div>`;
  }
});

reg({
  sid:'H2', title:'主题选择', nav:'set', group:G_H,
  note:'2 列网格，4 个主题预览。预览不是贴图——每格是按该主题真实渲染的微缩卡片墙（瓦片上挂 data-theme，CSS 变量级联自动换皮），这同时证明了主题只改呈现、不改数据。点击立即应用，上方工具栏的方案切换会跟着变。',
  build(ctx){
    const days = MONTH.slice(10, 14);
    return appBar({ title:'主题', sub:'4 套 · 点击立即应用', lead:'back', large:true })
      + `<div class="content">
        <div class="tgrid">${THEMES.map(t => themeTile(t, ctx.theme, days)).join('')}</div>
        <div class="card flat">
          <h3 class="sec-ttl">主题作用范围</h3>
          <dl class="cmp">
            <div><dt>随主题变</dt><dd>全局底色、卡片容器样式、字体族、分隔线、按钮与标签样式</dd></div>
            <div><dt>不随主题变</dt><dd>封面等级、天气图标几何、情绪色系映射——<b>规则在 4 套主题下完全一致</b></dd></div>
          </dl>
          <p class="hint">点击立即写入 <code>UserPreference.theme</code>，返回即生效。情绪色块的蒙层不透明度按主题取 15% / 15% / 45% / 30%。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'H3', title:'显示偏好', nav:'set', group:G_H,
  note:'5 项：默认卡片状态、趋势默认指标、趋势默认粒度、曲线叠加、统计默认展开。默认卡片状态只作用于「进入月视图时的初始化」，进入后单张卡片独立切换。',
  build(ctx){
    const P = PREF_DEFAULT;
    return appBar({ title:'显示偏好', sub:'5 项配置', lead:'back', large:true })
      + `<div class="content">
        <div class="card">
          <h3 class="sec-ttl">默认卡片状态</h3>
          ${/* V1.1 把三态收成两态，这里只剩两个单选项。
               「日期数字」那一项不是改名也不是合并，是整个取消了 ——
               留着它会让开发以为还要实现第三种版式。 */''}
          ${radioRows([
            ['封面', '铺满封面图 + 左下信息条 + 右上标记'],
            ['一句话总结', '总结占主体 + 来源标识']
          ], Math.max(0, ['COVER','SUMMARY'].indexOf(P.cardDefaultState)))}
          <p class="hint">作用于<b>进入月视图时的初始化</b>。进入后单张卡片独立切换，切换结果随月视图生命周期存在，离开后回到这里设定的默认态。</p>
        </div>
        <div class="card">
          <h3 class="sec-ttl">趋势默认指标</h3>
          ${segIn(['总分','亲密度','情绪分'], 0, { wide:true })}
          <h3 class="sec-ttl" style="margin-top:9px">趋势默认粒度</h3>
          ${segIn(['周','月','年'], 1, { wide:true })}
          <p class="hint">粒度只有周 / 月 / 年，没有日粒度——日级别的数据在日详情里看。</p>
        </div>
        <div class="card">
          ${switchRow('曲线叠加显示', P.curveOverlay, '三个指标同时画在一张图上。关闭时只画当前选中的那一个。')}
          <div class="divider"></div>
          ${switchRow('日详情互动统计默认展开', P.statsExpanded, '开启后进入日详情直接看到 12 项统计，不用先点折叠头。')}
        </div>
      </div>`;
  }
});

reg({
  sid:'H4', title:'隐私说明', nav:'set', group:G_H,
  note:'只读。四段：本地加密存储 / 凭据保管 / AI 调用脱敏（含替换对象清单）/ 用户编辑数据仅本地。脱敏清单必须逐项列出，概括成「敏感信息」用户无法核对。',
  build(ctx){
    return appBar({ title:'隐私说明', lead:'back', large:true })
      + `<div class="content">
        ${docSections([
          ['本地存储', '聊天记录在本地<b>加密存储</b>，不上传到应用自有服务。', '存储位置：应用沙盒 <code>/Documents/relation.db</code>'],
          ['凭据保管', '后端 Token 与 AI Key 存入<b>系统安全存储</b>（iOS Keychain / Android Keystore），不写入数据库，不出现在日志里。'],
          ['AI 调用', 'AI 调用前对以下内容执行替换，<b>本地保留原文</b>：',
            '手机号 · 身份证号 · 银行卡号 · 邮箱 · 详细地址 · 验证码'],
          ['用户编辑数据', '一句话总结、备注、收藏、喜好档案、礼物清单<b>仅保存在本地</b>，不参与 AI 调用，不同步到任何服务。']
        ])}
        <div class="notice">
          <span class="ic">${ic('lock', { size:15 })}</span>
          <div>替换只作用于<b>发给 AI 的那一份</b>。本地对话流里看到的始终是原文。</div>
        </div>
      </div>`;
  }
});

reg({
  sid:'H5', title:'封面与天气规则说明', nav:'set', group:G_H,
  note:'只读规则页，四套规则合并展示。V1.1 新增「池内变体」卡：封面改为两级寻址，等级定主池、变体定子池。两张表分属两个空间 —— 上表 D×E→变体（20 格全有效），下表 L×V 排产清单（20 子池里 2 格不可达，排产 90 张）。同时是 12 枚天气图标的验收屏——同屏看 12 枚才能判断「阴 / 多云 / 雾」在小尺寸下是否真的区分得开。',
  build(ctx){
    return appBar({ title:'规则说明', sub:'封面等级 · 天气判定 · 情绪色系', lead:'back', large:true })
      + `<div class="content">
      <div class="card">
        <h3 class="sec-ttl">综合关系分 → 封面等级</h3>
        <div class="rule-eq">综合关系分 ＝ 亲密度 × 0.6 ＋ 情绪分 × 0.4（四舍五入）</div>
        <div class="ramp-scale">${[1,2,3,4,5].map(lv => {
          const c = levelColor(lv);
          return `<div class="rs-cell"><i style="background:${c}"></i><b>L${lv}</b><em>${[[0,20],[21,40],[41,60],[61,80],[81,100]][lv-1].join('-')}</em></div>`;
        }).join('')}</div>
        <p class="hint">等级只决定<b>主池</b>。V1.1 起封面改为<b>两级寻址</b>，同一等级内还要再分变体 —— 见下一张卡。</p>
      </div>

      <div class="card">
        <h3 class="sec-ttl">池内变体 <b>V1-V4</b></h3>
        <div class="rule-eq">差值 ＝ 亲密度档中值 − 情绪档中值 → V1 ≤ -25 ＜ V2 ＜ 0 ≤ V3 ＜ 25 ≤ V4</div>
        <p class="hint">同一个综合关系分下，<b>情绪与亲密度谁更高</b>决定画面取向。这是封面的第二个维度：等级答「关系好不好」，变体答「此刻偏情绪张力还是偏静默相处」。${[1,2,3,4].map(v => `<br><b>${VARIANT_NOTE[v].key} ${VARIANT_NOTE[v].name}</b> · ${VARIANT_NOTE[v].note}`).join('')}</p>
        <div class="vmx" role="table" aria-label="亲密度档 × 情绪档 → 池内变体">
          <div class="vmx-row vmx-head" role="row"><span role="columnheader"></span>${[1,2,3,4].map(e =>
            `<span role="columnheader">E${e}</span>`).join('')}</div>
          ${[1,2,3,4,5].map(dT => `<div class="vmx-row" role="row">
            <span class="vmx-rh" role="rowheader">D${dT}</span>
            ${[1,2,3,4].map(eT => {
              /* 用档中值过一遍真机函数，不另抄一份阈值表 —— 抄了就会和 data.js 走偏。
                 副标显示差值而不是等级：差值由这一格唯一确定，等级不是。
                 同一个 D×E 格里的真实日期会散落在好几个等级上
                 （D3×E2 的综合分区间是 41×0.6+26×0.4 ≈ 35 到 60×0.6+50×0.4 ＝ 56，跨 L2-L3），
                 所以这张表只回答「变体是哪个」，等级归属交给下面那张表。 */
              const i = D_MID[dT], em = E_MID[eT];
              const diff = D_MID[dT] - E_MID[eT];
              const v = coverVariant(i, em);
              return `<span class="vmx-c" role="cell"
                title="D${dT} 中值 ${i} − E${eT} 中值 ${em} ＝ ${diff} → ${VARIANT_NOTE[v].key} ${VARIANT_NOTE[v].name}">
                <b>${VARIANT_NOTE[v].key}</b><em>${diff > 0 ? '+' : diff < 0 ? '−' : ''}${Math.abs(diff)}</em></span>`;
            }).join('')}
          </div>`).join('')}
        </div>
        <p class="hint">副标是<b>差值</b>。差值只看档位中值、不看档内具体分数，所以一格对应一个变体是确定的 —— 20 格里 V1 占 6 格、V2 占 4 格、V3 占 4 格、V4 占 6 格。</p>

        <div class="rule-eq">排产清单 ＝ 主池 L1-L5 × 子池 V1-V4</div>
        <div class="vmx" role="table" aria-label="封面等级 × 池内变体 → 每子池张数">
          <div class="vmx-row vmx-head" role="row"><span role="columnheader"></span>${[1,2,3,4].map(v =>
            `<span role="columnheader">${VARIANT_NOTE[v].key}</span>`).join('')}</div>
          ${[1,2,3,4,5].map(lv => `<div class="vmx-row" role="row">
            <span class="vmx-rh" role="rowheader">L${lv}</span>
            ${[1,2,3,4].map(v => {
              const ok = variantReachable(lv, v);
              const n = POOL_HITS.get(`${lv}-${v}`) || 0;
              return `<span class="vmx-c${ok ? '' : ' na'}" role="cell"
                title="${ok ? `L${lv} · ${VARIANT_NOTE[v].key} ${VARIANT_NOTE[v].name} · 需 5 张 · 本月样例命中 ${n} 天` : `L${lv} × ${VARIANT_NOTE[v].key} 算术上不可达，不排产`}">
                <b>${ok ? 5 : '—'}</b><em>${ok ? '张' : '不可达'}</em></span>`;
            }).join('')}
          </div>`).join('')}
        </div>
        <p class="hint">寻址空间 5 主池 × 4 变体 ＝ <b>20 子池</b>，每池 5 张。其中 <b>2 格算术上不可达</b>（上表划线格）：综合关系分由两者推导，L1 要求双低、不可能「亲密度远高于情绪」，L5 反之 —— 已用穷举 101×101 组输入核验，可达子池恰好 18 个。美术实际排产 <b>18 × 5 ＝ 90 张</b>，那两格由代码按默认占位封面兜底。</p>
        <p class="hint">本月 31 天样例只落在 <b>${POOL_HITS.size} / 18</b> 个子池（悬停格子看命中天数）—— 原型里看不到的子池不等于不用画。分布天然偏向对角：情绪与亲密度正相关，极端错配是少数情况。</p>
        <div class="rule-eq">选图 ＝ pool[等级][变体][日期哈希 % 5]　·　3 月 ${DAY_SEL.day} 日实取 <b>${coverAssetId(DAY_SEL)}</b></div>
        <p class="hint">插画位上标的就是这个三段编号，<b>同一天始终拿到同一张</b>。情绪色块以蒙层叠加在封面上，不透明度随主题取 15% / 15% / 45% / 30%；日期角标、天气与情绪图标绘制在蒙层<b>之上</b>。</p>
      </div>

      <div class="card">
        <h3 class="sec-ttl">天气综合分 → 12 级天气</h3>
        <div class="rule-eq">天气综合分 ＝ 总分 × 0.4 ＋ 情绪分 × 0.25 ＋ 亲密度 × 0.15 ＋ 沟通比 × 0.2</div>
        <p class="hint">与封面综合分<b>独立计算，互不替代</b>：封面综合分侧重关系状态，天气综合分侧重当天体感。<code>DayWeather.score</code> 存的是天气综合分，不是总分。</p>
        <p class="hint">沟通比<b>缺失</b>（消息 &lt; 4 条）时按剩余三项权重归一化：（总分×0.4 ＋ 情绪分×0.25 ＋ 亲密度×0.15）÷ 0.8。归一化而不是按 0 计 —— 按 0 计会把「消息太少算不出来」显示成「关系很差」。</p>
        <div class="wxgrid">${WX_ORDER.map(([k, p, rule]) => `<div class="wxcell">
          <span class="wx-p num">${p}</span>
          ${wxIcon(k, { cls:'lg' })}<span class="nm">${WX[k].name}</span><span class="rg">${rule}</span>
        </div>`).join('')}</div>
        <p class="hint">左上角数字是<b>判定优先级</b>：按顺序依次判定，前一条命中即停止，因此同一综合分不会命中两种天气。雪与雾优先于分数区间。</p>
        <div class="rule-eq">3 月 ${DAY_SEL.day} 日实算：${DAY_SEL.overallScore}×0.4 ＋ ${DAY_SEL.emotionScore}×0.25 ＋ ${DAY_SEL.intimacyScore}×0.15 ＋ ${DAY_SEL.balance}×0.2 ＝ ${weatherScore(DAY_SEL)} → ${WX[DAY_SEL.weather].name}</div>
        <p class="hint">本原型 31 天的天气全部由这条公式实时算出，不是手填图标。周 / 月天气按该周期有评估日期的天气综合分<b>平均值</b>映射（本月 ${MONTH_WX_AVG} → ${WX[MONTH_WX].name}），<b>不应用雾与雪</b>。</p>
      </div>

      <div class="card">
        <h3 class="sec-ttl">天气图标系统</h3>
        <p class="hint">12 枚同栅格（24×24，可视区 4-20）、同光学中心，全部由圆、圆弧、直线构成，可 1:1 复刻为 <code>CustomPainter</code>。云体是<b>唯一共享母形</b>：阴 → 小雨 → 中雨 → 大雨 → 雷阵雨是同一 family 按降水密度递进，不是 5 个孤立图形。笔画粗细与端点随主题变化，几何定义不变 → 一套画法四套皮肤。</p>
      </div>

      <div class="card">
        <h3 class="sec-ttl">情绪色系 <b>6 系 / 30 种</b></h3>
        ${heatLegend()}
        <p class="hint">色相表情绪类型，明度与饱和度表情绪分（4 档）。卡片封面蒙层、情绪日历、情绪指示点共用这一套编码。</p>
        <button class="btn text">查看完整映射表 ${ic('chevR', { size:14 })}</button>
      </div>
    </div>`;
  }
});

reg({
  sid:'H6', title:'关于', nav:'set', group:G_H,
  note:'只读。版本 / 提示词版本 / 资源池版本 / 资源来源 / 数据来源 / 存储位置。提示词版本与资源池版本放在这里是必要的——用户报「天气不对」时需要这两个号。',
  build(ctx){
    return appBar({ title:'关于', lead:'back', large:true })
      + `<div class="content">
        <div class="aboutcard">
          ${brandMark()}
          <div class="ab-vers">
            <div><i>应用版本</i><b class="num">1.1.0</b></div>
            <div><i>AI 提示词版本</i><b class="num">v2</b></div>
            <div><i>封面资源池版本</i><b class="num">pool-2026.11</b></div>
          </div>
        </div>
        <h3 class="sec-ttl">更新</h3>
        <div class="list">
          ${setRow({ label:'检查更新', value:'发现新版本 1.2.0', ico:'refresh' })}
        </div>
        ${docSections([
          ['资源来源', '封面采用<b>原创角色或已授权 IP</b> 资源。两级寻址：等级 L1-L5 定主池、池内变体 V1-V4 定子池、日期哈希在子池内轮换。实际排产 <b>18 子池 × 5 张 ＝ 90 张</b>（20 格中 2 格算术上不可达）。'],
          ['数据来源', '聊天记录来自配置的后端服务。', '每日评估由 AI 服务生成，结果缓存在本地。'],
          ['本地存储位置', '应用沙盒 <code>/Documents/lingling.db</code>']
        ])}
        <p class="hint">反馈「某天的天气 / 封面不对」时，请附上<b>提示词版本</b>与<b>资源池版本</b>——同一天在不同版本下结论可能不同。</p>
      </div>`;
  }
});

reg({
  sid:'H7', title:'失败日期列表', nav:'set', group:G_H,
  note:'与 A10 部分成功页使用同一个 failedList 组件，保证两处重试粒度一致。原型里也是同一个函数调用，不是两份相似代码。',
  build(ctx){
    return appBar({ title:'失败日期', sub:`${FAILED_DATES.length} 天 · 上次尝试 11-13 23:00`, lead:'back', large:true })
      + `<div class="content">
        ${failedList({ lastTry:'11-13 23:00' })}
        <div class="card flat">
          <h3 class="sec-ttl">与同步结果页的关系</h3>
          <p class="hint">本屏与同步结果页（A10）是<b>同一个组件</b>。失败日期来源都是 <code>SyncState.failedDates</code>，单日重试与批量重试调用的也是同一个服务能力。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'H8', title:'内容密码校验', nav:'set', group:G_H, chrome:'bare',
  note:'H1 点「聊天记录可见性」后必经，每次更改都要输入，没有免输入有效期——这是它和 A2 访问密码的第一处不同。第二处是计数独立：这里连续错 5 次锁 60 秒，不影响门禁，门禁锁定也不影响这里。本地比对哈希，不发起网络请求。页面不展示任何聊天、评分或总结内容。',
  build(){
    return `<div class="gate">
      ${brandMark()}
      <div class="gate-body">
        <p class="gate-ask">更改聊天记录可见性</p>
        ${pwField(6)}
        <p class="gate-err">${ic('warn', { size:12 })} 密码错误 · 还可尝试 <b class="num">4</b> 次</p>
        <button class="btn wide fill">确认</button>
      </div>
      <div class="gate-alt">
        <span class="ga-lb">输入框为空时「确认」置灰 · 输错后清空回到这一态</span>
        <div class="ga-row">
          ${pwField(0)}
          <button class="btn fill" disabled>确认</button>
        </div>
      </div>
      <div class="notice">
        <span class="ic">${ic('lock', { size:15 })}</span>
        <div>内容密码与访问密码<b>各自独立</b>：默认值相同，但各自保存、各自修改，更改一个不影响另一个。连续错 <b class="num">5</b> 次锁定 <b class="num">60</b> 秒，计数也各自独立。</div>
      </div>
      <p class="boot-foot">密码正确进入<b>聊天记录可见性</b>（H9）· 返回回到设置首页（H1）</p>
      <span class="wspec">TextField · obscureText</span>
    </div>`;
  }
});

reg({
  sid:'H9', title:'聊天记录可见性', nav:'set', group:G_H,
  note:'H8 校验通过后进入。开关切换后立即生效并返回设置页，不需要二次确认。关闭只影响展示：聊天记录、总结、亮点照常同步与保存，AI 评估照常执行。',
  build(){
    return appBar({ title:'聊天记录可见性', sub:'仅本机生效', lead:'back', large:true })
      + `<div class="content">
        <div class="card">
          ${switchRow('显示聊天记录', true, '关闭后日详情不显示消息气泡、类型卡片、居中系统行、亮点与有趣内容、一句话总结。')}
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">关闭后仍然显示</h3>
          <div class="chips">
            ${['日期','天气','情绪','总分','亲密度','沟通比','互动统计','趋势','月视图'].map(t =>
              `<span class="chip">${t}</span>`).join('')}
          </div>
          <p class="hint">这些都是数值或由其派生的呈现，不含聊天原文。</p>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">关闭后的操作限制</h3>
          <dl class="cmp">
            <div><dt>长按面板</dt><dd>只保留收藏与取消。编辑总结与添加备注入口隐藏，避免经编辑框读到原文</dd></div>
            <div><dt>重新评估</dt><dd>保留。结果写入后仍按隐藏规则呈现</dd></div>
            <div><dt>日卡片</dt><dd>总结态改为显示「内容已隐藏」，来源标识去掉，封面态照常。见 C9</dd></div>
            <div><dt>高光条目</dt><dd>隐藏总结，类型标签改为「已隐藏」，保留日期、分数、天气与情绪。见 G5</dd></div>
          </dl>
        </div>
        <div class="notice">
          <span class="ic">${ic('info', { size:15 })}</span>
          <div>只影响<b>这一台设备的展示</b>。重启应用后保持当前设置；聊天记录照常同步与保存，AI 评估照常执行。</div>
        </div>
      </div>`;
  }
});

reg({
  sid:'H10', title:'检查更新', nav:'set', group:G_H,
  note:'关于页「检查更新」进入（文档 12.8）。发现新版本时展示新版本号、当前版本号、安装包大小与纯文本更新说明；版本相同或更旧、接口 404、请求失败均在本屏以提示态呈现，且不出现下载入口。点击「下载并更新」进入 H11。',
  build(ctx){
    return appBar({ title:'检查更新', lead:'back', large:true })
      + `<div class="content">
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:baseline">
            <div><p class="hint" style="margin:0">发现新版本</p><b class="num" style="font-size:22px">1.2.0</b></div>
            <span class="chip">当前 1.1.0</span>
          </div>
          <p class="hint">安装包大小 <b>28.6 MB</b></p>
          <button class="btn fill wide js-update-dl">下载并更新</button>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">更新说明</h3>
          <ul style="margin:6px 0 0 18px;padding:0;line-height:1.9">
            <li>新增纪念日农历录入与重复设置</li>
            <li>优化对话流消息类型展示</li>
            <li>修复部分设备同步失败的问题</li>
          </ul>
          <p class="hint">更新说明仅以<b>纯文本</b>展示，不解析为可点击链接。</p>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">其它检查结果</h3>
          <dl class="cmp">
            <div><dt>已是最新</dt><dd>版本相同或更旧 → 「当前已是最新版本」，不出现下载入口</dd></div>
            <div><dt>暂无发布</dt><dd>发布接口 404 → 「暂无发布版本」</dd></div>
            <div><dt>请求失败</dt><dd>「检查更新失败，请稍后重试」</dd></div>
          </dl>
        </div>
        <div class="notice">
          <span class="ic">${ic('lock', { size:15 })}</span>
          <div>仅从 <b>HTTPS</b> 地址下载；安装前校验包名与签名与当前应用一致。</div>
        </div>
      </div>`;
  }
});

reg({
  sid:'H11', title:'下载中', nav:'set', group:G_H,
  note:'点击「下载并更新」进入（文档 12.8）。下载在应用内进行，展示进度条、百分比与已下载／总大小；可取消，取消后保留「重新下载」入口；已下载内容本地缓存，可跳过重复下载。点「下载完成」进入 H12。',
  build(ctx){
    return appBar({ title:'下载中', sub:'新版本 1.2.0', lead:'back', large:true })
      + `<div class="content">
        <div class="card">
          <div style="display:flex;justify-content:space-between;align-items:baseline">
            <b>正在下载新版本 1.2.0</b><b class="num">62%</b>
          </div>
          <div style="height:8px;border-radius:4px;background:var(--surf-c);overflow:hidden;margin:10px 0">
            <div style="width:62%;height:100%;background:var(--primary)"></div>
          </div>
          <div style="display:flex;justify-content:space-between;font-size:12px;color:var(--on-surface-var)">
            <span>已下载 17.8 MB / 28.6 MB</span><span>约 6 秒</span>
          </div>
          <button class="btn wide js-update-cancel" style="margin-top:12px">取消下载</button>
          <button class="btn text wide js-update-done">（演示）下载完成 · 前往安装</button>
        </div>
        <p class="hint">下载在应用内进行，<b>不跳转外部浏览器</b>；取消后保留「重新下载」入口；已下载内容在本地缓存，再次进入可跳过重复下载。</p>
      </div>`;
  }
});

reg({
  sid:'H12', title:'下载完成·安装', nav:'set', group:G_H,
  note:'下载完成后进入（文档 12.8）。展示已下载版本与「已校验包名与签名」状态；点击「安装」启动系统安装器（PackageInstaller）发起覆盖安装，系统授权由系统弹窗处理，应用不静默安装、不绕过系统确认。取消系统弹窗时保持当前版本，保留再次安装入口。',
  build(ctx){
    return appBar({ title:'安装', lead:'back', large:true })
      + `<div class="content">
        <div class="card">
          <b style="font-size:15px">新版本 1.2.0 已下载</b>
          <p class="hint" style="margin:6px 0 0">28.6 MB · 已校验包名与签名</p>
          <button class="btn fill wide js-update-install" style="margin-top:12px">安装</button>
        </div>
        <div class="notice">
          <span class="ic">${ic('info', { size:15 })}</span>
          <div>点击「安装」将打开<b>系统安装器</b>；「允许安装未知来源应用」等授权由系统弹窗处理。</div>
        </div>
        <p class="hint">应用不静默安装、不绕过系统确认。取消系统弹窗时保持当前版本，保留再次安装入口；安装成功后再次进入「关于」页显示新版本号。</p>
      </div>`;
  }
});
