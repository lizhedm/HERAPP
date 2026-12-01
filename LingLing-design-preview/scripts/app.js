/* ===========================================================
   app.js · 状态、缩放适配、Tweaks、持久化
   =========================================================== */

const LS = 'hera-design-v13';
const DEFAULTS = { theme:'PAPER_CALENDAR', device:'phone', sid:'B3', cardState:'COVER', cover:'slot', monthDescending:true, radius:18, density:'comfy', texture:55, grid:false, spec:false };
let S = Object.assign({}, DEFAULTS, JSON.parse(localStorage.getItem(LS) || '{}'));
if (!SCREENS[S.sid]) S.sid = 'B3';
if (!THEMES.some(t => t.id === S.theme)) S.theme = 'PAPER_CALENDAR';
const save = () => localStorage.setItem(LS, JSON.stringify(S));

/* 四套主题不是设计备选，而是文档 12.2 的产品功能（枚举见 14.26）。
   用户在 H2 里切换，效果在月视图等真实页面上查看。这里的文案是 H2 的说明来源。 */
const THEME_INFO = {
  PAPER_CALENDAR: {
    name:'纸月历 Paper Almanac',
    desc:'暖白纸底 + 墨黑 + 单点朱红。参照日式手帐与活版印刷月历，封面是水洗颜料块叠细斜线，层次靠纸张明度差而非阴影。情绪蒙层 15%。',
    flutter:'ThemeData(useMaterial3: true) · Noto Serif SC 做 display · CardTheme(elevation: 0, side: BorderSide)'
  },
  STAR_MAP: {
    name:'星图 Celestial Log',
    desc:'深靛底 + 黄铜线条。参照天文年鉴与航海星图，封面是同心星轨。饱和度压在 .09 以下，靠明度拉层次，避开霓虹路线。情绪蒙层 15%。',
    flutter:'ColorScheme.dark() 手工指定 · 黄铜 primary 承担 FAB 与 indicator · 阴影保留（深底需要）'
  },
  COLOR_FIELD: {
    name:'色域 Chromafield',
    desc:'近白无彩底，把全部色彩预算让给情绪色块。日卡片墙变成一面色票墙，一眼读出整月情绪分布。硬边直角、粗网格线、偏移实色阴影。情绪蒙层 45%，色块是主角。',
    flutter:'RoundedRectangleBorder(radius: 0) · BoxShadow(offset, blurRadius: 0) · Archivo 做数字与标题'
  },
  FROSTED_GLASS: {
    name:'磨砂玻璃 Vitreous',
    desc:'按 Apple HIG Materials 规范实现：四档材质厚度（ultraThin→thick）、1px 镜面高光边、vibrancy 半透明文字。深色材质配白字（这是深色模式的正确配对 —— 白色材质只会把壁纸往亮推，白字就站不住了）。底层壁纸由本月情绪分布生成，必须比材质更暗。情绪蒙层 30%。',
    flutter:'BackdropFilter(ImageFilter.blur) + 自绘高光边 · 性能：每个 BackdropFilter 一次离屏合成，只给 chrome（AppBar/导航/浮层），不给卡片与列表项，一屏 ≤ 8 层'
  }
};

/* 封面来源说明（Tweaks 旁的上下文，避免用户误以为插画位是最终效果） */
const COVER_NOTE = {
  slot:'插画位：标注资源编号与四角安全区，底色是插画未就绪时的情绪占位。编号三段 L?-V?-NN：等级定主池、池内变体定子池、日期哈希在子池内轮换（文档 5.2）。',
  auto:'程序化降级：几何色层由封面等级与情绪色系驱动，可落 CustomPaint，插画未就绪时可直接上线。',
  flat:'纯情绪色块：只保留情绪色，用于检验信息层级在最弱视觉下是否仍然成立。'
};

