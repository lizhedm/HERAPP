/* ===========================================================
   F 组 · 喜好与礼物（14 屏）
   F1 喜好列表 · F2 喜好表单 · F3 分类管理 · F4 长按+删除确认
   F5 喜好筛选 · F6 加入礼物清单 · F7 喜好空态
   F8 礼物清单 · F9 礼物表单 · F10 状态流转 · F11 礼物筛选
   F12 礼物详情来源追溯 · F13 归档视图 · F14 礼物空态
   =========================================================== */

const G_F = '喜好与礼物';

function prefTabs(cur){
  return `<div class="tabs">
    <button class="${cur === 0 ? 'on' : ''}">喜好</button>
    <button class="${cur === 1 ? 'on' : ''}">礼物</button>
  </div>`;
}
/** 搜索条。线框图写「🔍」，这里用同源图标 + 真实 placeholder */
function searchBar(ph){
  return `<div class="search">${ic('search', { size:16 })}<span>${ph}</span></div>`;
}
/** 列表头：排序说明 + 条数 + 筛选入口。F1/F8/F13 共用 */
function listHead(sort, n, filterN){
  return `<div class="listhead">
    <span class="lh-sort">${sort} · <b class="num">${n}</b> 条</span>
    <button class="lh-filter${filterN ? ' on' : ''}">${ic('filter', { size:14 })}筛选${filterN ? `<b class="num">${filterN}</b>` : ''}</button>
  </div>`;
}

/* ───────────────── 喜好 ───────────────── */

reg({
  sid:'F1', title:'喜好 Tab · 列表', nav:'pref', group:G_F,
  note:'核心屏。喜欢与不喜欢统一列表、用类型标识区分。默认按星级降序，星级相同按更新时间降序。共同喜好是条目上的标记字段，不是独立页面。',
  build(ctx){
    return prefTabs(0)
      + appBar({ title:'喜好与礼物', actions:['search'], large:true, xl:true })
      + `<div class="content">
        ${searchBar('搜索喜好名称')}
        ${listHead('按星级降序', PREFS.length)}
        <div class="list">${PREFS.map(p => prefItem(p)).join('')}</div>
        <p class="hint">删除由长按触发（F4），不在列表上放删除按钮——避免误触。</p>
        <span class="wspec">ListView.separated</span>
      </div>
      <div class="fab ext">${ic('plus', { size:17 })} 添加喜好</div>`;
  }
});

reg({
  sid:'F2', title:'新增 / 编辑喜好条目', nav:'pref', group:G_F, chrome:'form',
  note:'名称必填，为空时保存禁用；点击后字段变红并显示提示，开始输入后提示消失。类型、分类均有默认值，表单打开即为已选中状态。',
  back:'F1',
  build(ctx){
    return appBar({ title:'添加喜好', lead:'back' })
      + `<div class="content">
        ${field({ label:'名称', req:true, children:textIn('', '例如：草莓蛋糕', { err:true }), err:'请填写喜好名称' })}
        ${field({ label:'类型', children:segIn(['喜欢','不喜欢'], 0, { wide:true }),
          hint:'「类型」代表 TA 的态度。与下面的共同喜好标记是两个不同维度。' })}
        <div class="field2">
          ${field({ label:'分类', children:selectIn('其他') })}
          ${field({ label:'星级', children:starsIn(3) })}
        </div>
        ${field({ label:'共同喜好标记', children:selectIn('未设置', { dim:true }),
          hint:'共同喜欢 / 共同不喜欢 / TA 喜欢我不喜欢 / 待确认 / 独立喜好。类型为「喜欢」且标记为「TA 喜欢我不喜欢」即 CONFLICT。' })}
        ${field({ label:'备注', children:textIn('', '补充说明，比如她在哪里提过', { area:true }), counter:'0 / 200' })}
        ${field({ label:'图片', children:`<div class="imgpick">
          <button class="ip-add">${ic('plus', { size:18 })}<span>添加图片</span></button>
          <p class="hint">图片存本地沙盒，不上传。</p>
        </div>` })}
      </div>
      ${formFoot(true)}`;
  }
});

