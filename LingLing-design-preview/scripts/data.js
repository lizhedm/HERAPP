/* ===========================================================
   data.js · 规则引擎 + 样例数据
   所有映射严格按《需求文档V1.1.md》实现，不自行发明阈值：
   · 5.1 综合关系分 = 亲密度×0.6 + 情绪分×0.4 → L1-L5
   · 7.1 日天气 12 级优先级判定（雾/雪优先于分数区间）
   · 8.1 高光触发与 5 级类型优先级
   · 9.4 30 情绪 → 6 色系，情绪分决定明度档
   =========================================================== */

/* ---------- 9.4 情绪 → 色系 ---------- */
const EMO_FAMILY = {
  warm:   { name:'暖黄系', label:'正向愉悦', list:['开心','兴奋','调皮','骄傲','期待'] },
  pink:   { name:'粉红系', label:'亲密爱意', list:['亲昵','宠溺','感动','感激','吃醋'] },
  green:  { name:'浅绿系', label:'平和治愈', list:['平静','治愈','释然','中性'] },
  blue:   { name:'浅蓝系', label:'低落忧郁', list:['低落','难过','委屈','失望','怀念'] },
  orange: { name:'橙红系', label:'激动愤怒', list:['生气','烦躁','焦虑','纠结'] },
  ash:    { name:'灰褐系', label:'疲惫冷淡', list:['无聊','疲惫','冷淡','尴尬','无奈','愧疚','惊讶'] }
};
const EMO_INDEX = {};
Object.entries(EMO_FAMILY).forEach(([k, v]) => v.list.forEach(e => EMO_INDEX[e] = k));

/* 色系基准（oklch 三要素），明度档按 9.4 的 4 档
   ---------------------------------------------------------------
   L 的四档取值不是随手挑的，是按「格子上要能放数字」反推出来的：
   情绪日历每个格子里都有日期数字，封面上有日期角标，所以每一档都必须
   能承载文字并过 AA。实测 oklch 的 L 在 0.56-0.64 这一段是死区 ——
   白字与深字在那里都只有 3.9-4.3，两边都过不了 4.5。
   所以四档避开死区，取 .44 / .535（配白字）| .685 / .79（配深字），
   墨色在 t1→t2 之间翻转（见 emoInk）。
   chroma 逐档递增（情绪分越高越鲜艳），但每档都压在该 L 的 sRGB
   色域边界内 —— 超界会被浏览器裁切，裁切后四档可能并到一起。
   实测：文字对比最低 4.85，相邻档可分度最低 1.46，24 个色全部 in-gamut。 */
const FAMILY_HUE = {
  warm:   { l:[.44,.535,.685,.79], c:[.048,.082,.112,.142], h:90  },
  pink:   { l:[.44,.535,.685,.79], c:[.046,.078,.108,.118], h:12  },
  green:  { l:[.44,.535,.685,.79], c:[.042,.072,.100,.128], h:150 },
  blue:   { l:[.44,.535,.685,.79], c:[.042,.068,.096,.108], h:243 },
  orange: { l:[.44,.535,.685,.79], c:[.072,.108,.142,.120], h:40  },
  ash:    { l:[.44,.535,.685,.79], c:[.014,.022,.032,.042], h:72  }
};
/** 情绪分 → 明度档：0-25 / 26-50 / 51-75 / 76-100 */
function emoTier(score){ return score >= 76 ? 3 : score >= 51 ? 2 : score >= 26 ? 1 : 0; }
/** 情绪类型 + 情绪分 → 颜色 */
function emoColor(type, score, shift = 0){
  const fam = EMO_INDEX[type] || 'ash';
  const g = FAMILY_HUE[fam];
  const t = Math.max(0, Math.min(3, emoTier(score) + shift));
  return `oklch(${(g.l[t] * 100).toFixed(1)}% ${g.c[t].toFixed(3)} ${g.h})`;
}
/** 该情绪色上应当用什么墨色。低两档用白字，高两档用深字 —— 翻转点是实测出来的 */
function emoInk(score, shift = 0){
  const t = Math.max(0, Math.min(3, emoTier(score) + shift));
  return t <= 1 ? 'oklch(99% 0 0)' : 'oklch(20% .015 65)';
}
/** 封面角标的材质：墨色 + 与之配对的贴片底色。
    贴片不给不透明色块 —— 那等于在插画四角各贴一张白纸，而封面是这套设计的主角。
    给半透明片，并让它跟着墨色走：白字配深片、深字配浅片。
    三处封面（日卡 B3/C1、高光卡 G1、主题瓦片 H2）必须取同一对值，
    否则主题预览与真实卡片会长得不一样，预览就失去意义。
    实测把情绪蒙层（15/15/45/30%）与顶部暗罩一并算进去后最低对比 8.65；
    若不给贴片、让墨色直接压在插画上，星图方案最低只有 1.60 —— 所以贴片是必需的，
    不是装饰。 */
function artVars(score){
  const ink = emoInk(score);
  const chip = ink === 'oklch(99% 0 0)' ? 'oklch(24% .02 265 / .5)' : 'oklch(100% 0 0 / .62)';
  return `--art-ink:${ink};--art-chip:${chip}`;
}
function emoFamilyOf(type){ return EMO_INDEX[type] || 'ash'; }
/** 封面等级 L1-L5 的示意色。三处图例（卡片墙 / C1 / H5）用同一个函数，
    避免图例与图例之间出现偏差。等级越高 → 越亮越饱和。 */