const ASSUMPTIONS = `
<h5>已按文档与线框图落地（非假设）</h5>
<ul>
  <li>日卡片 <b>2 列</b>，封面态分区按 V1.1：<b>左下信息条</b>（日期 + 天气图标 + 天气分数，压半透明暗衬保证插画上可读）· <b>右上</b>高光/收藏/备注 · 右下独立箭头</li>
  <li>手势分工：<b>轻点主体</b>切两态（<b>按张独立</b>，同屏可两态共存，无「全部切换」入口）· <b>长按</b>出面板 · <b>点箭头</b>进详情</li>
  <li>卡片<b>两态</b>（V1.1 从三态收窄，日期数字态取消）：C1 封面 ⇄ C2 一句话总结，总结态带<b>「已编辑」/「AI」来源标识</b>，上限 <b>120 字</b>且卡片内不截断</li>
  <li>C3 总结为空按<b>三种情形</b>给不同文案；C4 未同步置灰、C8 当日无消息弱化（opacity .4、无投影），两者<b>刻意不同</b>：未同步给占位文字与同步入口，无消息日一个占位字都没有</li>
  <li>封面等级：<b>亲密度×0.6 + 情绪分×0.4</b> → L1-L5 · 日天气 12 级优先级（雾/雪优先）</li>
  <li>封面<b>两级寻址</b>（V1.1 新增）：等级定主池，<b>亲密度档中值 − 情绪档中值</b> 定池内变体 V1-V4。H5 用<b>两张表</b>分别说明 —— D×E→变体（20 格全有效，与文档 5.2 逐格一致）与 L×V 排产清单（20 子池里 2 格不可达）。两者是不同空间，不能并成一张</li>
  <li>情绪 30 种归入 <b>6 色系</b>，情绪分决定 4 档明度 · 高光阈值与 5 级类型优先级逐条实现</li>
</ul>
<h5>浮层按断点分流（不是把手机的底部面板缩小居中）</h5>
<ul>
  <li><b>为什么要分</b>：手机用底部面板，是因为 390×844 放不下第二栏、拇指又落在下缘。这两个前提在 834 / 1280 上都不成立 —— 你长按左上角那张卡，面板却从半屏之外的底部升起，动作与对象就脱钩了</li>
  <li><b>上下文动作</b>（C5 长按卡片 · D1 右上 ⋯ · F10 改状态）→ <b>锚定菜单</b>，贴着触发元素展开，位置按真实 rect 计算并在边缘翻转。无暗罩、无「取消」行：菜单是轻量非模态，点外面即关</li>
  <li><b>筛选</b>（F5 / F11）→ <b>右侧常驻面板</b>。筛选是边调边看的事，宽屏放得下就不该再借手机的妥协。面板进布局流、挤压栏宽而非盖住内容，左侧列表始终可见，因此那颗「查看 N 条结果」按钮也不需要了 —— 结果一直在眼前，匹配条数移到面板标题下</li>
  <li><b>破坏性确认</b>（F4 / G2 删除 · C6a / C7a 未保存）→ 三个断点都<b>保持居中模态</b>。删除不可恢复，打断正是它的功能；只收了宽度上限（原先 84% 在桌面是 1075px，两行字拉成横幅，反而削弱了「停一下」）</li>
  <li><b>平板是触控，不是小桌面</b>：菜单项第一版按 M3 的「menu item 32-40px」给了 40，审计当即报 60 条 —— 那个尺寸说的是指针设备。断点变宽 ≠ 输入方式改变，平板仍 44，只有桌面收到 34</li>
</ul>
<h5>天气图标系统（已设计，可交付）</h5>
<ul>
  <li><b>12 枚全部完成</b>，24×24 栅格、光学中心对齐，全部由圆/弧/直线构成 → 可精确复刻为 <code>CustomPainter</code></li>
  <li>云体是<b>唯一共享母形</b>，阴→小雨→中雨→大雨→雷阵雨是同一 family 的渐变，靠降水密度递进而非 5 个孤立图形</li>
  <li>笔画粗细与端点<b>按方案变化</b>：纸月历 1.55 圆端 · 星图 1.3 细如刻度 · 色域 2.2 平端直角 · 玻璃 1.8 圆端</li>
  <li>线框图的情绪 emoji（😊😌）改为<b>色系圆点</b>：30 种情绪无法逐一对应 emoji，且 emoji 跨端渲染不一致</li>
</ul>
<h5>封面插画（已留位，待接入）</h5>
<ul>
  <li>默认显示<b>插画位</b>：标注资源编号（如 <code>L4-V3-02</code>）与四角裁切安全区，不画假插画</li>
  <li>资源池按文档 5.2 的<b>两级寻址</b>：5 主池 × 4 变体 ＝ 20 子池 × 5 张。其中 <b>(L1,V4) 与 (L5,V1) 算术上不可达</b>（已用穷举 101×101 组输入核验，可达子池恰好 18 个），美术排产 <b>90 张</b>，这两格由代码兜底为默认占位封面</li>
  <li>Tweaks 可切到<b>程序化降级</b>，插画未就绪时可直接上线，长期保留为缺图兜底</li>
  <li>四套方案的封面处理不同：纸月历留白边+压印 · 星图黄铜内框观测窗 · 色域纯色票 · 玻璃照片透玻璃</li>
</ul>
<h5>仍需你决策</h5>
<ul>
  <li>插画<b>比例与安全区</b>：卡片是 1:1.62（173.5×281，由 120 字 / 13px / 实测 12 行反推，见 components.css）。顶部 42% 会被日期与天气遮挡，插画主体需避开</li>
  <li><b>变体之间要差到什么程度</b>？V1-V4 是「情绪张力 / 轻快 / 陪伴 / 静默相处」四种取向。若四者只是构图微调，用户换不出感觉，90 张的成本就白花；若差异过大，同一等级内相邻两天会跳。我的建议是<b>固定角色与色调、只换姿态与距离</b>（V1 动势最大、V4 两人静坐），但这取决于美术风格，需要你和插画师定</li>
  <li>桌面端最小宽度？现按 1280 设计，低于 1000 建议回落单栏</li>
  <li>月视图是否需要<b>按星期对齐</b>？现按 2 列顺排（线框图定稿），星期网格只在情绪日历 E2 出现</li>
</ul>
<h5>实测发现并已修正</h5>
<ul>
  <li><b>样例分布的空洞会伪装成「已经验证过」</b>（同一个坑连踩两次）：沟通比的样例数据改了三版才站住。第一版只用单向程度调条数与段数，响应与接续仍各自随机 —— 实测 <b>40-60 这一档一天都没有</b>，那两项合计 0.45 的权重把分数全拉回高位。第二版让单向程度贯穿四个分项，但它自己是「两个桶」（.20-.30 / .40-.50），空洞只是<b>平移</b>到 60-80：条数对等度 = 2×弱侧占比×100，.30-.40 这段从未被生成。<b>注释声称有某一档、代码产不出那一档，比没有那一档更糟</b> —— 看图的人会以为热力图的中间色已经验证过了。现连续取值并用幂次压向对等端，实测 34-98 无空洞</li>
  <li><b>新写的规则分支可能一天都走不到</b>：7.1 给沟通比缺失的日子定了「剩余三项 ÷0.8 归一化」。但缺失的前提是消息 &lt; 4 条，而 4 &lt; 10 —— 只要情绪分 ≥ 50，优先级 3 的「雪」就先命中，归一化分支在界面上<b>永远显示不出来</b>（实测样例日确实渲染成雪）。把该日情绪分压到 50 以下才打开这条分支。<b>只存在于代码里、界面上走不到的规则，等于没有在设计稿里交付</b></li>
  <li><b>换了数据口径，内容样例必须跟着换</b>：D6 从「低置信度」改成「沟通比偏低」，这不只是改标题。低置信度的成因是「消息太少，AI 没把握」，低沟通比的成因是「消息不少，但一方明显更投入」—— 沿用原来 3 条单字消息的对话样例，会和「偏单向」自相矛盾：7 条消息根本谈不上单向，那是另一种情形（样本不足）。现 D6 配 54 条、她 41 我 13 的对话，<b>样例自己就能看出单向</b>，并另设一天专门演示样本不足</li>
  <li><b>浮层被压扁，内容掉到折线下面</b>：<code>.scrim</code> 与 <code>.sheet</code> 是<b>兄弟节点</b>而非父子，所以写在 scrim 上的 <code>place-items:end center</code> 从来没作用到面板上（grid 只排自己的子元素）；而面板当时没写 <code>position</code>，就以普通流元素留在设备的 column flex 流里跟内容区争高度，被 flex 压缩 —— C6 的面板算出 <b>87px</b>，内容却是 353px；D1 是 222 / 503。<code>overflow-y:auto</code> 把溢出变成可滚动，于是「取消」和后半截操作项全在可视区以下，看起来就是<b>弹窗没弹全</b>。<code>.dialog</code> 同理，<code>margin:auto</code> 在 column flex 里只能横向居中。已改为绝对定位。<br>这个缺陷在原有两项检查的<b>夹缝里</b>：面板完全在设备框内（不算越界），自身可滚动（不算溢出）。新增 <code>__clip.js</code> 换用「用户能不能看见」的口径 —— 容器是否被设备框裁、内容是否超出容器、主操作按钮是否在首屏内 —— 720 组合现 <b>0 处</b></li>
  <li><b>玻璃性能</b>（犯过两次）：初版把玻璃给了每张卡片与每个角标，一屏 <b>78 层</b> <code>backdrop-filter</code>；收敛后又给 chip / 按钮 / 输入框 / 气泡加了回去，F11 筛选屏复发到 <b>39 层</b>。判断能不能开玻璃，不看它当前有几个，看<b>它的数量是否由数据决定</b> —— F11 一屏 25 个 chip 就是 25 次离屏合成。现只给 AppBar / 导航 / 浮层等骨架，实测峰值 <b>6 层</b>（预算 ≤8），观感不变</li>
  <li><b>玻璃材质配错了模式</b>：原先是白色半透明材质 + 白色文字。白材质只会把壁纸往亮推，面板永远比壁纸更亮，白字正站在这块变亮的底上 —— 主文字算到顶也只有 <b>2.92</b>，调参救不了。白色材质是 Apple 的浅色模式材质，要配深色文字；选白字就必须配<b>深色材质</b>。改为深色 tint 后，10% 不透明度即可三级文字全达标，<b>玻璃反而更透了</b></li>
  <li><b>天气综合分改过两次权重</b>：最早直接用总分映射天气（与文档 7.1 不符），改成 总分×0.5 + 情绪分×0.3 + 亲密度×0.2；<b>V1.1 又把沟通比加进来</b>，现为 <b>总分×0.4 + 情绪分×0.25 + 亲密度×0.15 + 沟通比×0.2</b>。注意这不是在旧式子后面追加一项，其余三项的权重全部下调 —— 同一组分数在新旧规则下天气可能不同，所以这版的天气分布与上一版整体有位移。沟通比缺失时按剩余三项 ÷0.8 归一化，H 组规则屏可看到实算过程</li>
  <li><b>对比度</b>：封面白字曾实测 1.14。现封面角标统一走「半透明贴片 + 配对墨色」（白字配深片、深字配浅片），把 15/15/45/30% 情绪蒙层一并算进去后仍达标；截图读像素核验的最低值为玻璃封面角标 <b>4.82</b>，其余在 6.8-15.3 之间</li>
  <li><b>两类反复踩的根因</b>：① 列表行用 <code>&lt;button&gt;</code> 但漏了 <code>appearance:none</code>，Chrome 给的默认浅灰底让深色方案上的说明文字掉到 <b>1.11</b> —— 症状像配色错，根因是漏了一行重置；② 方案覆写只改了底色没改<b>选中态与墨色</b>（筛选选中 1.25、危险按钮 2.05）。改一处底色就得把它的所有状态与文字色一起过一遍</li>
  <li><b>半透明材质不能跨底色复用</b>：H2 的方案瓦片原先用各自主题的 <code>--surface</code> 当底，而玻璃的 surface 是半透明的 —— 玻璃瓦片放在纸月历页上时，透出来的是宿主页面的浅色纸底，合成后落在中间调，说明文字只有 <b>4.12</b>。瓦片的职责是「这套方案长什么样」，必须<b>自带壁纸</b>，渲染结果不能随宿主页面变。改用 <code>--bg</code> 后升到 6.05</li>
  <li><b>用 opacity 做弱化是无效的</b>：待评估格原先整格 <code>opacity:.7</code>，文字与底色一起向父底淡化，比值几乎不变，实测反而从 4.34 掉到 <b>3.01</b>。弱化要靠色彩层级，不是整体变淡。<b>同一个错犯了第二次</b>：H5 不可达格用了斜线底 + 淡字，字压在暗条纹上时 COLOR_FIELD 实测 <b>4.23</b>（11px/800 不算 WCAG large，门槛仍是 4.5）。弱化已由斜线完成，字改回满强度后升到 7.5 以上 —— 规律是<b>一个元素只用一种手段弱化</b>，叠第二种就会赔掉可读性</li>
  <li><b>两个不同空间的表不能并成一张</b>：H5 的池内变体原先只做了一张 D×E 表，格上同时标变体与等级，再判不可达 —— 结果一格都标不出来。不可达是 (等级,变体) 空间的性质，而 D×E 格值按<b>档中值</b>算，中值必然落中段（D5×E1 → 综合 59 → L3，D1×E4 → 综合 41 → L3），永远到不了 L1/L5。而且「一格一个等级」本身是错的：同一 D×E 格里的真实日期跨好几个等级。已拆成 D×E→变体与 L×V 排产两张表，<b>2 个不可达格现在真的标出来了</b></li>
  <li><b>触控尺寸差的都是 1-3px</b>：按钮只给 padding，实测高度落在 41-43px，看图完全看不出来，真机上就是偶尔点不中。高度改由规范定死；chip / 开关 / 翻页键保留 28-38px 的视觉尺寸，用 <code>::after</code> 把热区撑到 44（对应 Flutter 的 <code>MaterialTapTargetSize.padded</code>）。现 720 组合 <b>0 处不达标</b></li>
  <li><b>宽屏卡片尺寸</b>：2 列配原先 404px 的左栏会把卡片压到 100px，插画无意义。左栏加宽到 424 / 560，现单卡 159 / 185 / 253px</li>
  <li><b>图标出框</b>：晴与多云的光芒含线宽后超出 24 栅格安全区，已收到 9.2 半径内</li>
  <li><b>筛选项漏枚举 = 那一档筛不出来</b>：把文档 14 章 28 个枚举逐个机械比对后发现 4 处是我自己编的，不是文档的：F11 等级筛选只给到「大」漏了<b>重大 MAJOR</b>；预算档自作主张并成 4 档（<code>&lt;100 / 1000+</code>），文档是 5 档，合并掉的恰好是 <code>1000-5000</code> 与 <code>5000+</code> 的区分 —— 而这是「纪念日大礼物」最需要分开的地方；样例数据里还有 <code>occ:'纪念日'</code>（文档分恋爱/结婚两种）。筛选项是数据模型的反函数，少一档就等于那一档的数据筛不出来。期望值一律抄文档原文，<b>不从代码反推</b> —— 反推只能证明代码自洽</li>
  <li><b>标注的排序规则必须真的成立</b>：礼物列表头写着「按计划日期升序，无计划日期排最后」，但手写的样例顺序并不满足它（羊绒围巾 12-20 排在无计划的手冲壶后面）。这比配色错更隐蔽：开发照图实现会写出另一套排序。改成由规则<b>推导</b>顺序而不是手排，并加了机械断言。连带把 <code>GIFTS[0]</code> 这类下标引用换成按名字取 —— 用下标表达内容依赖，加一条数据就会指错</li>
  <li><b>样例内容太短，等于没测</b>：前几轮审计量的都是「我自己写的样例」下的表现，而样例名称只有 3-4 个汉字，浮层永远顶不到 <code>max-height</code> 上限 —— <b>上限之后的行为才是真正的考验</b>。把条目按真机上限膨胀（条目 ×3、文案换成 16 字长名）后暴露出结构缺陷：动作面板把 <code>overflow-y:auto</code> 挂在<b>面板自己</b>身上而不是中间的滚动区，于是 D1 滚到底时<b>标题上移 1178px</b> 滚出视野，「取消」落到 <b>1993px</b>（设备只有 844px 高）。筛选面板早就是 head/foot 固定 + body 单独滚，动作面板漏了这一层。<code>overflow</code> 不是「内容超了还能看」的保险，它决定的是<b>谁跟着滚</b></li>
  <li><b>探针自己的时序错误会伪装成被测对象的缺陷</b>：同一轮压力测试还报了 12 处「菜单超出设备」，看着像真缺陷。实测菜单的 <code>max-height:72%</code> 一直生效（desktop 膨胀后 500 ≤ 576，并未越界）—— 真因是锚定菜单坐标由 <code>placeOverlays()</code> 按<b>当时的</b>高度算出，我改了内容却没重算，量到的是旧坐标配新高度。不逐个核实就会去修一个不存在的问题</li>
  <li><b>平板导航不该只给图标</b>：原先平板 rail 用 <code>font-size:0</code> 做紧凑版，通用渲染审计量到 <b>1100 处 0×0 的文字</b>。不是误报：五个目的地里「时间墙」与「回忆」都是「过去的内容」，光看图标分不出来；而仅图标的 rail 在 M3 里靠 hover tooltip 补信息，平板是触摸设备没有 hover，等于把唯一补偿也拿掉了。已改为带标签（72px，master-detail 只少 8px）。<code>font-size:0</code> 本身也是个坏信号：<b>看得见的尺寸和读得到的内容不一致</b></li>
  <li><b>「看不全」也可能是工作台自己占掉了地方</b>：同一个问题被提了四次而五支探针全绿，说明我量错了对象 —— 探针一直在问「浮层在设备内吗」，而这个关系在任何缩放下都成立。真正没量的是<b>设备在预览面板里还剩多大</b>。预览跑在 iframe 里，面板可能只有 600px 高，而工作台框架（topbar 56 + stage-head 93 + stage-foot 81）是固定开销；更糟的是这笔开销<b>反向缩放</b>：面板越窄，<code>stage-foot</code> 的 7 个条目越要换行，900 高时涨到 <b>3 行 141px</b>。实测 900×600 面板下 viewport 只剩 <b>712×184</b>，390×844 的手机被压到 <code>k=0.154</code>、画成 <b>60×130px</b>；760 高时更是 <code>k=0.039</code>、<b>15×33px</b>。几何全对，但那个尺寸下什么都看不见。已让框架在矮面板下主动收缩（<code>max-height</code> 820 / 680 两档 + 末项单行截断，<code>k</code> 回到 <b>0.244~0.576</b>）。<b>标注是辅助信息，设计稿才是主体</b>，空间不够时该让位的是框架</li>
  <li><b>同一类测量错误我犯了第二次</b>：排查时临时脚本按 <code>top</code> 归并 <code>stage-foot</code> 行数却没排除 <code>display:none</code> 的条目，把已经收成<b>一行</b>的 foot 报成两行，差点去改一个不存在的换行。和上一轮「菜单超出设备」同一个毛病：<b>探针的缺陷会伪装成被测对象的缺陷</b>，异常先核实再动手</li>
  <li><b>标注失真比没有标注更糟</b>：平板 rail 改成 72px 带标签后，底部说明仍写着「仅图标 64px」—— 画面里有标签、标注说没有，看图的人会照着错的规格开发。规格一改就得同步所有复述它的地方</li>
  <li><b>按形态列的名单，漏的一定是另一个断点的那一类</b>：玻璃方案里「最厚材质」只给了 <code>.sheet</code> / <code>.dialog</code> —— 而这两个是<b>手机</b>的浮层形态。平板与桌面用的是锚定菜单 <code>.menu</code> 与常驻侧板 <code>.sidepanel</code>，两者都不在名单里，于是拿到了最坏组合：<b>半透明但不模糊</b>（menu alpha .52 且<b>没有 scrim</b>，直接压在日卡片墙上；sidepanel alpha .34，列表<b>穿过</b>面板正文）。半透明的前提是底层被模糊掉；只要半透明、不模糊，看到的就是<b>重影</b>而不是玻璃。已补进名单并加实底色（menu .88 模态可近乎不透明；sidepanel .72，非模态要留通透但靠模糊而非透明度表达玻璃）。实测层数峰值仍是 6（预算 8）—— 这两类与其他玻璃层<b>不同屏共现</b>，补齐零成本。按「形态」维护的名单，漏项永远藏在你当时没在看的那个断点里</li>
  <li><b>同一属性只留一处权威定义</b>：<code>.sidepanel</code> 的玻璃底色在 parts.css 写 .34、在 glass.css 写 .72，靠 glass.css 后加载才生效 —— 能跑，但下一个人改 parts.css 的数值会发现毫无效果。已把底色收归 glass.css（层数预算的上下文在那里），parts.css 只留描边</li>
  <li><b>sid 重排真正的风险不在屏本身，而在跳转表</b>：A 组插入密码门禁后整组后移，7 屏改号都是机械工作。但设置页的跳转表里写着 <code>'同步状态':'A8'</code> —— A8 从「部分成功」变成了「同步已取消」，于是从设置页点「上次同步 · 部分成功」会跳到一个<b>取消态</b>。这类错不会报错、不会渲染异常、探针也测不到，因为两个 sid 都存在且都能正常渲染，只是跳错了屏。已改为 A10，并把散落在 7 个文件注释里的旧编号一并校正（注释里的错号会直接变成开发照着实现的错号）</li>
  <li><b>隐私约束要靠扫 DOM 验，不能靠看图</b>：门禁屏有一条硬约束 ——「未通过前不展示任何聊天、评分或总结内容」。这是隐私要求，不是视觉偏好，而<b>看图恰恰验不出来</b>：内容可能在 0 高度容器里、在折叠区块里、或被 <code>overflow</code> 裁掉，看不见但在 DOM 里，一次复制粘贴就泄露。已加 <code>__gate</code> 探针扫 A2/A3 的构件类名与文本特征串（24 组合全 0）。关键是<b>先证明探针会报错再信它的 0</b>：把同一探针指向 D1/D6 得到 136 处文本 + 108 处类名泄漏 —— 一个永远返回 0 的检查比没有检查更危险</li>
</ul>`;