reg({
  sid:'F3', title:'分类管理', nav:'pref', group:G_F, chrome:'form',
  note:'内置分类不可编辑删除，用户新增的可编辑可删除。删除自定义分类时，使用该分类的喜好重置为「其他」——这条影响必须在删除前就告知。',
  back:'F2',
  build(ctx){
    return appBar({ title:'选择分类', lead:'back' })
      + `<div class="content">
        <div class="card flat">
          <h3 class="sec-ttl">内置分类 <b>${PREF_CATS.length}</b><span class="ro">不可编辑</span></h3>
          <div class="chips">${PREF_CATS.map((c, i) =>
            `<span class="chip${i === 11 ? ' on' : ''}">${c}</span>`).join('')}</div>
        </div>
        <div class="card">
          <h3 class="sec-ttl">我的分类 <b>${PREF_CATS_CUSTOM.length}</b></h3>
          <div class="list">${PREF_CATS_CUSTOM.map(c => `<div class="item">
            <div class="it-main"><div class="it-ttl"><h4>${c}</h4></div></div>
            <div class="it-end">
              <button class="iconbtn sm" aria-label="重命名">${ic('edit', { size:15 })}</button>
              <button class="iconbtn sm danger" aria-label="删除">${ic('trash', { size:15 })}</button>
            </div>
          </div>`).join('')}</div>
          <button class="btn wide">${ic('plus', { size:15 })} 新增分类</button>
        </div>
        <div class="notice warn">
          <span class="ic">${ic('warn', { size:15 })}</span>
          <div>删除自定义分类后，使用该分类的喜好条目分类<b>重置为「其他」</b>，条目本身不会被删除。</div>
        </div>
      </div>`;
  }
});

reg({
  sid:'F4', title:'喜好长按面板 + 删除确认', nav:'pref', group:G_F,
  note:'长按先出操作面板（编辑 / 删除 / 加入礼物清单 / 取消），选删除再出二次确认。删除后由它生成的礼物条目保留并断开关联，礼物详情显示「来源喜好已删除」。',
  back:'F1',
  build(ctx){
    return prefTabs(0)
      + appBar({ title:'喜好与礼物', actions:['search'], large:true, xl:true })
      + `<div class="content">
        ${searchBar('搜索喜好名称')}
        ${listHead('按星级降序', PREFS.length)}
        <div class="list">${PREFS.map((p, i) => prefItem(p, { on:i === 0 })).join('')}</div>
      </div>`;
  },
  overlay(ctx){
    return dialog({
      title:'删除「草莓蛋糕」',
      body:'删除后不可恢复。',
      notes:['由它生成的礼物条目将保留，并显示「来源喜好已删除」','关联字段 preferenceId 置空，不会级联删除礼物'],
      cancel:'取消', ok:'删除'
    });
  }
});

reg({
  sid:'F5', title:'喜好筛选', nav:'pref', group:G_F,
  note:'常用 3 组（类型 / 分类 / 星级）默认展开，其余 3 项收进「更多筛选」。各维度多选，条件写入 FilterState 跨会话保留。手机为底部浮层（高度上限 88%，底层列表仍可见）；平板与桌面改为右侧常驻面板，非模态、无暗罩，改条件时左侧列表即时重排，因此不需要「查看 N 条结果」按钮。',
  back:'F1',
  build(ctx){
    return prefTabs(0)
      + appBar({ title:'喜好与礼物', actions:['search'], large:true, xl:true })
      + `<div class="content">
        ${searchBar('搜索喜好名称')}
        ${listHead('按星级降序', PREFS.length, 2)}
        <div class="list">${PREFS.map(p => prefItem(p)).join('')}</div>
      </div>`;
  },
  overlay(ctx){
    return filterSheet(ctx, {
      count:12, moreN:3,
      groups:[
        { name:'类型', items:[['喜欢', 1],['不喜欢', 0]] },
        { name:'分类', items:PREF_CATS.slice(0, 6).map((c, i) => [c, i === 2 ? 1 : 0]), expand:PREF_CATS.length + PREF_CATS_CUSTOM.length },
        { name:'星级', items:[5,4,3,2,1].map(n => [`${n} 星`, n >= 4 ? 1 : 0]) }
      ],
      more:[
        { name:'共同喜好状态', items:MUTUAL.map(m => [m, 0]) },
        { name:'是否已加入礼物清单', items:[['已加入', 0],['未加入', 0]] },
        { name:'是否有图片', items:[['有图片', 0],['无图片', 0]] }
      ]
    });
  }
});