function levelColor(lv){
  return `oklch(${(46 + lv * 6.6).toFixed(1)}% ${(0.028 + lv * 0.022).toFixed(3)} 68)`;
}


/* ---------- 7.1 日天气判定 ---------- */
const WX = {
  PENDING:        { icon:'◌', name:'待评估' },
  FOG:            { icon:'≋', name:'雾' },
  SNOW:           { icon:'❄', name:'雪' },
  RAINBOW:        { icon:'◠', name:'彩虹' },
  SUNNY:          { icon:'☀', name:'晴' },
  PARTLY_CLOUDY:  { icon:'⛅', name:'多云' },
  CLOUDY:         { icon:'☁', name:'阴' },
  WINDY:          { icon:'≈', name:'大风' },
  LIGHT_RAIN:     { icon:'⋰', name:'小雨' },
  RAIN:           { icon:'☂', name:'中雨' },
  HEAVY_RAIN:     { icon:'⛆', name:'大雨' },
  THUNDERSTORM:   { icon:'⚡', name:'雷阵雨' }
};
/* ---------- 6.4 沟通比（V1.1 新增，替掉原先的置信度） ----------
   沟通比衡量当天对话的<b>双向程度</b>，与消息多少无关：少量但来回对等得高分，
   一方刷屏另一方零星回应得低分。客户端从 6.1 的 12 项互动统计本地算出，
   不是 AI 输出 —— 这一点对界面有后果：它和情绪分/亲密度不能并列摆在
   「AI 评估」标题下面，否则等于谎报数据来源。 */

/** 对等度 = 2 × min(甲,乙) ÷ (甲+乙) × 100。两值相等得 100，一方为 0 得 0。
    两值同时为 0 按 100 计 —— 「双方都没有这种行为」是对等的，不是单向的。 */
function parity(a, b){
  if (!a && !b) return 100;
  return Math.round(2 * Math.min(a, b) / (a + b) * 100);
}
/** 四个分项加权合成。不可用的分项剔除后<b>权重归一化</b>，
    而不是按 0 计入 —— 按 0 计会让「段数不足算不出发起对等」的短对话
    白扣 25 分，把「测不了」表达成「很单向」。 */
const BAL_W = { effort:.30, initiation:.25, response:.25, continuation:.20 };
function balanceOf(s){
  // 投入对等：条数对等度与字数对等度取<b>较低</b>的一个（6.4 口径）
  const effort = Math.min(parity(s.a, s.b), parity(s.wa, s.wb));
  const parts = { effort };
  // 发起对等：连续对话段数 ≥ 2 才可用
  if (s.segA + s.segB >= 2) parts.initiation = parity(s.segA, s.segB);
  // 响应对等：双方各至少 1 个段内回复间隔。间隔越短越积极，故取倒数比
  if (s.repA > 0 && s.repB > 0) parts.response = parity(1 / s.repA, 1 / s.repB);
  // 接续对等：双方各至少 1 条非段末消息
  if (s.ctA != null && s.ctB != null) parts.continuation = parity(s.ctA, s.ctB);
  let num = 0, den = 0;
  for (const k in parts){ num += BAL_W[k] * parts[k]; den += BAL_W[k]; }
  /* 返回的键名直接用日对象上的字段名，这样 Object.assign / 展开就能
     原样落到日数据上。原先返回 {balance, parts, stats} 要在每个调用点
     手工改名，改漏一处就是 undefined —— 而 undefined 在界面上会显示成
     空白而不是报错，属于不会被发现的那类错。 */
  return { balance: Math.round(num / den), balanceParts: parts, balanceStats: s };
}
/** 造一组自洽的双方互动量，再过一遍 balanceOf。
    多数日子应当偏对等（真实关系里单向是少数），主峰压在 60-95，
    并按概率留一档 40-60 的「略偏一方」，让热力图上有中间色。

    ⚠ 这里改了两版，两版都因为<b>分布有空洞</b>被实测打回：
    第一版只用 skew 调条数与段数，回复间隔和接续率各自独立随机 ——
      40-60 这档一天都没有，那两项（合计权重 0.45）把分数全拉回高位。
    第二版让 skew 贯穿四个分项，但 skew 自己是「两个桶」（.20-.30 / .40-.50），
      于是空洞只是<b>平移</b>到 60-80：条数对等度 = 2×弱侧占比×100，
      .30-.40 这段从未被生成，对应的 60-80 自然一个都没有。
    教训是同一个：注释声称有某一档、代码产不出那一档，比没有那一档更糟 ——
    看图的人会以为热力图的中间色已经验证过了。
    现在 skew 连续取 .20-.50，用幂次把密度压向「对等」那一端
    （真实关系里单向是少数），单向程度再线性驱动响应与接续的不对称。 */