/* ---------- 屏幕列表 ----------
   全部屏按 A-H 分组、组内按编号排。编号自带顺序（A1 < A2 < ... < D7a < D7b），
   注意数字段按<b>数值</b>比而不是按字符串比 —— V1.1 之后 A 组到了 A10，
   字符串序会把 A10 排在 A2 前面。
   所以这里按 sid 的「字母 + 数字 + 后缀」三段排，而不是按注册顺序 ——
   注册顺序取决于脚本加载顺序，不是给人看的顺序。 */
const SID_ORDER = (sid) => {
  const m = /^([A-H])(\d+)([a-z]?)$/.exec(sid);
  if (!m) return [99, 99, ''];
  return ['ABCDEFGH'.indexOf(m[1]), +m[2], m[3]];
};
function buildNav(){
  const list = Object.values(SCREENS).sort((a, b) => {
    const x = SID_ORDER(a.sid), y = SID_ORDER(b.sid);
    return x[0] - y[0] || x[1] - y[1] || x[2].localeCompare(y[2]);
  });
  const groups = [];
  list.forEach(s => {
    const last = groups[groups.length - 1];
    if (last && last[0] === s.group) last[1].push(s);
    else groups.push([s.group, [s]]);
  });
  const el = document.getElementById('screenNav');
  el.innerHTML = `<div class="sc-count">共 <b>${list.length}</b> 屏 · 4 套主题 × 3 断点 = <b>${list.length * 12}</b> 种组合</div>`
    + groups.map(([g, items]) =>
      `<div class="sc-sec">${g}<em>${items.length}</em></div>` + items.map(s =>
        `<button class="sc-item${s.sid === S.sid ? ' on' : ''}" data-sid="${s.sid}">
          <code>${s.sid}</code><span>${s.title.replace(/^[^·]+· /, '')}</span>
        </button>`).join('')
    ).join('');
  el.querySelectorAll('.sc-item').forEach(b => b.onclick = () => { S.sid = b.dataset.sid; save(); render(); });
}