reg({
  sid:'F6', title:'加入礼物清单', nav:'pref', group:G_F, chrome:'form',
  note:'从喜好长按面板进入。礼物名称自动带入喜好名称，可改。保存后跳转礼物 Tab 并定位新建条目。一个喜好可生成多个礼物条目。',
  back:'F4',
  build(ctx){
    return appBar({ title:'加入礼物清单', sub:'来源喜好 · 草莓蛋糕', lead:'back' })
      + `<div class="content">
        ${field({ label:'礼物名称', req:true, children:textIn('草莓蛋糕', '', { caret:true }),
          hint:'已带入喜好名称，可直接修改。' })}
        <div class="field2">
          ${field({ label:'礼物分类', children:selectIn('日常小礼物') })}
          ${field({ label:'礼物等级', children:selectIn('小') })}
        </div>
        <div class="field2">
          ${field({ label:'场合', children:selectIn('生日') })}
          ${field({ label:'预算档', children:selectIn('100-500') })}
        </div>
        <div class="field2">
          ${field({ label:'状态', children:selectIn('想法') })}
          ${field({ label:'优先级', children:selectIn('高') })}
        </div>
        ${field({ label:'计划日期', children:`<button class="input sel"><span class="num">2026-12-20</span>${ic('cal', { size:15 })}</button>` })}
        ${field({ label:'备注', children:textIn('', '例如：她提过想试那家新开的', { area:true }), counter:'0 / 200' })}
        <div class="notice">
          <span class="ic">${ic('link', { size:15 })}</span>
          <div>保存时写入 <code>preferenceId</code> 关联到来源喜好。礼物详情可反向跳回该喜好并定位。</div>
        </div>
      </div>
      ${formFoot(false)}`;
  }
});

reg({
  sid:'F7', title:'喜好列表 · 空态 / 无匹配', nav:'pref', group:G_F,
  note:'两种空态文案与按钮不同（文档要求区分）。无数据 → 引导添加第一条；筛选无结果 → 引导减少条件。这里同屏展示两种，便于比对措辞。',
  build(ctx){
    return prefTabs(0)
      + appBar({ title:'喜好与礼物', large:true, xl:true })
      + `<div class="content">
        <div class="emptypair">
          <div class="ep-case">
            <span class="ep-k">无数据</span>
            ${emptyState({ kind:'none', title:'还没有记录喜好',
              desc:'记下 TA 喜欢和不喜欢的东西，挑礼物的时候就有参考了。',
              actions:['添加第一条喜好'] })}
          </div>
          <div class="ep-case">
            <span class="ep-k">筛选无结果</span>
            ${emptyState({ kind:'filter', title:'没有符合条件的喜好',
              desc:'试着减少筛选条件。当前条件：喜欢 · 甜点 · 4 星以上。',
              actions:['重置筛选'] })}
          </div>
        </div>
        <p class="hint">两种空态的差别不只是文案：无数据时的出口是「创建」，无匹配时的出口是「放宽条件」。给错出口会让用户在筛选状态下反复新建。</p>
      </div>`;
  }
});

/* ───────────────── 礼物 ───────────────── */

reg({
  sid:'F8', title:'礼物 Tab · 清单', nav:'pref', group:G_F,
  note:'核心屏。分类（用途）与等级（规模）是两个独立字段，列表上分别呈现。默认按计划日期升序，无计划日期排最后。主列表隐藏已取消与已归档。',
  build(ctx){
    return prefTabs(1)
      + appBar({ title:'喜好与礼物', actions:['archive','search'], large:true, xl:true })
      + `<div class="content">
        ${searchBar('搜索礼物名称')}
        ${listHead('按计划日期升序', GIFTS.length)}
        <div class="list">${GIFTS.map(g => giftItem(g)).join('')}</div>
        <div class="card flat">
          <h3 class="sec-ttl">状态标签可直接点</h3>
          <div class="chips">${GIFT_STATES.slice(0, 5).map(s =>
            `<span class="st ${GIFT_STATE_KEY[s]}">${s}</span>`).join('')}</div>
          <p class="hint">点列表上的状态标签直接出状态流转浮层（F10），不用先进编辑页。已取消与已归档不在此列表，入口在右上角归档视图。</p>
        </div>
        <span class="wspec">ListView.separated</span>
      </div>
      <div class="fab ext">${ic('plus', { size:17 })} 添加礼物</div>`;
  }
});