function balanceSynth(rnd, msgCount){
  // 弱侧占比 .20-.50。幂次 1.7 让多数日子接近 .50（对等），少数滑向 .20（偏单向）
  const skew = .50 - Math.pow(rnd(), 1.7) * .30;
  const oneSided = (.50 - skew) / .30;        // 0 = 完全对等，1 = 最偏
  const a = Math.max(1, Math.round(msgCount * (1 - skew)));
  const b = Math.max(1, msgCount - a);
  const per = 14 + rnd() * 9;
  const segs = Math.max(2, Math.round(3 + rnd() * 6));
  const segA = Math.max(1, Math.round(segs * (1 - skew)));
  const base = 1.3 + rnd() * 3.2;
  return balanceOf({
    a, b,
    wa: Math.round(a * per * (.95 + rnd() * .25)),
    wb: Math.round(b * per * (.80 + rnd() * .25)),
    segA, segB: Math.max(1, segs - segA),
    // 越偏单向，弱侧回得越慢、越少被接话 —— 单向不会只单向一个维度
    repA: base, repB: base * (1 + oneSided * (2.2 + rnd() * 2.4)),
    ctA: .46 + rnd() * .34,
    ctB: (.46 + rnd() * .34) / (1 + oneSided * (.9 + rnd() * .8))
  });
}

/** 四个分项的中文名与「偏低时的人话解释」。
    文案落在<b>观察到的行为</b>上，不说「投入对等度偏低」这种把指标名
    念一遍的话 —— 用户要的是「发生了什么」，不是「哪个指标不好看」。 */
const BAL_NAME = {
  effort:       { name:'投入对等', why:'一方的消息条数与字数明显更多' },
  initiation:   { name:'发起对等', why:'多数话题都由同一方开启' },
  response:     { name:'响应对等', why:'一方回得快，另一方回得慢' },
  continuation: { name:'接续对等', why:'一方的话常常没有被接下去' }
};
/** 取四个分项里最低的那一项作为原因。
    「偏单向」本身是结论，再重复一遍等于没解释。 */
function balanceReason(d){
  const p = d.balanceParts || {};
  let lo = null;
  for (const k in p) if (!lo || p[k] < p[lo]) lo = k;
  if (!lo) return '';
  return `主要来自「${BAL_NAME[lo].name}」偏低（${p[lo]}）：${BAL_NAME[lo].why}。`;
}

/** 7.1 天气综合分 = 总分×0.4 + 情绪分×0.25 + 亲密度×0.15 + 沟通比×0.2，四舍五入。
    ⚠ V1.1 改了权重：原先是 总分×0.5 + 情绪分×0.3 + 亲密度×0.2（三项）。
    沟通比进来占 0.2，其余三项等比让位 —— 不是在旧式子后面追加一项，
    所以同一组分数在新旧规则下天气可能不同，设计稿里的天气分布会整体位移。

    沟通比缺失（消息 < 4 条）时按剩余三项权重归一化：
      天气综合分 = (总分×0.4 + 情绪分×0.25 + 亲密度×0.15) ÷ 0.8
    归一化而不是按 0 计 —— 按 0 计会让「消息太少算不出沟通比」的日子
    一律掉到雷阵雨，把「没数据」误表达成「关系很差」。

    与封面综合关系分（亲密度×0.6 + 情绪分×0.4）独立计算，互不替代。
    对应 DayWeather.score —— 存的是天气综合分，不是总分。 */
function weatherScore(d){
  const base = d.overallScore * .4 + d.emotionScore * .25 + d.intimacyScore * .15;
  if (d.balance == null) return Math.round(base / .8);
  return Math.round(base + d.balance * .2);
}
/** 按 7.2 优先级依次判定，前一条命中即停止 */
function dayWeather(d){
  if (!d || d.unsync || !d.eval || ['NOT_SYNCED','PENDING','RUNNING','FAILED'].includes(d.status)) return 'PENDING';
  if (!d.msgCount) return 'PENDING';                      // 7.2 第 1 条新增：消息条数为 0 也算待评估
  if (d.balance != null && d.balance < 40) return 'FOG';  // 7.2 第 2 条：缺失不触发雾，只触发归一化
  if (d.msgCount < 10 && d.emotionScore >= 50) return 'SNOW';
  return scoreWeather(weatherScore(d));   // 第 4 条起用天气综合分，不是总分
}
/** 7.2 第 4-12 条纯分数区间；周/月天气复用（不应用雾与雪） */
function scoreWeather(s){
  if (s >= 95) return 'RAINBOW';
  if (s >= 85) return 'SUNNY';
  if (s >= 75) return 'PARTLY_CLOUDY';
  if (s >= 65) return 'CLOUDY';
  if (s >= 55) return 'WINDY';
  if (s >= 45) return 'LIGHT_RAIN';
  if (s >= 35) return 'RAIN';
  if (s >= 25) return 'HEAVY_RAIN';
  return 'THUNDERSTORM';
}

/* ---------- 5.1 封面等级 ---------- */
/** 综合关系分 = 亲密度×0.6 + 情绪分×0.4 */
function relScore(intimacy, emotion){ return Math.round(intimacy * 0.6 + emotion * 0.4); }
function coverLevel(score){
  return score >= 81 ? 5 : score >= 61 ? 4 : score >= 41 ? 3 : score >= 21 ? 2 : 1;
}
const LEVEL_NOTE = { 1:'低亲密低情绪', 2:'偏弱', 3:'平稳', 4:'亲近', 5:'高亲密高情绪' };