/* ---------- 锚定菜单定位 ----------
   宽屏菜单要贴着触发元素，位置只能在真实布局之后算。
   三件事必须注意：
   1 坐标系：菜单与锚点都在 .device 内，用 offsetLeft 链路算会被各级
     relative/overflow 搅乱，所以统一用 getBoundingClientRect 相减。
     此时 .device 还没被 fit() 缩放（render 里本函数先跑），rect 即 CSS 像素，
     不用除 scale —— 顺序反了就会偏移，这是最容易埋的坑。
   2 翻转：锚点靠右/靠下时菜单会出框。出框的菜单比位置不准更糟 ——
     它直接缺内容。所以贴着设备内缘收，必要时翻到另一侧。
   3 transform-origin 跟着实际落点走，展开动画才是从锚点长出来的。 */
/* 把浮层操作的那张卡滚进可视区。
   锚定菜单一直在做这件事（见下面 placeOverlays 的注释），但手机端是底部
   动作面板、不需要锚点，于是整条逻辑被 `if (!menu) return` 挡掉了：
   C5 手机版面板写着「3 月 14 日」，而 14 日那张卡在 y=1948、设备只有 862 高 ——
   面板在操作一张用户看不见的卡。这跟「菜单飘在角落」是同一个病，
   只是另一种表现，所以把这段单独拿出来，两类浮层都走。
   手动写 scrollTop，不用 scrollIntoView —— 后者会连带滚动祖先容器。 */