reg({
  sid:'F9', title:'新增 / 编辑礼物条目', nav:'pref', group:G_F, chrome:'form',
  note:'必填只有名称；分类、等级、场合、状态、优先级均有默认值。关联喜好通过下拉选择变更或解除，不手动编辑内容。送出日期由状态流转自动写入，可手动改。',
  back:'F8',
  build(ctx){
    return appBar({ title:'编辑礼物', lead:'back' })
      + `<div class="content">
        ${field({ label:'礼物名称', req:true, children:textIn('蓝牙耳机', '', { caret:true }) })}
        ${field({ label:'关联喜好', children:`<div class="linkrow">
          ${selectIn('无线耳机')}
          <button class="btn sm">解除关联</button>
        </div>`, hint:'通过下拉选择变更或解除，不手动编辑内容。解除后该礼物显示「无关联喜好」。' })}
        <div class="field3">
          ${field({ label:'分类', children:selectIn('实用礼物') })}
          ${field({ label:'等级', children:selectIn('中') })}
          ${field({ label:'场合', children:selectIn('纪念日') })}
        </div>
        <div class="field3">
          ${field({ label:'状态', children:selectIn('已购买') })}
          ${field({ label:'优先级', children:selectIn('中') })}
          ${field({ label:'预算档', children:selectIn('500-1000') })}
        </div>
        <div class="field2">
          ${field({ label:'计划日期', children:`<button class="input sel"><span class="num">2026-12-25</span>${ic('cal', { size:15 })}</button>` })}
          ${field({ label:'送出日期', children:selectIn('未送出', { dim:true }),
            hint:'状态切到已送出 / 已收到时自动写入当天。' })}
        </div>
        ${field({ label:'备注', children:textIn('', '补充说明', { area:true }), counter:'0 / 200' })}
      </div>
      ${formFoot(false)}`;
  }
});

reg({
  sid:'F10', title:'礼物状态流转', nav:'pref', group:G_F,
  note:'全部 7 个状态直接列出，可任意跳转与回退——不做只能正向流转的限制。切到已送出 / 已收到自动写入送出日期；切到已取消 / 已归档则从主列表移除。手机为底部浮层；平板与桌面锚定在该条礼物的状态标签下方展开，读「已送出 / 已收到」的区别时还能看见自己在改哪一条。',
  back:'F8',
  build(ctx){
    return prefTabs(1)
      + appBar({ title:'喜好与礼物', actions:['archive','search'], large:true, xl:true })
      + `<div class="content">
        ${listHead('按计划日期升序', GIFTS.length)}
        <div class="list">${GIFTS.map(g => giftItem(g, { on:g.name === '蓝牙耳机' })).join('')}</div>
      </div>`;
  },
  overlay(ctx){
    const cur = '已购买';
    const rows = `<div class="statelist">${GIFT_STATES.map(s => `<button class="sl-row${s === cur ? ' on' : ''}">
        <span class="st ${GIFT_STATE_KEY[s]}">${s}</span>
        ${s === cur ? `<span class="sl-cur">${ic('check', { size:14 })}当前</span>` : ''}
        ${['已取消','已归档'].includes(s) ? '<em>从主列表移除</em>' : ''}
        ${['已送出','已收到'].includes(s) ? '<em>自动写入送出日期</em>' : ''}
      </button>`).join('')}</div>`;
    /* 「已送出 / 已收到」的区别必须跟着选项走 —— 它是选之前要读的，不是选之后。
       手机上没有别处可放，只能垫在选项下面；宽屏锚定菜单里同样保留，
       但菜单贴着那一行礼物，读说明时还能看见自己在改哪一条。 */
    const explain = `<div class="card flat">
        <h3 class="sec-ttl">已送出与已收到的区别</h3>
        <dl class="cmp">
          <div><dt>已送出</dt><dd>快递已寄出或已交付，<b>尚未</b>确认收到</dd></div>
          <div><dt>已收到</dt><dd>已确认对方收到</dd></div>
        </dl>
        <p class="hint">切到已收到时若送出日期为空，同样自动写入当天。</p>
      </div>`;
    if (ctx.device === 'phone'){
      return h(`<div class="scrim"></div>
        <div class="sheet tall">
          <span class="sheet-grip"></span>
          <div class="sheet-head"><b>蓝牙耳机 · 状态</b><em>当前 ${cur}</em></div>
          <div class="sheet-body">${rows}${explain}</div>
          <span class="wspec abs">DraggableScrollableSheet</span>
        </div>`);
    }
    return h(`<div class="ovl-catch"></div>
      <div class="menu wide" data-anchor=".item.on .st" data-place="below-start">
        <div class="menu-head"><b>蓝牙耳机 · 状态</b><em>当前 ${cur}</em></div>
        <div class="menu-body">${rows}${explain}</div>
        <span class="wspec abs">showMenu · 锚定状态标签</span>
      </div>`);
  }
});