/* ---------- 5.2 封面池内变体 CoverVariant（文档 V1.1 新增的第二级寻址） ----------
   原先封面只按等级分 5 池。现在改成两级寻址：
     等级 L1-L5 决定主池，池内变体 V1-V4 决定子池，日期哈希在子池内轮换。
     选图表达式 pool[等级][变体][日期哈希 % 子池张数]。

   变体由「亲密度档中值 − 情绪档中值」的差值决定 —— 也就是说，
   同一个综合关系分下，情绪和亲密度谁更高会换一套画面取向。
   这对视觉设计是有后果的：封面不再只有「关系好不好」一个维度，
   还有「这份关系此刻偏情绪还是偏陪伴」。插画位的编号要能看出这一点，
   否则美术拿到的仍然是 5 池需求。 */
const D_MID = { 1:10, 2:30, 3:50, 4:70, 5:90 };   // 亲密度档中值
const E_MID = { 1:13, 2:38, 3:63, 4:88 };          // 情绪档中值
const VARIANT_NOTE = {
  1:{ key:'V1', name:'情绪张力', note:'情绪显著高于亲密度' },
  2:{ key:'V2', name:'轻快',     note:'情绪略高于亲密度' },
  3:{ key:'V3', name:'陪伴',     note:'亲密度略高于情绪' },
  4:{ key:'V4', name:'静默相处', note:'亲密度显著高于情绪' }
};
/** 亲密度档 D1-D5：0-20 / 21-40 / 41-60 / 61-80 / 81-100 */
function intimacyTier(v){ return v >= 81 ? 5 : v >= 61 ? 4 : v >= 41 ? 3 : v >= 21 ? 2 : 1; }
/** 情绪档 E1-E4：0-25 / 26-50 / 51-75 / 76-100 */
function emotionTier(v){ return v >= 76 ? 4 : v >= 51 ? 3 : v >= 26 ? 2 : 1; }
/** 池内变体 V1-V4：差值 = 亲密度档中值 − 情绪档中值 */
function coverVariant(intimacy, emotion){
  const diff = D_MID[intimacyTier(intimacy)] - E_MID[emotionTier(emotion)];
  if (diff <= -25) return 1;
  if (diff < 0)    return 2;
  if (diff < 25)   return 3;
  return 4;
}
/* 20 个子池里有 2 个在算术上不可达：综合关系分由亲密度与情绪分推导，
   L1（分≤20）要求两者都很低，不可能出现「亲密度远高于情绪」的 V4；
   L5（分≥81）同理不可能出现 V1。文档说明美术只排产 18×5=90 张，
   这两格代码按默认占位封面兜底。规则屏要把这两格画成不可达，
   否则看图的人会以为美术漏了 10 张。 */
function variantReachable(level, variant){
  return !((level === 1 && variant === 4) || (level === 5 && variant === 1));
}

/* ---------- 8.1 高光判定 ---------- */
function isHighlight(d){
  if (!d.eval) return false;
  return (d.overallScore >= 85 && d.emotionScore >= 70) || d.overallScore >= 90;
}
function highlightType(d){
  if (!isHighlight(d)) return null;
  if (d.overallScore >= 90 && d.emotionScore >= 85 && d.intimacyScore >= 85) return '综合高光';
  if (d.intimacyScore >= 90) return '高亲密';
  if (d.emotionScore >= 90) return '高情绪';
  if ((d.funMoments || 0) >= 2) return '有趣对话';
  return '高总分';
}