function scrollParentOf(dev, el){
  let n = el.parentElement;
  while (n && n !== dev){
    const o = getComputedStyle(n).overflowY;
    if ((o === 'auto' || o === 'scroll') && n.scrollHeight > n.clientHeight + 1) return n;
    n = n.parentElement;
  }
  return null;
}
function revealOverlayAnchor(dev, anchor){
  if (!anchor) return;
  const sc = scrollParentOf(dev, anchor);
  if (!sc) return;
  const top = anchor.offsetTop - sc.offsetTop;
  if (top < sc.scrollTop || top + anchor.offsetHeight > sc.scrollTop + sc.clientHeight)
    sc.scrollTop = Math.max(0, top - Math.round(sc.clientHeight * 0.3));
}

function placeOverlays(){
  const dev = document.querySelector('#frame .device');
  if (!dev) return;
  /* 底部动作面板也要把被操作的卡露出来。面板本身不需要锚点，
     但「操作哪一张」必须看得见 —— 用 .daycard.sel 作为锚。 */
  const sheet = dev.querySelector('.sheet:not(.tall)');
  if (sheet) revealOverlayAnchor(dev, dev.querySelector('.daycard.sel, .hl-card.sel'));
  const menu = dev.querySelector('.menu');
  if (!menu) return;
  const anchor = dev.querySelector(menu.dataset.anchor || '');
  const dr = dev.getBoundingClientRect();
  if (!anchor){
    /* 锚点找不到就居中，并留下痕迹 —— 静默偏到角落里最难查。 */
    menu.style.setProperty('--mx', `${Math.round((dev.offsetWidth - menu.offsetWidth) / 2)}px`);
    menu.style.setProperty('--my', '25%');
    menu.dataset.anchorMiss = '1';
    return;
  }
  /* 先把锚点滚进可视区，再量位置。
     原因是场景自洽：长按能发生，前提是那张卡就在眼前。
     而静态稿里卡片墙停在顶部、被选中的 14 日却在 y=1668（视口只有 1112），
     于是菜单被夹到屏幕下缘，离锚点 555px —— 画出来就是「菜单莫名飘在角落」。
     这不是定位算错，是稿子自己矛盾：既说长按了那张卡，又把它画在屏幕外。 */
  revealOverlayAnchor(dev, anchor);

  const ar = anchor.getBoundingClientRect();
  const M = 10;                                   // 与设备内缘的最小间距
  const aL = ar.left - dr.left, aT = ar.top - dr.top;
  const aR = aL + ar.width, aB = aT + ar.height;
  const mw = menu.offsetWidth, mh = menu.offsetHeight;
  const DW = dev.offsetWidth, DH = dev.offsetHeight;
  const place = menu.dataset.place || 'end';

  let x, y, ox, oy;
  if (place === 'card'){
    // 长按卡片：菜单贴卡片右侧；右边放不下就翻到左侧
    x = aR + 8; ox = 'left';
    if (x + mw > DW - M){ x = aL - mw - 8; ox = 'right'; }
    y = aT;      oy = 'top';
  } else if (place === 'below-start'){
    x = aL;          ox = 'left';
    y = aB + 6;      oy = 'top';
  } else {                                        // below-end：右对齐锚点（⋯ 按钮）
    x = aR - mw;     ox = 'right';
    y = aB + 6;      oy = 'top';
  }
  // 下方放不下就翻到锚点上方
  if (y + mh > DH - M){
    const up = aT - mh - 6;
    if (up >= M){ y = up; oy = 'bottom'; } else y = Math.max(M, DH - M - mh);
  }
  x = Math.max(M, Math.min(x, DW - M - mw));
  y = Math.max(M, Math.min(y, DH - M - mh));
  menu.style.setProperty('--mx', `${Math.round(x)}px`);
  menu.style.setProperty('--my', `${Math.round(y)}px`);
  menu.style.setProperty('--morig', `${oy} ${ox}`);
}