reg({
  sid:'F11', title:'礼物筛选', nav:'pref', group:G_F,
  note:'与 F5 同一个 filterSheet 组件，只换维度，因此断点行为一致：手机底部浮层、宽屏右侧常驻面板。常用 3 组（状态 / 分类 / 优先级）默认展开，更多筛选 4 项（等级 / 场合 / 预算档 / 有无关联喜好）。',
  back:'F8',
  build(ctx){
    return prefTabs(1)
      + appBar({ title:'喜好与礼物', actions:['archive','search'], large:true, xl:true })
      + `<div class="content">
        ${listHead('按计划日期升序', GIFTS.length, 3)}
        <div class="list">${GIFTS.map(g => giftItem(g)).join('')}</div>
      </div>`;
  },
  overlay(ctx){
    return filterSheet(ctx, {
      count:5, moreN:4,
      groups:[
        { name:'状态', items:GIFT_STATES.slice(0, 5).map((s, i) => [s, i === 1 || i === 2 ? 1 : 0]) },
        { name:'分类', items:[['日常小礼物', 1],['生日礼物', 0],['实用礼物', 0],['定制礼物', 0]], expand:8 },
        { name:'优先级', items:[['低', 0],['中', 0],['高', 1]] }
      ],
      more:[
        /* 等级与预算档必须<b>列全</b>枚举，不能挑几个代表值。
           筛选项是数据模型的反函数：少一档就等于那一档的礼物筛不出来。
           原先等级只给到「大」漏了 MAJOR 重大，预算档自作主张并成
           「<100 / 1000+」4 档 —— 文档 14.11 是 5 档，合并掉的是
           1000-5000 与 5000+ 的区分，恰好是「纪念日大礼物」最需要分开的地方。
           场合 16 项太长，用 expand 折叠，和分类同一处理。 */
        { name:'等级', items:[['小', 0],['中', 0],['大', 0],['重大', 0]] },
        { name:'场合', items:[['生日', 0],['恋爱纪念日', 0],['日常', 0],['惊喜', 0]], expand:12 },
        { name:'预算档', items:[['0-100', 0],['100-500', 0],['500-1000', 0],['1000-5000', 0],['5000+', 0]] },
        { name:'是否有关联喜好', items:[['有关联', 0],['无关联', 0]] }
      ]
    });
  }
});