/* ---------- 样例数据生成 ----------
   说明：这是演示用的确定性伪随机数据（固定种子），不是真实用户数据，
   用于验证色彩分布与版式在真实密度下的表现。真机数据来自同步的日文件。
*/
function mulberry(seed){
  return function(){
    seed |= 0; seed = seed + 0x6D2B79F5 | 0;
    let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}
const ALL_EMO = Object.keys(EMO_INDEX);

/** 生成某月的日数据（2026-03，31 天，含降级/未同步/无消息等边界态） */
function buildMonth(year, month, seed){
  const rnd = mulberry(seed);
  const days = new Date(year, month, 0).getDate();
  const out = [];
  for (let i = 1; i <= days; i++){
    const r = rnd();
    /* 边界态按线框图 C4/C5 的三种空总结情形逐一构造：
         月末 3 天 未同步   → 「这天还没有同步」
         8 日      评估失败 → 「总结生成失败」
         23 日     评估进行中 → 「今天还没有总结」+ 评估进行中提示
       另外两个边界用来打开沟通比的两条分支（V1.1 替掉了原先的置信度）：
         19 日 沟通比 < 40  → 天气强制为雾，日详情出「这天的对话偏单向」
         26 日 消息 < 4 条  → 沟通比<b>缺失</b>，显示「--」，天气走三项归一化
       两者必须分开造：低沟通比和沟通比缺失在界面上是完全不同的两种表达，
       合成一个样例就会漏测其中一个。 */
    const unsync = i > days - 3;
    const running = i === 23;
    const missing = i === 8;
    const oneWay = i === 19;    // 偏单向：消息不少，但一方明显更投入，下面据此构造悬殊的双方互动量
    const tooFew = i === 26;    // 样本不足：总条数 < 4，沟通比按 6.4 最小样本量规则缺失
    // 刻意拉开分布，让 L1-L5 五档与 6 个色系都在一屏内出现，
    // 否则无法判断封面色阶与热力图在真实密度下的区分度
    const base = 16 + Math.round(Math.pow(rnd(), .58) * 82);
    /* tooFew 那天的情绪分必须压到 50 以下，否则 7.2 的雪（优先级 3，条件
       「消息 < 10 且情绪分 ≥ 50」）会先命中 —— 而缺失沟通比的日子必然
       消息 < 4 < 10，于是雪永远抢在前面，weatherScore 的三项归一化分支
       在界面上<b>一天都走不到</b>。实测它确实被雪挡住了（day26 → SNOW）。
       归一化是 V1.1 新写的规则，不能只存在于代码里没人看得见。 */
    const emotionScore = tooFew
      ? 38 + Math.round(rnd() * 8)
      : Math.max(3, Math.min(100, base + Math.round((rnd() - .45) * 38)));
    const intimacyScore = Math.max(3, Math.min(100, base + Math.round((rnd() - .45) * 30)));
    const overallScore = Math.max(0, Math.min(100, Math.round(base * .56 + emotionScore * .22 + intimacyScore * .22)));
    const msgCount = tooFew ? 3 : oneWay ? 46 : (rnd() < .12 ? 4 + Math.round(rnd() * 5) : 24 + Math.round(rnd() * 190));
    /* 沟通比不直接取随机数，而是先造双方的互动量、再按 6.4 的对等度公式算出来。
       这一步看着绕，但界面上要同时出现「沟通比 34」和「她 41 条 / 我 5 条」，
       两个数必须自洽 —— 随机给一个 34 再随机给一组条数，日详情里
       就会出现「双方条数差不多，但沟通比很低」的自相矛盾画面。 */
    /* 这组数不是随手填的：要让合成结果<b>刚好落在 40 以下</b>而不是贴地板。
       第一版填 41:5 / 1180:62 算出 15 分，四个分项全在 10-26 —— 那是
       「几乎完全没回应」，做样例反而失真：真实的偏单向日子是一方明显更投入、
       另一方还在回，不是一方彻底消失。按 34 分这档配，四个分项分布也更可读。 */
    const bal = oneWay
      ? balanceOf({ a:41, b:13, wa:900, wb:160, segA:9, segB:2, repA:1.8, repB:9.0, ctA:.62, ctB:.16 })
      : balanceSynth(rnd, msgCount);
    const balance = tooFew ? null : bal.balance;   // 6.4 最小样本量：< 4 条时缺失，不是 0
    const type = ALL_EMO[Math.floor(rnd() * ALL_EMO.length)];
    const d = {
      date: `${year}-${String(month).padStart(2,'0')}-${String(i).padStart(2,'0')}`,
      day: i,
      unsync,
      eval: !unsync && !missing && !running,
      status: unsync ? 'NOT_SYNCED' : missing ? 'FAILED' : running ? 'RUNNING' : 'SUCCESS',
      emotionType: type,
      emotionScore, intimacyScore, overallScore, msgCount,
      // DayBalance：合成值 + 四个分项各自留存，日详情据此说明「为什么这天偏低」
      balanceParts: bal.balanceParts, balanceStats: bal.balanceStats,
      balance,   // 注意要放在展开的分项之后：tooFew 那天要用 null 覆盖掉算出来的值
      funMoments: rnd() < .3 ? 2 : rnd() < .6 ? 1 : 0,
      favorite: rnd() < .13,
      note: rnd() < .11,
      summary: SUMMARIES[Math.floor(rnd() * SUMMARIES.length)],
      // 4.6：用户编辑过的总结优先展示并打「已编辑」标，未编辑打「AI」
      srcEdited: rnd() < .22
    };
    // 评估进行中 / 失败 / 未同步：评估结果字段一律清空，避免出现「有分数但无评估」的矛盾态
    if (!d.eval){ d.emotionScore = 0; d.intimacyScore = 0; d.overallScore = 0; }
    /* 沟通比不跟着评估结果一起清空：它是本地算的，与 AI 评估相互独立。
       评估失败/进行中的那天，只要消息已落盘，沟通比照样成立并照样显示 ——
       这正是 D3/D8 里「评估失败但互动统计可用」那句话的数据依据。
       未同步是另一回事：没有消息就没有基础数据，此时才真正缺失。 */
    if (unsync){ d.msgCount = 0; d.balance = null; d.balanceParts = {}; }
    d.rel = relScore(d.intimacyScore, d.emotionScore);
    d.level = coverLevel(d.rel);
    d.weather = dayWeather(d);
    d.highlight = isHighlight(d);
    d.hlType = highlightType(d);
    out.push(d);
  }
  return out;
}

/** 玻璃方案壁纸：取当月出现频次最高的三个情绪色系做三团柔光。
    壁纸因此是「这个月过得怎么样」的可视化，不是随机挑的好看背景。 */
function monthWallpaper(days){
  const tally = {};
  days.filter(d => d.eval).forEach(d => {
    const f = emoFamilyOf(d.emotionType);
    tally[f] = (tally[f] || 0) + 1;
  });
  const top = Object.entries(tally).sort((a, b) => b[1] - a[1]).slice(0, 3).map(e => e[0]);
  while (top.length < 3) top.push('ash');
  /* 光团取色带最低档（深、饱和）。原先取第 1 档，光团中心亮到 rgb(127,57,68)，
     深色玻璃面板压上去后被抬进中灰区，白字与深字两头都不达标。
     壁纸必须比它上面的任何材质更暗 —— 这是「白字 + 深材质」成立的前提。 */
  return top.map(f => {
    const g = FAMILY_HUE[f];
    return `oklch(${(g.l[0] * 100).toFixed(1)}% ${(g.c[2] * 0.9).toFixed(3)} ${g.h})`;
  });
}

/* ===========================================================
   以下为 60 屏所需的扩展数据。全部按文档字段命名，便于对照实现。
   =========================================================== */

/* ---------- 14.26 主题枚举（12.2） ---------- */
const THEMES = [
  { id:'PAPER_CALENDAR', name:'纸月历', feat:'米白纸张 · 细网格 · 衬线标题' },
  { id:'STAR_MAP',       name:'星图',   feat:'深蓝夜空 · 星点连线' },
  { id:'COLOR_FIELD',    name:'色域',   feat:'纯白底 · 情绪色块铺满' },
  { id:'FROSTED_GLASS',  name:'磨砂玻璃', feat:'封面模糊 · 半透明面板' }
];

/* ---------- 3.x 同步状态枚举 ---------- */
const SYNC_STAGES = [
  ['请求 manifest', 'done'], ['比对本地版本', 'done'],
  ['拉取日文件 30/30', 'done'], ['本地统计', 'done'], ['AI 评估 12/30', 'run']
];
const FAILED_DATES = [
  { date:'11-05', reason:'请求超时' },
  { date:'11-08', reason:'服务端错误' },
  { date:'11-09', reason:'请求超时' }
];

/* ---------- B1 年视图 / B2 月份宫格 ---------- */
const YEARS = [
  { year:2026, months:3,  days:62,  avg:78, intimacy:81 },
  { year:2025, months:12, days:340, avg:74, intimacy:76 }
];
/** B2：12 格宫格。无记录月为禁用态，有记录月按天气综合分均值映射月天气 */
function yearMonths(year){
  const seeded = { 1:[31,82], 2:[28,76], 3:[30,68], 11:[13,88] };
  return Array.from({ length: 12 }, (_, i) => {
    const m = i + 1, s = seeded[m];
    return s
      ? { m, days:s[0], avg:s[1], weather: scoreWeather(s[1]), empty:false }
      : { m, empty:true };
  });
}

/* ---------- 12.3 显示偏好（UserPreference 默认值见 13.x） ---------- */
const PREF_DEFAULT = {
  theme:'PAPER_CALENDAR', cardDefaultState:'COVER',
  trendMetric:'OVERALL_SCORE', trendGranularity:'MONTH',
  curveOverlay:false, statsExpanded:false
};

/* ---------- 8.1 高光类型 5 级优先级 ---------- */
const HL_TYPES = [
  { id:'ALL',       name:'全部' },
  { id:'OVERALL',   name:'综合高光', rule:'总分≥90 且情绪≥85 且亲密≥85' },
  { id:'INTIMACY',  name:'高亲密',   rule:'亲密度≥90' },
  { id:'EMOTION',   name:'高情绪',   rule:'情绪分≥90' },
  { id:'FUN',       name:'有趣对话', rule:'有趣内容≥2 条' },
  { id:'SCORE',     name:'高总分',   rule:'其余达标情况' }
];

/* ---------- 10.x 喜好档案 ---------- */
const PREF_CATS = ['饮食','饮品','甜点','音乐','影视','动漫','游戏','书籍','运动','旅行','习惯','其他'];
const PREF_CATS_CUSTOM = ['手冲咖啡','露营装备'];
const MUTUAL = ['共同喜欢','共同不喜欢','TA 喜欢我不喜欢','待确认','独立喜好'];
const PREFS = [
  { name:'草莓蛋糕',   like:1, cat:'甜点', star:5, mutual:'共同喜欢',   gift:true,  img:true },
  { name:'香菜',       like:0, cat:'饮食', star:5, mutual:'独立喜好',   gift:false, img:false, danger:true },
  { name:'宫崎骏电影', like:1, cat:'影视', star:4, mutual:'共同喜欢',   gift:false, img:true },
  { name:'手冲咖啡',   like:1, cat:'饮品', star:4, mutual:'TA 喜欢我不喜欢', gift:true, img:false },
  { name:'爵士乐',     like:1, cat:'音乐', star:3, mutual:'待确认',     gift:false, img:false },
  { name:'恐怖片',     like:0, cat:'影视', star:3, mutual:'共同不喜欢', gift:false, img:false },
  { name:'露营',       like:1, cat:'旅行', star:4, mutual:'共同喜欢', gift:true, img:true },
  { name:'早起',       like:0, cat:'习惯', star:2, mutual:'独立喜好',   gift:false, img:false }
];

/* ---------- 11.x 礼物清单 ---------- */
const GIFT_STATES = ['想法','待购买','已购买','已送出','已收到','已取消','已归档'];
const GIFT_STATE_KEY = { '想法':'idea','待购买':'tobuy','已购买':'bought','已送出':'given','已收到':'received','已取消':'cancel','已归档':'archived' };
/* 样例礼物。每个字段的取值都必须是文档第 14 章的<b>合法枚举值</b> ——
   自己编一个看起来差不多的值，开发照着设计稿做下拉选项时就会多出一个脏值。
   核验探针 __conform.js 发现过三处：
     budget '1000+' 与 '<100'   → 文档 14.11 是 0-100 / 100-500 / 500-1000 / 1000-5000 / 5000+
     occ '纪念日'                → 文档 14.8 分「恋爱纪念日」与「结婚纪念日」两项，没有笼统的「纪念日」
   同时补一条 lv '重大' 的样例：GiftLevel 有 MAJOR 这一档，
   而原来 5 条样例最高只到「大」，等级字段的视觉上限在设计稿里从没出现过。 */
const GIFTS_RAW = [
  { name:'草莓蛋糕', st:'想法',   cat:'日常小礼物',   lv:'小',   occ:'生日',       pr:'高', plan:'12-20', budget:'100-500',   src:'草莓蛋糕' },
  { name:'蓝牙耳机', st:'已购买', cat:'实用礼物',     lv:'中',   occ:'恋爱纪念日', pr:'中', plan:'12-25', budget:'500-1000',  src:'无线耳机' },
  { name:'对戒',     st:'想法',   cat:'纪念日大礼物', lv:'重大', occ:'结婚纪念日', pr:'高', plan:'03-14', budget:'5000+',     src:null },
  { name:'手冲壶',   st:'已送出', cat:'定制礼物',     lv:'中',   occ:'日常',       pr:'低', sent:'11-08', budget:'100-500',   src:'手冲咖啡' },
  { name:'羊绒围巾', st:'待购买', cat:'实用礼物',     lv:'大',   occ:'生日',       pr:'高', plan:'12-20', budget:'1000-5000', src:null },
  { name:'电影票',   st:'已收到', cat:'日常小礼物',   lv:'小',   occ:'日常',       pr:'低', sent:'10-30', budget:'0-100',     src:'宫崎骏电影' }
];
/* 列表头写着「按计划日期升序，无计划日期排最后」，那数据就必须真的是这个顺序。
   原先手写的顺序并不满足它 —— 羊绒围巾(12-20) 排在无计划日期的手冲壶后面。
   这种「标注的排序规则和实际顺序不一致」比配色错更隐蔽：
   看图的人会以为规则是别的，开发照着图实现就会写出另一套排序。
   改成按文档 11.3 的规则排一遍，顺序由规则产生而不是靠手排对齐。
   计划日期是 MM-DD 字符串，同年内可直接字典序比较。 */
const GIFTS = GIFTS_RAW.slice().sort((a, b) => {
  if (!a.plan && !b.plan) return 0;      // 都无计划日期：保持原序（文档说按更新时间降序，样例不建模更新时间）
  if (!a.plan) return 1;                 // 无计划日期排最后
  if (!b.plan) return -1;
  return a.plan.localeCompare(b.plan);
});
/* 按名字取样例，不用下标。
   下标会随排序和增删条目而变，而「喜好详情里关联的那个礼物」
   指的是草莓蛋糕这一条具体内容，不是「列表第一条」—— 用下标表达
   就等于把内容依赖写成了位置依赖，加一条数据就会指错。 */
function giftBy(name){
  const g = GIFTS.find(x => x.name === name);
  if (!g) throw new Error('样例礼物不存在: ' + name);
  return g;
}
const GIFTS_ARCHIVED = [
  { name:'限量手办',   st:'已取消', cat:'收藏品',   lv:'大', occ:'生日', note:'已下架',       back:'想法' },
  { name:'去年的围巾', st:'已归档', cat:'实用礼物', lv:'小', occ:'生日', note:'已送出 2025-12-24', back:'已送出' }
];

/* 占位文案：短句化的「一句话总结」样例。真实内容由 AI 生成并可被用户覆写。 */
const SUMMARIES = [
  '聊了旅行计划，互相分享了很多期待',
  '她说今天加班到很晚，听起来很累',
  '一起复盘了周末看的那部电影',
  '互相吐槽表情包，笑到停不下来',
  '讨论搬家的事，意见不太一致',
  '只是互道早晚安，话不多',
  '她分享了新学的那首钢琴曲',
  '为晚饭吃什么争执了几句，很快和好',
  '聊到小时候的事，突然很怀念',
  '确定了下个月的生日安排',
  '她今天心情不好，多听她说了会儿',
  '一起看球赛直播，节奏很热闹'
];

/* ---------- 8.6 / 8.7 纪念日 ----------
   纪念日是时间墙标签（B5）与时间线（G6）的<b>唯一数据源</b>：
   增删改一处，两处同时变。所以这里只存一份 ANNIVERSARIES，
   标签色、倒数文案、时间线条目全部由它派生 —— 绝不各屏各写一份样例，
   否则改了结婚纪念日的日期而漏改某屏，图上就会出现两个不一样的倒数。

   「今天」取 2026-12-01（周二）。与 C10 当天卡片、G9 选择日期弹窗
   对齐：那天是本月的 1 号、且落在星期二，G9 的日历网格因此恰好
   一前导（上月 30）+ 本月 1-31 + 三尾随（下月 1-3），与线框图逐格一致。
   所有倒数文案从这一个日期算，不手填 —— 手填的「距离还有 N 天」
   早晚会和真实相减对不上。 */
const ANNV_TODAY = new Date(2026, 11, 1);   // 2026-12-01
/* 预置调色板：按创建顺序轮转取色，同一纪念日永远同色、不同纪念日不同色。
   一对 bg/fg：bg 取高明度低饱和、fg 取同色相低明度，配成一对保证浅底标签的
   对比度 ≥ 4.5（时间线卡、B5 图例这些落在浅色内容面上的标签用）。
   dot：独立的一档「中间调高饱和」色，专门给压在插画上的小圆点用 ——
   L 取 .58~.72、C 取 .15~.19，落在浅封面（白片）与深封面（深片）上都能看清，
   而 bg 的高明度在深封面上会发灰、fg 的低明度在深片上会糊掉，都不能胜任。 */
const ANNV_PALETTE = [
  { bg:'oklch(92% .055 12)',  fg:'oklch(42% .15 15)',  dot:'oklch(60% .19 18)'  },  // 红
  { bg:'oklch(92% .06 150)',  fg:'oklch(40% .12 155)', dot:'oklch(60% .15 152)' },  // 绿
  { bg:'oklch(93% .075 90)',  fg:'oklch(44% .11 72)',  dot:'oklch(72% .15 78)'  },  // 黄
  { bg:'oklch(92% .055 243)', fg:'oklch(42% .13 245)', dot:'oklch(60% .15 248)' },  // 蓝
  { bg:'oklch(92% .05 300)',  fg:'oklch(42% .12 300)', dot:'oklch(60% .16 300)' },  // 紫
  { bg:'oklch(92% .06 40)',   fg:'oklch(44% .13 40)',  dot:'oklch(66% .17 48)'  }   // 橙
];
const REPEAT_LABEL = { none:'不重复', weekly:'每周', monthly:'每月', yearly:'每年' };
/* 同一个纪念日年年同色 → 颜色由创建下标决定并存进数据，而不是每次现算。
   样例覆盖四种重复类型 + 农历录入，G10 列表四项正好各占一行、口径互不重复。 */
const ANNIVERSARIES = [
  { id:'anniv-1', name:'恋爱三周年',   date:'2026-12-13', lunar:false, repeat:'yearly',  every:1 },
  { id:'anniv-2', name:'结婚纪念日',   date:'2026-11-28', lunar:false, repeat:'yearly',  every:1 },
  { id:'anniv-3', name:'初次见面',     date:'2026-10-01', lunar:true,  repeat:'none',    every:1 },
  { id:'anniv-4', name:'每月纪念',     date:'2026-12-09', lunar:false, repeat:'monthly', every:1 }
].map((a, i) => Object.assign(a, { color:i }));
function annvByName(name){
  return ANNIVERSARIES.find(a => a.name === name) || { name, color:0 };
}
function annvColorOf(a){
  return ANNV_PALETTE[(a.color || 0) % ANNV_PALETTE.length];
}
/* 目标日与今天的整数天差。未来为正、过去为负。按本地日 0 点相减，
   避免时分带来的半日误差。 */
function annvDayDiff(dateStr){
  const [y, m, d] = dateStr.split('-').map(Number);
  return Math.round((new Date(y, m - 1, d) - ANNV_TODAY) / 86400000);
}
function annvDeltaText(delta){
  return delta >= 0 ? `距离还有 ${delta} 天` : `已过 ${-delta} 天`;
}
function annvDateLabel(dateStr){
  const [, m, d] = dateStr.split('-').map(Number);
  return `${m}月${String(d).padStart(2, '0')}日`;
}
/* 列表行 / 卡片的副标题：目标日（或「每月」）· 农历 · 重复 · 倒数。
   规则：日期为不重复且已过时，只表达「过去发生」，不再显示「已过 N 天」
   （不重复的过去日没有「倒数」意义，显示正数反而像还在等）。 */
function annvMeta(a){
  const delta = annvDayDiff(a.date);
  const parts = [];
  parts.push(a.repeat === 'monthly' ? '每月' : annvDateLabel(a.date));
  if (a.lunar) parts.push('农历');
  if (a.repeat !== 'monthly') parts.push(REPEAT_LABEL[a.repeat]);
  if (!(a.repeat === 'none' && delta < 0)) parts.push(annvDeltaText(delta));
  return parts;
}

/* 时间线样例（G6）。只列「有备注或有纪念日」的日期，未来纪念日在上。
   倒数字段 delta 直接存算好的值，渲染时复用 annvDeltaText；
   底部那条备注同时带一个已过的纪念日，用来演示「同一天合并为一个日期分组」。 */
const TIMELINE = [
  { id:'tl-1', kind:'annv', name:'恋爱三周年', dateLabel:'12月13日', delta:12 },
  { id:'tl-2', kind:'note', dateLabel:'11月20日', text:'今天一起去看了新开的书店，聊了很多。' },
  { id:'tl-3', kind:'note', dateLabel:'11月03日', text:'说了很多心里话。',
    annv:{ name:'结婚纪念日', delta:-3 } }
];