/* ---------- 缩放适配：按视口 letterbox，控件在缩放元素之外 ---------- */
function fit(){
  const vp = document.getElementById('viewport');
  const frame = document.getElementById('frame');
  const dev = frame.querySelector('.device');
  if (!dev) return;
  const pad = 54;
  const w = dev.offsetWidth, hgt = dev.offsetHeight;
  if (!w || !hgt) return;
  const k = Math.min((vp.clientWidth - pad) / w, (vp.clientHeight - pad) / hgt, 1);
  // 缩放设备本体，外层 frame 收缩到缩放后的实际尺寸，避免留白与滚动条
  dev.style.transformOrigin = 'top left';
  dev.style.transform = `scale(${k.toFixed(4)})`;
  frame.style.width = `${Math.round(w * k)}px`;
  frame.style.height = `${Math.round(hgt * k)}px`;
  const scrLabel = { phone:'390×844', tablet:'834×1112', desktop:'1280×800' }[S.device];
  const so = document.getElementById('scaleOut');
  if (so) so.textContent = `${Math.round(k * 100)}% · ${scrLabel}`;
}

/* ---------- 主渲染 ---------- */
let LAST_SID = null;
function render(){
  const s = SCREENS[S.sid];
  /* 换屏就清掉按张切换的结果。文档写「切换结果随月视图生命周期存在，
     离开后回到设置页设定的默认态」—— 不清的话，在 C1 翻过的第 5 张
     会跟着跑到 B3、C3 等所有用到同一份 MONTH 的墙上去，
     那些屏本来各有自己要演示的默认态，会被上一屏的操作污染。
     CARD_FLIP 不进 localStorage 也是同一条规则：重开不该记得上次翻了哪张。 */
  if (S.sid !== LAST_SID){ CARD_FLIP.clear(); LAST_SID = S.sid; }
  document.documentElement.dataset.theme = S.theme;
  document.documentElement.dataset.device = S.device;
  document.documentElement.style.setProperty('--r-card', (S.theme === 'COLOR_FIELD' ? 0 : S.radius) + 'px');
  document.documentElement.style.setProperty('--texture', (S.texture / 100).toFixed(2));
  // 玻璃方案的壁纸色相来自本月情绪分布
  const wp = monthWallpaper(MONTH);
  wp.forEach((c, i) => document.documentElement.style.setProperty(`--wp-${i + 1}`, c));

  document.getElementById('shSid').textContent = s.sid;
  document.getElementById('shTitle').textContent = s.title;
  document.getElementById('shNote').textContent = s.note;

  const ti = THEME_INFO[S.theme];
  document.getElementById('shTheme').innerHTML = `<b>${ti.name}</b>${ti.desc}`;

  const ctx = { device:S.device, theme:S.theme, cardState:S.cardState, cover:S.cover,
    density:S.density, grid:S.grid, spec:S.spec, calendarMonth:S.calendarMonth || 0,
    enteredDayDetail:!!S.dayReturnSid };
  document.getElementById('frame').innerHTML = renderDevice(S.sid, ctx);

  const dims = { phone:'390×844', tablet:'834×1112', desktop:'1280×800' }[S.device];
  /* 这行字必须和 device.css 里的实际规格一致。
     平板那档原先写「仅图标 64px」，是改之前的旧规格 ——
     我把它改成 72px 带标签后忘了同步说明，于是图上写着「仅图标」、
     画面里却有标签。标注失真比没有标注更糟：看图的人会照着错的规格去开发。 */
  const navKind = S.device === 'phone' ? 'NavigationBar（底部 5 项）'
    : S.device === 'tablet' ? 'NavigationRail 紧凑（带标签 72px）'
    : 'NavigationRail（带标签 78px）';
  const cols = S.density === 'dense' ? 3 : 2;
  /* 浮层形态随断点变，看图的人需要知道当前这屏用的是哪一种，
     否则在手机与桌面之间来回切时，只会觉得「怎么不一样了」。 */
  const dev = document.querySelector('#frame .device');
  const ovKind = !dev ? '—'
    : dev.querySelector('.sidepanel') ? '常驻侧板（非模态，列表保持可见）'
    : dev.querySelector('.menu')      ? '锚定菜单（贴触发点，showMenu）'
    : dev.querySelector('.dialog')    ? '居中模态弹窗（AlertDialog）'
    : dev.querySelector('.sheet')     ? '底部浮层（showModalBottomSheet）'
    : '无浮层';
  document.getElementById('stageFoot').innerHTML = `
    <div><b>断点</b><code>${dims}</code></div>
    <div><b>导航</b><span>${navKind}</span></div>
    <div><b>布局</b><span>${S.device === 'phone' ? '单栏' : 'master-detail 双栏'}</span></div>
    <div><b>浮层</b><span>${ovKind}</span></div>
    <div><b>卡片</b><code>${S.cardState}</code><span>${cols} 列 · 1:1.62</span></div>
    <div><b>封面</b><span>${{ slot:'插画位', auto:'程序化', flat:'纯色块' }[S.cover]}</span></div>
    <div><b>Flutter</b><span>${ti.flutter}</span></div>`;
  /* 可选说明节点：缺了就跳过。render() 不该因为一个说明性节点不存在就整屏抛错 ——
     审计与探查页只挂了必要的骨架，之前这里直接 throw，导致它们什么都跑不出来。 */
  const cn = document.getElementById('coverNote');
  if (cn) cn.textContent = COVER_NOTE[S.cover];

  document.querySelectorAll('#themeSeg button').forEach(b => b.classList.toggle('on', b.dataset.themeSet === S.theme));
  document.querySelectorAll('#deviceSeg button').forEach(b => b.classList.toggle('on', b.dataset.deviceSet === S.device));
  document.querySelectorAll('.sc-item').forEach(b => b.classList.toggle('on', b.dataset.sid === S.sid));
  /* 高亮项不在列表可视区时滚进去。68 屏的列表比窗口高，
     靠地址或导航跳到靠后的屏时，列表停在顶部，高亮项在折线以下。
     只在确实越界时滚，点选当前屏附近的项不会跳动。 */
  const nav = document.getElementById('screenNav');
  const on = nav && nav.querySelector('.sc-item.on');
  if (on){
    const top = on.offsetTop, bot = top + on.offsetHeight;
    if (top < nav.scrollTop + 4 || bot > nav.scrollTop + nav.clientHeight - 4)
      nav.scrollTop = Math.max(0, top - Math.round(nav.clientHeight * 0.35));
  }

  bindFrame();
  /* 顺序要紧：先定位菜单（此时 .device 还是 1:1，rect 就是 CSS 像素），
     再 fit() 缩放。反过来 rect 会带上 scale，菜单会偏。 */
  placeOverlays();
  if (window.__noFit) return;
  requestAnimationFrame(fit);
}

