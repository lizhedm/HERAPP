/* ===========================================================
   E 组 · 趋势（4 屏）
   E1 曲线 · E2 情绪日历 · E3 情绪色系速查 · E4 无数据
   ---------------------------------------------------------------
   E1 / E2 是 Tab 切换，不是两个页面（文档明确）。
   =========================================================== */

const G_E = '趋势';

function trendTabs(cur){
  return `<div class="tabs">
    <button class="${cur === 0 ? 'on' : ''}">曲线</button>
    <button class="${cur === 1 ? 'on' : ''}">情绪日历</button>
  </div>`;
}

reg({
  sid:'E1', title:'趋势 · 曲线 Tab', nav:'trend', group:G_E,
  note:'指标三选（可叠加）· 粒度周/月/年（无日粒度）。点选后在图框顶部独立读数区展示日期与指标，绘图区在下方，不遮挡折线数据点。',
  build(ctx){
    const data = MONTH.map(d => d.eval ? d.overallScore : null);
    const emo  = MONTH.map(d => d.eval ? d.emotionScore : null);
    const inti = MONTH.map(d => d.eval ? d.intimacyScore : null);
    const hls  = MONTH.map((d, i) => d.highlight ? i : -1).filter(i => i >= 0);
    const gaps = MONTH.filter(d => !d.eval).length;
    const labels = MONTH.map((d, i) => (i % 5 === 0 || i === MONTH.length - 1) ? d.day : '');
    const w = ctx.device === 'phone' ? 322 : 560;
    return appBar({ title:'趋势', large:true })
      + trendTabs(0)
      + periodNav({ label:'2026 年 3 月', sub:`${wxIcon(MONTH_WX, { size:13 })} ${WX[MONTH_WX].name} · 月粒度` })
      + `<div class="content">
        <div class="ctrls">
          <div class="ctrl-row">
            <span class="ctrl-k">指标</span>
            <div class="chips">
              <span class="chip on">总分</span><span class="chip on">亲密度</span><span class="chip">情绪分</span>
            </div>
          </div>
          <div class="ctrl-row">
            <span class="ctrl-k">粒度</span>
            ${segIn(['周','月','年'], 1)}
          </div>
        </div>
        <div class="chartbox">
          <div class="chart-readout" aria-live="polite">点选数据点查看读数</div>
          ${lineChart([{ data }, { data:inti }, { data:emo }], { w, h:ctx.device === 'phone' ? 152 : 190, labels, highlights:hls, area:true })}
          <div class="legend" style="margin-top:9px; flex-wrap:wrap; gap:11px">
            <span class="a"><i style="background:var(--primary)"></i>总分</span>
            <span class="b"><i style="background:var(--secondary)"></i>亲密度</span>
            <span><i style="background:var(--tertiary)"></i>情绪分</span>
            <span><i style="border-radius:50%;background:var(--primary)"></i>高光日 ${hls.length}</span>
            <span><i style="background:transparent;border-top:1.5px dashed var(--outline);height:0"></i>缺评估断开 ${gaps}</span>
          </div>
          <span class="wspec abs">CustomPaint</span>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">数据点的去向</h3>
          <dl class="cmp">
            <div><dt>周粒度</dt><dd>一个点 = 一天 → 日详情</dd></div>
            <div><dt>月粒度</dt><dd>一个点 = 一周 → 该周起始日所属月份的月视图，自动滚到该周第一张卡片（B4）</dd></div>
            <div><dt>年粒度</dt><dd>一个点 = 一月 → 该月月视图（B3）</dd></div>
          </dl>
          <p class="hint">缺评估的日期曲线<b>断开</b>，不连线也不补零——补零会让一段空白看起来像关系崩了。进行中日期同样不计入。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'E2', title:'趋势 · 情绪日历 Tab', nav:'trend', group:G_E,
  note:'固定 7 列，每次只显示一个整月，前后按钮各切换一个月。月初月末留空位，有记录的日期叠加关系天气图标；点击日期进日详情。',
  build(ctx){
    const date = new Date(2026, 2 + (ctx.calendarMonth || 0), 1);
    const year = date.getFullYear(), month = date.getMonth();
    const dayCount = new Date(year, month + 1, 0).getDate();
    const days = year === 2026 && month === 2 ? MONTH : Array.from({ length:dayCount }, (_, i) => ({
      day:i + 1, date:`${year}-${String(month + 1).padStart(2, '0')}-${String(i + 1).padStart(2, '0')}`, record:false
    }));
    const firstWeekday = (date.getDay() + 6) % 7;
    return appBar({ title:'趋势', large:true })
      + trendTabs(1)
      + periodNav({ label:`${year} 年 ${month + 1} 月`, sub:'情绪类型决定色系 · 情绪分决定明度' })
      + `<div class="content">
        <div class="chartbox">
          ${heatCalendar(days, firstWeekday)}
          <span class="wspec abs">GridView · 7 列</span>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">色系图例 <b>6 系 / 30 情绪</b></h3>
          ${heatLegend()}
          <button class="btn text">查看完整映射表 ${ic('chevR', { size:14 })}</button>
        </div>
        <div class="card flat">
          <h3 class="sec-ttl">明度 4 档</h3>
          <div class="tierscale">${[[76,100],[51,75],[26,50],[0,25]].map(([a, b], i) => {
            const g = FAMILY_HUE.warm, t = 3 - i;
            return `<div class="ts-row">
              <i style="background:oklch(${(g.l[t]*100).toFixed(1)}% ${g.c[t]} ${g.h})"></i>
              <b class="num">${a}-${b}</b>
              <span>${['最鲜艳','中高','中低','最灰暗'][i]}</span>
            </div>`;
          }).join('')}</div>
          <p class="hint">以暖黄系为例。颜色越鲜艳明亮代表情绪越好，越灰暗代表越差——与用户直觉一致。映射关系通过配置文件可调整。</p>
        </div>
      </div>`;
  }
});

reg({
  sid:'E3', title:'情绪色系映射速查', nav:'trend', group:G_E,
  note:'6 色系 × 30 种情绪的完整映射表。E2 图例展开与 H5 规则页进入的是同一屏。每行把该色系的 4 档明度与所含情绪一起列出，便于核对配置文件。',
  build(ctx){
    return appBar({ title:'情绪色系', sub:'6 色系 · 30 种情绪 · 4 档明度', lead:'back', large:true })
      + `<div class="content">
        <div class="emotable">${Object.entries(EMO_FAMILY).map(([k, v]) => {
          const g = FAMILY_HUE[k];
          return `<div class="et-row">
            <div class="et-ramp">${[3,2,1,0].map(t =>
              `<i style="background:oklch(${(g.l[t]*100).toFixed(1)}% ${g.c[t]} ${g.h})" title="第 ${4-t} 档"></i>`).join('')}</div>
            <div class="et-tx">
              <b>${v.name}</b>
              <span>${v.list.join(' · ')}</span>
              <code>${v.list.length} 种 · H ${g.h}</code>
            </div>
          </div>`;
        }).join('')}
        <div class="et-row">
          <div class="et-ramp"><i class="pend" style="background:var(--emo-none)"></i></div>
          <div class="et-tx"><b>中性灰</b><span>待评估</span><code>虚线边框 · 不参与色系统计</code></div>
        </div></div>
        <p class="hint">色相表情绪类型，明度与饱和度表情绪分，同类型情绪同色系。左侧色带从左到右是情绪分 76-100 / 51-75 / 26-50 / 0-25 四档。</p>
        <span class="wspec">ListView · ColorMapTable</span>
      </div>`;
  }
});

reg({
  sid:'E4', title:'趋势 · 无数据', nav:'trend', group:G_E,
  note:'尚无任何评估结果时。Tab 仍然显示（结构稳定），但两个 Tab 下都是空态——不要让 Tab 消失，那会让用户以为功能没了。',
  build(ctx){
    return appBar({ title:'趋势', large:true })
      + trendTabs(0)
      + `<div class="content">${emptyState({
        kind:'none',
        title:'还没有可用的趋势数据',
        desc:'完成聊天记录同步并生成每日评估后，这里会显示分数曲线与情绪日历。',
        actions:['去时间墙看看']
      })}</div>`;
  }
});