reg({
  sid:'F12', title:'礼物详情 · 来源追溯', nav:'pref', group:G_F,
  note:'来源喜好三种状态：可跳转 / 无关联喜好 / 来源喜好已删除（纯文本，不可点）。第三种最容易被做成一个点不动的灰色链接——这里明确做成纯文本加说明。',
  build(ctx){
    const g = giftBy('蓝牙耳机');
    return appBar({ title:g.name, lead:'back', actions:['edit','more'], large:true })
      + `<div class="content">
        <div class="card">
          <div class="gf-head">
            <div class="gf-tx">
              <h3>${g.name}</h3>
              <div class="gf-tags">
                <span class="st ${GIFT_STATE_KEY[g.st]}">${g.st}</span>
                <span class="prio p2">${g.pr}</span>
              </div>
            </div>
            <div class="it-thumb ph lg">${ic('gift', { size:24 })}</div>
          </div>
          <div class="statgrid">
            <div class="statcell"><i>分类</i><b style="font-size:13px">${g.cat}</b></div>
            <div class="statcell"><i>等级</i><b style="font-size:13px">${g.lv}</b></div>
            <div class="statcell"><i>场合</i><b style="font-size:13px">${g.occ}</b></div>
            <div class="statcell"><i>预算档</i><b class="num" style="font-size:13px">${g.budget}</b></div>
            <div class="statcell"><i>计划日期</i><b class="num" style="font-size:13px">${g.plan}</b></div>
            <div class="statcell"><i>送出日期</i><b class="num pend" style="font-size:13px">未送出</b></div>
          </div>
        </div>
        <div class="card">
          <h3 class="sec-ttl">来源喜好</h3>
          <div class="list"><div class="item">
            <span class="it-ico">${ic('link', { size:17 })}</span>
            <div class="it-main"><div class="it-ttl"><h4>${g.src}</h4></div>
              <div class="it-sub"><span>饮品 · 喜欢 · 4 星</span></div></div>
            <button class="btn sm">查看</button>
          </div></div>
          <h3 class="sec-ttl" style="margin-top:9px">另两种来源状态</h3>
          <div class="srccases">
            <div class="sc-case"><span class="sc-k">preferenceId 为空</span><span class="sc-v dim">无关联喜好</span></div>
            <div class="sc-case"><span class="sc-k">来源喜好已删除</span><span class="sc-v plain">来源喜好已删除</span></div>
          </div>
          <p class="hint">第三种是<b>纯文本</b>，没有点击态、没有跳转——做成灰色链接会让用户反复点一个点不动的东西。</p>
        </div>
        <div class="btn-row">
          <button class="btn">编辑</button>
          <button class="btn fill">状态</button>
        </div>
      </div>`;
  }
});

reg({
  sid:'F13', title:'礼物归档视图', nav:'pref', group:G_F,
  note:'已取消与已归档条目的独立视图，每条带「恢复为 XXX」。恢复目标是该条目归档前的状态，不是统一回到「想法」——所以按钮文案是动态的。',
  back:'F8',
  build(ctx){
    return appBar({ title:'归档', sub:`已取消 / 已归档 · ${GIFTS_ARCHIVED.length} 条`, lead:'back', large:true })
      + `<div class="content">
        <div class="list">${GIFTS_ARCHIVED.map(g => `<div class="item arch">
          <div class="it-thumb ph">${ic('archive', { size:17 })}</div>
          <div class="it-main">
            <div class="it-ttl"><h4>${g.name}</h4><span class="st ${GIFT_STATE_KEY[g.st]}">${g.st}</span></div>
            <div class="it-sub"><span>${g.cat}</span><span>${g.lv}</span><span>${g.occ}</span><span>${g.note}</span></div>
          </div>
          <button class="btn sm">恢复为「${g.back}」</button>
        </div>`).join('')}</div>
        <p class="hint">恢复后重新出现在主列表。长按可彻底删除（二次确认）。</p>
        <div class="card flat">
          <h3 class="sec-ttl">归档为空时</h3>
          ${emptyState({ kind:'done', title:'没有已归档的礼物', desc:'把礼物状态切到已取消或已归档，它们会出现在这里。' })}
        </div>
      </div>`;
  }
});

reg({
  sid:'F14', title:'礼物清单 · 空态 / 无匹配', nav:'pref', group:G_F,
  note:'三种空态（无数据 / 无匹配 / 归档为空）文案各自区分。归档为空的那条在 F13 里。',
  build(ctx){
    return prefTabs(1)
      + appBar({ title:'喜好与礼物', large:true, xl:true })
      + `<div class="content">
        <div class="emptypair">
          <div class="ep-case">
            <span class="ep-k">无数据</span>
            ${emptyState({ kind:'none', title:'礼物清单还是空的',
              desc:'把想送的东西记下来，到了日子就不会手忙脚乱。',
              actions:['添加第一个礼物'] })}
          </div>
          <div class="ep-case">
            <span class="ep-k">筛选无结果</span>
            ${emptyState({ kind:'filter', title:'没有符合条件的礼物',
              desc:'试着减少筛选条件。当前条件：待购买 · 已购买 · 高优先级。',
              actions:['重置筛选'] })}
          </div>
        </div>
        <p class="hint">第三种空态「没有已归档的礼物」在归档视图（F13）里，不在主列表。</p>
      </div>`;
  }
});