/* ---------- 框内交互：点卡片切三态、点导航换屏 ---------- */
function enterDayDetail(){
  S.dayReturnSid = S.sid;
  S.sid = 'D1';
  save(); render();
}

function bindFrame(){
  const frame = document.getElementById('frame');
  /* 右下角箭头：唯一进详情的入口。先绑定并 stopPropagation，
     否则点击会冒泡到卡片主体触发三态切换（线框图明确二者分工不同） */
  frame.querySelectorAll('.dc-go').forEach(b => {
    b.addEventListener('pointerdown', e => e.stopPropagation());
    b.addEventListener('click', e => {
      e.stopPropagation();
      const card = b.closest('.daycard');
      /* 线框图的去向：已评估 → D1 · 评估中 → D3 · 评估失败 → D4 · 未同步 → D7b。
         本原型只建了 D1 / D6 两个详情屏，未同步与评估缺失日的箭头保持置灰不跳转，
         免得跳到一个内容对不上的页面。 */
      if (card.classList.contains('is-unsync') || card.dataset.fallback === '1') return;
      enterDayDetail();
    });
  });
  /* 卡片主体手势：轻点切两态，长按出动作面板（C5）。
     未同步卡（C4）与无消息卡（C8）两态都不适用，文档写明「点击主体无响应」，
     所以这两类直接排除在选择器外，而不是绑了再在回调里 return ——
     前者连 cursor:pointer 都不会给，手感上就告诉你点不动。

     切换是<b>按张独立</b>的：V1.1 规定点一张只改这张，同屏可以两态共存。
     上一版这里改的是全局 S.cardState，点任意一张会把整面墙一起翻，
     正好是文档明令禁止的行为。现在写进 CARD_FLIP（engine.js），
     按 day 号记住被翻过的那几张。 */
  frame.querySelectorAll('.daycard:not(.is-unsync):not(.is-nomsg)').forEach(c => {
    let timer = null, held = false;
    const openSheet = () => { held = true; S.sid = 'C5'; save(); render(); };
    const cancel = () => { if (timer){ clearTimeout(timer); timer = null; } };
    c.addEventListener('pointerdown', () => {
      held = false; cancel();
      if (S.sid !== 'C5') timer = setTimeout(openSheet, 450);
    });
    ['pointerup','pointerleave','pointercancel'].forEach(ev => c.addEventListener(ev, cancel));
    c.addEventListener('contextmenu', (e) => { e.preventDefault(); if (S.sid !== 'C5') openSheet(); });
    c.addEventListener('click', () => {
      if (held) return;                      // 长按已消费本次手势
      const day = +c.dataset.day;
      const now = c.classList.contains('st-SUMMARY') ? 'SUMMARY' : 'COVER';
      const next = now === 'COVER' ? 'SUMMARY' : 'COVER';
      /* 翻回这张卡自己的初始态就删掉 override，而不是记一个等值条目。
         比的是 data-base（这张卡的初始态）而不是全局默认 ——
         C1 的第 3 张初始就是总结态，拿全局 COVER 去比会让「翻成封面」
         被误判成「翻回默认」而删掉条目，结果点下去画面没变化。 */
      if (next === (c.dataset.base || 'COVER')) CARD_FLIP.delete(day);
      else CARD_FLIP.set(day, next);
      render();
    });
  });
  /* 底部导航 / 侧边轨道 → 各自的默认落地屏（文档指定，不是「第一个匹配的屏」）
     回忆的默认落地是<b>时间线 Tab</b>（G6），不是高光（G1）—— 时间线在 Tab 里排在前面、
     默认选中，点「回忆」应先到它。 */
  const NAV_HOME = { wall:'B1', trend:'E1', pref:'F1', mem:'G6', set:'H1' };
  frame.querySelectorAll('.navbar button, .rail-nav button').forEach(b => {
    b.onclick = () => {
      const t = NAV_HOME[b.dataset.navk];
      if (t && SCREENS[t]){ S.sid = t; save(); render(); }
    };
  });
  frame.querySelectorAll('.tabs button').forEach(b => {
    b.onclick = () => {
      const t = b.textContent.trim();
      const map = { '曲线':'E1', '情绪日历':'E2', '喜好':'F1', '礼物':'F8', '时间线':'G6', '高光':'G1' };
      if (map[t]){ S.sid = map[t]; save(); render(); }
    };
  });
  /* 回忆 · 时间线 / 纪念日：管理入口 → G10，新增/编辑 → G8，日期字段 → G9 弹窗，
     弹窗确定/取消 → 回 G8。删除不在原型里真删，只做展示（对应文档的二次确认，可后续补）。 */
  frame.querySelectorAll('.mgmt-link').forEach(b => b.onclick = () => { S.sid = 'G10'; save(); render(); });
  frame.querySelectorAll('.add-annv, .mgmt-edit').forEach(b => b.onclick = () => { S.sid = 'G8'; save(); render(); });
  frame.querySelectorAll('.js-date').forEach(b => b.onclick = () => { S.sid = 'G9'; save(); render(); });
  frame.querySelectorAll('.pk-ok, .pk-cancel').forEach(b => b.onclick = () => { S.sid = 'G8'; save(); render(); });
  // 时间线空状态的「去添加纪念日」只在这一屏指向 G8（G4 的同名空态按钮仍指向时间墙，不强绑）
  if (S.sid === 'G7') frame.querySelectorAll('.em-acts .btn').forEach(b => b.onclick = () => { S.sid = 'G8'; save(); render(); });
  // C10 长按面板里「添加备注」→ C7（收藏不可点，其余操作已置灰）
  if (S.sid === 'C10') frame.querySelectorAll('.sheet-row').forEach(r => {
    if (r.textContent.includes('备注')) r.onclick = () => { S.sid = 'C7'; save(); render(); };
  });
  /* H2 的主题瓦片：点击立即应用并返回设置首页（对应 UserPreference.theme 写入 + 返回即生效） */
  frame.querySelectorAll('[data-theme-pick]').forEach(b => {
    b.onclick = () => { S.theme = b.dataset.themePick; S.sid = 'H1'; save(); render(); };
  });
  /* 列表项 / 设置行 / 月份格 / 年份卡 → 下一屏 */
  const ROW_GO = {
    '主题':'H2', '显示偏好':'H3', '隐私说明':'H4',
    /* 「同步状态」原先指向 A8，A 组重排后 A8 变成了「同步已取消」——
       从设置页点「上次同步 · 部分成功」跳到一个取消态是错的。
       同步结果现在是 A10。sid 重排最容易漏的就是这种<b>跳转表</b>里的字符串：
       它不会报错，只会悄悄跳到另一屏。 */
    '封面与天气规则说明':'H5', '关于':'H6', '失败日期列表':'H7', '同步状态':'A10',
    '检查更新':'H10'
  };
  /* H10–H12 检查更新 → 下载 → 安装（文档 12.8）。
     「下载并更新」→ H11 下载中；「取消下载」回 H10；演示用「下载完成」→ H12 安装。
     安装按钮对应真实系统安装器，原型内为静态，不跳转。 */
  frame.querySelectorAll('.js-update-dl').forEach(b => b.onclick = () => { S.sid = 'H11'; save(); render(); });
  frame.querySelectorAll('.js-update-cancel').forEach(b => b.onclick = () => { S.sid = 'H10'; save(); render(); });
  frame.querySelectorAll('.js-update-done').forEach(b => b.onclick = () => { S.sid = 'H12'; save(); render(); });
  frame.querySelectorAll('.item').forEach(it => {
    const t = it.querySelector('.it-ttl h4');
    const to = t && ROW_GO[t.textContent.trim()];
    if (to && SCREENS[to]) it.onclick = () => { S.sid = to; save(); render(); };
  });
  frame.querySelectorAll('.yearcard').forEach(y => y.onclick = () => { S.sid = 'B2'; save(); render(); });
  frame.querySelectorAll('.mcell:not(.off)').forEach(m => m.onclick = () => { S.sid = 'B3'; save(); render(); });
  frame.querySelectorAll('.pn-cur.up').forEach(p => p.onclick = () => { S.sid = 'B2'; save(); render(); });
  frame.querySelectorAll('.tl-card.note').forEach(card => card.onclick = enterDayDetail);
  if (/^G[135]$/.test(S.sid)) frame.querySelectorAll('.hlcard').forEach(card => card.onclick = enterDayDetail);
  if (SCREENS[S.sid].detail) frame.querySelectorAll('.appbar .iconbtn[aria-label="返回"]').forEach(button => {
    button.onclick = () => {
      S.sid = SCREENS[S.dayReturnSid] ? S.dayReturnSid : 'B3';
      delete S.dayReturnSid;
      save(); render();
    };
  });
  frame.querySelectorAll('.month-sort-toggle').forEach(button => button.onclick = () => {
    S.monthDescending = !S.monthDescending;
    save(); render();
  });
  frame.querySelectorAll('.foldhead').forEach(f => f.onclick = () => {
    S.sid = f.classList.contains('on') ? 'D1' : 'D2'; save(); render();
  });
  if (S.sid === 'E2'){
    frame.querySelectorAll('.pnav>.pn-btn').forEach((button, index) => button.onclick = () => {
      S.calendarMonth = (S.calendarMonth || 0) + (index === 0 ? -1 : 1);
      save(); render();
    });
    frame.querySelectorAll('.heat .cell[data-day]').forEach(cell => cell.onclick = () => {
      enterDayDetail();
    });
  }
  if (S.sid === 'E1'){
    frame.querySelectorAll('.cl-dot[data-day]').forEach(dot => dot.onclick = () => {
      const day = MONTH[Number(dot.dataset.day) - 1];
      const readout = frame.querySelector('.chart-readout');
      readout.innerHTML = `<strong>${day.date}</strong><span>总分 <b>${day.overallScore}</b></span><span>亲密度 <b>${day.intimacyScore}</b></span><span>情绪分 <b>${day.emotionScore}</b></span>`;
    });
  }
  frame.querySelectorAll('.lh-filter').forEach(f => f.onclick = () => {
    S.sid = SCREENS[S.sid].nav === 'pref' && /F8|F10|F11|F13|F14/.test(S.sid) ? 'F11' : 'F5';
    save(); render();
  });
  frame.querySelectorAll('.st').forEach(st => {
    if (!st.closest('.item')) return;
    st.onclick = (e) => { e.stopPropagation(); S.sid = 'F10'; save(); render(); };
  });
  // 点遮罩关闭浮层 → 回到底层屏（对应 barrierDismissible: true）
  frame.querySelectorAll('.scrim').forEach(sc => {
    sc.onclick = (e) => {
      if (e.target !== sc) return;
      const back = SCREENS[S.sid].back;
      if (back){ S.sid = back; save(); render(); }
    };
  });

}

/* ---------- 绑定顶栏与 Tweaks ---------- */
document.querySelectorAll('#themeSeg button').forEach(b => b.onclick = () => { S.theme = b.dataset.themeSet; save(); render(); });
document.querySelectorAll('#deviceSeg button').forEach(b => b.onclick = () => { S.device = b.dataset.deviceSet; save(); render(); });

const tw = {
  twCardState:['cardState', 'value'],
  twCover:    ['cover', 'value'],
  twRadius:   ['radius', 'value'],
  twDensity:  ['density', 'value'],
  twTexture:  ['texture', 'value'],
  twGrid:     ['grid', 'checked'],
  twSpec:     ['spec', 'checked']
};
Object.entries(tw).forEach(([id, [key, prop]]) => {
  const el = document.getElementById(id);
  el[prop] = S[key];
  el.oninput = () => {
    S[key] = prop === 'checked' ? el.checked : (typeof DEFAULTS[key] === 'number' ? +el.value : el.value);
    save(); render();
  };
});
document.getElementById('twReset').onclick = () => {
  const sid = S.sid, theme = S.theme, device = S.device;
  S = Object.assign({}, DEFAULTS, { sid, theme, device });
  Object.entries(tw).forEach(([id, [key, prop]]) => { document.getElementById(id)[prop] = S[key]; });
  save(); render();
};

document.getElementById('assumeBody').innerHTML = ASSUMPTIONS;
window.addEventListener('resize', fit);
buildNav();
/* 支持用地址直接落到指定屏：?sid=C9&device=phone&theme=PAPER_CALENDAR
   或 #sid=C9。只在启动时读一次，之后的状态仍由交互与 localStorage 管。
   用途是截图与对照，不改变正常打开时的默认落地屏。 */
(() => {
  const q = new URLSearchParams(location.search || location.hash.replace(/^#/, ''));
  const sid = q.get('sid');
  if (sid && SCREENS[sid]) S.sid = sid;
  const dev = q.get('device');
  if (dev && ['phone','tablet','desktop'].includes(dev)) S.device = dev;
  const th = q.get('theme');
  if (th && THEME_INFO[th]) S.theme = th;
})();
render();
