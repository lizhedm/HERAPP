#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
生成低保真线框图 HTML。
手机壳内只放界面呈现内容，实现说明放在手机壳外的 meta 区。
"""
import io, os

HERE = os.path.dirname(os.path.abspath(__file__))
CSS = open(os.path.join(HERE, "assets", "wireframe.css"), encoding="utf-8").read()
# 补充 2 列栅格（主题预览与月视图卡片墙使用）
CSS = CSS.replace("</style>",
    ".g2{display:grid;grid-template-columns:repeat(2,1fr);gap:4px}\n</style>")
OUT = os.path.join(HERE, "低保真线框图-LingLing-V1.1.html")

P = []          # 页面片段累积
def w(s): P.append(s)

# ─────────────────────────────────────────────── 复用组件
def phone(title, body, nav=None, bar=True, ics=""):
    """生成一个手机壳。nav: 5 项中高亮的名字"""
    items = ["时间墙", "趋势", "喜好礼物", "回忆", "设置"]
    navhtml = ""
    if nav:
        navhtml = '<div class="pnav">' + "".join(
            f'<span class="{"on" if n==nav else ""}">{n}</span>' for n in items
        ) + '</div>'
    barhtml = '<div class="pbar"><span>09:41</span><span>▮▮▮</span></div>' if bar else ""
    ttl = ""
    if title:
        ttl = f'<div class="ttl"><span>{title}</span>{ics}</div>'
    return (f'<div class="ph">{barhtml}{ttl}'
            f'<div class="body">{body}</div>{navhtml}</div>')

def screen(sid, name, pos, body_html, meta_html):
    return (f'<div class="screen">\n'
            f'  <div class="sc-head"><span class="sid">{sid}</span><h3>{name}</h3>\n'
            f'  <span class="pos">流程位置：{pos}</span></div>\n'
            f'  <div class="sc-body">\n    {body_html}\n'
            f'    <div class="meta">{meta_html}</div>\n'
            f'  </div>\n</div>\n')

def meta(elements, actions, goto, notes=None):
    s = '<h4>关键元素</h4><ul>' + "".join(f'<li>{x}</li>' for x in elements) + '</ul>'
    s += '<h4>用户可执行操作</h4><ul>' + "".join(f'<li>{x}</li>' for x in actions) + '</ul>'
    s += '<h4>操作后去向</h4><ul>' + "".join(f'<li>{x}</li>' for x in goto) + '</ul>'
    if notes:
        s += "".join(f'<div class="tbd"><b>规则</b>{n}</div>' for n in notes)
    return s

def to(t):
    return f'<span class="to">→ {t}</span>'

def grp(gid, title, note):
    w(f'<div class="grp" id="{gid}">\n<h2>{title}</h2>\n'
      f'<div class="gnote">{note}</div>\n<div class="screens">\n')

def endgrp():
    w('</div>\n</div>\n')

# ═══════════════════════════════════════════════ 文档头
w(f'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>LingLing · 低保真线框图</title>
{CSS}
</head>
<body>
<div class="wrap">
<h1>LingLing · 低保真线框图</h1>
<p class="sub">依据《LingLing 需求描述文档》绘制 · 表达信息层级、核心文案、按钮位置与页面状态 · 正式视觉设计另行输出</p>

<div class="doc">
  <p><b>页面内容约定</b>：手机壳内只放最终呈现给用户的界面内容（文案、数据、控件）。实现说明、服务与字段名、判定规则一律放在手机壳右侧的「关键元素 / 用户可执行操作 / 操作后去向 / 规则」区域，开发时不要把这些说明绘制到界面上。</p>
  <p><b>阅读方式</b>：按用户真实使用顺序分为 A–H 共 8 组，每组内含正常流程与异常/空/加载状态。每屏标注编号、页面名称、流程位置、可执行操作、操作后去向（<span class="to">→ 目标屏</span>）。</p>
  <p><b>图例</b>：实线框＝已明确元素；<span class="box d" style="display:inline-block;padding:0 4px">虚线框</span>＝占位/未填充数据；斜线块＝图片占位；<span class="tbd" style="display:inline-block;padding:0 5px"><b>规则</b>执行规则</span>＝该屏适用的判定规则，位于手机壳外。</p>
  <p><b>底部导航（固定 5 项）</b>：时间墙 / 趋势 / 喜好与礼物 / 回忆 / 设置。</p>
  <div class="idx">
    <a href="#ga">A 启动与同步（10 屏）</a><a href="#gb">B 时间墙 年→月份→月（7 屏）</a><a href="#gc">C 日卡片两态与长按（10 屏）</a>
    <a href="#gd">D 日详情与评估（12 屏）</a><a href="#ge">E 趋势与热力图（4 屏）</a><a href="#gf">F 喜好与礼物（14 屏）</a>
    <a href="#gg">G 回忆（时间线与高光）（10 屏）</a><a href="#gh">H 设置（12 屏）</a><a href="#rules">规则速查</a><a href="#coverimg">封面图分配与缓存</a>
  </div>
</div>

<div class="doc">
<h4 style="margin:0 0 4px;font-size:13px">核心交互流程总图</h4>
<pre class="flow">
启动
 └─ A1 启动页 ── 读配置 · 超时上限 8s
      ├─ 超时 ────────────────────► A4 配置加载超时 ──► 重新加载（重新计时）
      ├─ 配置缺失 ────────────────► A5 待配置（只读提示页）
      ├─ 401/403 ────────────────► A6 鉴权失败（只读提示页）
      └─ 配置有效 ─► A2 密码门禁（免输入有效期 10 分钟 · 本地比对哈希 · 断网可用）
                        ├─ 连续错误 5 次 ──► A3 锁定 60 秒（跨重启保留）
                        └─ 校验通过 ─► A7 同步中 ─ 日清单 → 比对 → 增量拉日文件 → 提交回写队列
                        ├─ 用户取消 ──► A8 已取消（已落盘保留 · 继续同步断点续传）
                        ├─ 失败 ─────► A9 同步失败（失败原因分类 + 重试 / 离线查看）
                        ├─ 部分成功 ──► A10 部分成功（失败日期列表 · 单日重试 + 批量重试）
                        └─ 成功 ─────► 本地统计 → 送 AI 评估
                                        │  评估状态：待评估 → 评估中 → 成功 / 失败 / 待重评
                                        │  沟通比 &lt;40 → 日天气雾；0 消息日与当天保持待评估
                                        │  调度：日期倒序 · 并发 3 · 单次上限 300 · 超出部分进日详情时单日评估
                                        ▼
                                     B1 年视图（无数据 → B0 空状态）· 展示年度均分
                                        │ 点击年份
                                        ▼
                                     B2 年内月份选择页（12 格 · 3 列 × 4 行 · 无记录为禁用态）
                                        │ 点击有记录月份
                                        ▼
                                     B3 月视图 日卡片墙（2 列 · 顶部月份切换器 + 本月天气/均分 · B4 为周定位态）
                                        ├─ 点击卡片主体 ──► C1 封面态 ⇄ C2 一句话总结态（每张卡片独立切换，进入月视图时按默认状态初始化）
                                        │                     ├─ 评估缺失 ──► C3 评估缺失降级
                                        │                     └─ 未同步日 ──► C4 占位态（长按可编辑总结/备注）
                                        ├─ 长按卡片 ──► C5 底部动作面板（收藏 / 编辑总结 / 添加备注）
                                        │                     ├─ 编辑总结 ──► C6 编辑总结（≤120 字 · 恢复为 AI 总结 · 未保存二次确认）
                                        │                     └─ 添加备注 ──► C7 备注（≤200 字 · 非空显示备注图标）
                                        └─ 点击右下角箭头 ──► D1 日详情
                                                              ├─ 展开互动统计 ──► D2（12 项 · 占比用堆叠条 · 连续段阈值 30 分钟）
                                                              ├─ RUNNING ──► D3 评估中
                                                              ├─ FAILED ──► D4 评估失败 ──► 重试
                                                              ├─ STALE ──► D5 待重评 ──► 重新评估（版本号递增）
                                                              ├─ 对话偏单向 ──► D6 单向对话提示行（天气显示为雾）
                                                              ├─ 当日无消息 ──► D7a（可编辑总结 · 无同步入口 · 卡片见 C8 弱化样式）
                                                              ├─ 该日未同步 ──► D7b（提供「同步这一天」）
                                        └─ 当天进行中 ──► D8（待评估 · 可看对话与统计 · 次日解锁评估）
                                     高分日（总分≥85且情绪分≥70，或总分≥90）─ HighlightService
                                        └─ 类型优先级：综合高光 → 高亲密 → 高情绪 → 有趣对话 → 高总分
                                     日详情「标记为高光」──► 手动高光（类型固定综合高光）

底部导航并列分支
 ├─ 趋势 ──► E1 曲线 Tab（指标 总分/亲密度/情绪分/沟通比 · 粒度 周/月/年 · 默认当前周期 · 缺评估断开）
 │            ├─ 点击数据点 ──► 周粒度→D1 日详情 / 月粒度→B4 月视图周定位态 / 年粒度→B3 该月月视图
 │            ├─ E2 情绪日历 Tab（6 色系 × 情绪分明度 · 待评估中性灰 · 点击→D1）
 │            ├─ E3 色系图例
 │            └─ E4 趋势无数据空状态
 ├─ 喜好与礼物（同页双 Tab）
 │   ├─ 喜好 Tab ──► F1 喜好列表（星级降序 · 长按操作面板）
 │   │      ├─ 新增/编辑 ──► F2（名称必填 · 字段级红色校验提示）
 │   │      ├─ 分类选择 ──► F3 分类管理（内置不可改 · 自定义可增删改 · 删除后相关喜好归「其他」）
 │   │      ├─ 长按删除 ──► F4 删除确认（关联礼物保留 · preferenceId 置空）
 │   │      ├─ 筛选 ──► F5 底部浮层（常用：类型/分类/星级 展开 · 更多：共同喜好/已加礼物/有图片 折叠 · 多选 · 跨会话保留）
 │   │      ├─ 加入礼物清单 ──► F6（含优先级字段 · 保存后跳礼物 Tab 定位新建条目）
 │   │      └─ F7 空状态 / 无匹配结果
 │   └─ 礼物 Tab ──► F8 礼物清单（计划日期升序 · 隐藏已取消/已归档）
 │          ├─ 新增/编辑 ──► F9（名称必填 · 关联喜好下拉可改可解除 · 送出日期展示）
 │          ├─ 状态流转 ──► F10 浮层（全状态可任意跳转回退 · 已送出/已收到自动写送出日期）
 │          ├─ 筛选 ──► F11 底部浮层（常用：状态/分类/优先级 · 更多：等级/场合/预算档/有关联喜好）
 │          ├─ 来源追溯 ──► F12 详情跳回 F1 定位（已删除显示「来源喜好已删除」）
 │          ├─ F13 归档视图（已取消 + 已归档 · 可恢复）
 │          └─ F14 空状态 / 无匹配结果
 ├─ 回忆 ──► G1 高光列表（日期倒序 · 顶部类型筛选条）
 │            ├─ 点击 ──► D1 日详情
 │            ├─ 长按 ──► G2 删除确认（标记 deleted · 重评仍达标可再生成）
 │            ├─ G3 类型筛选态
 │            └─ G4 空状态（展示配置阈值数字 + 去时间墙看看）
 └─ 设置 ──► H1 设置首页（同步状态 + 立即同步 + 查看失败日期 + 主题）
              ├─ 主题 ──► H2 主题选择（纸月历 / 星图 / 色域 / 磨砂玻璃 · 点击即应用）
              ├─ 显示偏好 ──► H3（默认卡片状态 / 趋势默认指标 / 趋势默认粒度 / 曲线叠加 / 统计默认展开）
              ├─ 隐私说明 ──► H4
              ├─ 封面与天气规则说明 ──► H5（两套综合分公式 + 沟通比分项 + L1-L5 + 天气优先级 + 情绪色系）
              ├─ 关于 ──► H6（五条版本轴 / 数据来源 / 存储位置）
              │            └─ 检查更新 ──► H10 检查更新（发现新版本 · 版本/大小/更新说明）
              │                          ├─ 下载并更新 ──► H11 下载中（进度条 · 取消）
              │                          │                 └─ 下载完成 ──► H12 安装（启动系统安装器覆盖升级）
              │                          └─ 已是最新 / 暂无发布 / 失败 ──► H10 本屏提示
              └─ 失败日期列表 ──► H7（单日重试 + 批量重试，与 A10 同组件）
</pre>
</div>
''')
print("头部完成")

# ═══════════════════════════════════════════════ A 启动与同步
grp("ga", "A · 启动与同步（需求 3）",
    "应用启动必经链路：读配置 → 密码门禁 → 同步 → 时间墙。配置与鉴权凭据由配置文件提供，待配置页与鉴权失败页均为只读提示页。"
    "门禁校验通过后 10 分钟内重新进入直接放行，有效期内不展示门禁页。")

# A1 启动页加载中
w(screen("A1", "启动页 · 配置加载（加载中）", "应用冷启动第一屏 · 超时上限 8 秒",
  phone("", '''<div class="ctr">
    <div class="img" style="width:62px;height:62px">LOGO</div>
    <div style="font-size:11px;font-weight:700">LingLing</div>
    <div class="box d" style="width:100%">读取配置中…</div>
    <div class="skel" style="width:70%"></div>
  </div>''', bar=True),
  meta(
    ["应用图标与名称", "加载提示「读取配置中…」", "骨架占位条"],
    ["等待加载完成（无可点击元素）"],
    [f"配置有效 {to('A2 密码门禁')}", f"配置缺失或关键字段为空 {to('A5 待配置')}",
     f"返回 401/403 {to('A6 鉴权失败')}", f"超过 8 秒 {to('A4 配置加载超时')}"],
    ["启动页存在，加载超时上限 8 秒。",
     "读取内容为同步、AI、阈值、默认卡片状态与显示偏好五组配置，均不在界面上呈现；封面图由服务端提供，不在配置中。",
     "配置有效后进入密码门禁；免输入有效期内直接进入同步流程。"])))

# A2 密码门禁
w(screen("A2", "密码门禁 · 输入访问密码", "配置加载成功后 · 免输入有效期外必经",
  phone("", '''<div class="ctr">
    <div class="img" style="width:48px;height:48px">LOGO</div>
    <div style="font-size:11px;font-weight:700">LingLing</div>
    <div style="font-size:9px;color:#666">请输入访问密码</div>
    <div class="inp" style="width:100%;text-align:center;letter-spacing:3px;font-size:12px">● ● ● ● ● ●</div>
    <div class="btn pri" style="width:100%">进入</div>
  </div>''', bar=True),
  meta(
    ["应用图标与名称", "提示文案「请输入访问密码」",
     "密码输入框，输入内容以圆点遮蔽",
     "「进入」按钮，输入框为空时置灰",
     "页面不展示任何聊天、评分或总结内容"],
    ["输入密码", "点击「进入」"],
    [f"密码正确 {to('A4 同步中')}",
     f"密码错误 {to('A2 本屏（提示「密码错误」并清空输入框）')}",
     f"连续错误 5 次 {to('A3 门禁锁定')}"],
    ["校验通过后 10 分钟内重新进入应用直接放行，不展示本页。",
     "有效期按单调时钟计时，修改设备系统时间不延长有效期。",
     "应用退到后台不清除有效期；设置页点击「锁定」立即清除，下次进入重新输入。",
     "客户端在本地比对密码哈希，不发起网络请求，断网时门禁照常工作。",
     "密码由后端持有并在每次成功同步时刷新，后台改密码后各端在下一次同步后生效。"])))

# A3 门禁锁定
w(screen("A3", "密码门禁 · 连续错误锁定", "A2 连续输错 5 次后",
  phone("", '''<div class="ctr">
    <div class="img" style="width:48px;height:48px">LOGO</div>
    <div style="font-size:11px;font-weight:700">LingLing</div>
    <div class="box" style="width:100%;font-size:9px;color:#444;text-align:center">
      密码错误次数过多<br>请在 47 秒后重试</div>
    <div class="inp d" style="width:100%;text-align:center;color:#bbb;letter-spacing:3px">输入已暂时停用</div>
    <div class="btn d" style="width:100%;color:#bbb">进入</div>
  </div>''', bar=True),
  meta(
    ["提示文案「密码错误次数过多」与剩余秒数倒计时",
     "输入框为禁用态，显示「输入已暂时停用」",
     "「进入」按钮为禁用态",
     "页面不展示任何数据内容"],
    ["等待倒计时结束"],
    [f"倒计时结束 {to('A2 密码门禁（输入框恢复）')}"],
    ["连续输入错误 5 次锁定 60 秒，期间输入框禁用并显示剩余秒数。",
     "锁定状态与错误次数保存在本地，重启应用后继续生效。",
     "锁定结束后再次输错立即重新锁定 60 秒，错误尝试的速率上限不变。"])))

# A4 配置超时
w(screen("A4", "配置加载超时（异常）", "A1 之后分支 · 加载超过 8 秒",
  phone("", '''<div class="ctr">
    <div class="box" style="width:58px;height:58px;display:flex;align-items:center;justify-content:center;font-size:20px">!</div>
    <div style="font-size:11px;font-weight:700">配置加载超时</div>
    <div class="box" style="width:100%;font-size:9.5px;color:#444">请检查应用配置文件后重新启动</div>
    <div class="btn pri" style="width:100%">重新加载</div>
  </div>''', bar=True),
  meta(
    ["超时图标", "标题「配置加载超时」",
     "正文「配置加载超时，请检查应用配置文件后重新启动」", "「重新加载」按钮"],
    ["点击「重新加载」"],
    [f"重新计时后配置有效 {to('A2 密码门禁')}", f"再次超时 {to('A4 本屏')}",
     f"配置缺失 {to('A5 待配置')}"],
    ["加载超时上限 8 秒；点击「重新加载」重新计时。"])))

# A5 待配置
w(screen("A5", "待配置（异常）", "A1 之后分支 · 配置缺失或关键字段为空",
  phone("", '''<div class="ctr">
    <div class="box" style="width:58px;height:58px;display:flex;align-items:center;justify-content:center;font-size:20px">⚙</div>
    <div style="font-size:11px;font-weight:700">未检测到有效配置</div>
    <div class="box" style="width:100%;font-size:9px;color:#444;text-align:left">
      请在应用配置文件中填写后端地址与鉴权信息，然后重新启动应用
    </div>
    <div class="btn" style="width:100%">重新加载配置</div>
    <div class="btn" style="width:100%">查看配置说明</div>
  </div>''', bar=True),
  meta(
    ["只读提示图标与标题", "正文说明配置由代码或配置文件提供",
     "「重新加载配置」按钮", "「查看配置说明」入口"],
    ["点击「重新加载配置」", "点击「查看配置说明」"],
    [f"配置已补全 {to('A7 同步中')}", f"仍缺失 {to('A5 本屏')}",
     f"查看说明 {to('H5 封面与天气规则说明 / H4 隐私说明')}"],
    ["配置由代码或配置文件维护，本屏操作限于重新加载与查看说明。"])))

# A6 鉴权失败
w(screen("A6", "鉴权失败（异常）", "同步请求返回 401 / 403",
  phone("", '''<div class="ctr">
    <div class="box" style="width:58px;height:58px;display:flex;align-items:center;justify-content:center;font-size:20px">✕</div>
    <div style="font-size:11px;font-weight:700">鉴权失败</div>
    <div class="box" style="width:100%;font-size:9px;color:#444;text-align:left">
      配置文件中的 Token 已失效，请更新配置文件后重新启动应用
    </div>
    <div class="btn pri" style="width:100%">重试同步</div>
    <div class="btn" style="width:100%">离线查看已同步内容</div>
  </div>''', bar=True),
  meta(
    ["失败图标与标题「鉴权失败」",
     "正文「配置文件中的 Token 已失效，请更新配置文件后重新启动应用」",
     "「重试同步」按钮", "「离线查看已同步内容」按钮"],
    ["点击「重试同步」", "点击「离线查看已同步内容」"],
    [f"鉴权通过 {to('A7 同步中')}", f"仍失败 {to('A6 本屏')}",
     f"离线查看 {to('B1 年视图（仅已同步数据）')}"],
    ["Token 由配置文件维护，本屏操作限于重试同步与离线查看。"])))

# A7 同步中（含取消）
w(screen("A7", "同步中（加载中）", "配置有效后自动进入 · 可中途取消",
  phone("时间墙", '''<div class="box" style="background:#f0f0f0">
      <div style="font-weight:700;font-size:10px">同步中 12 / 30</div>
      <div class="skel" style="width:40%;margin-top:3px"></div>
    </div>
    <div class="box" style="font-size:9px;line-height:1.7">
      ✓ 获取日期清单<br>
      ✓ 比对本地版本<br>
      ✓ 拉取日文件 30/30<br>
      ✓ 下载封面<br>
      ✓ 本地统计<br>
      ● AI 评估 12/30
    </div>
    <div class="btn" style="width:100%">取消同步</div>
    <div class="hr"></div>
    <div class="lbl">已同步内容可继续浏览</div>
    <div class="g3">
      <div class="dcard">11</div><div class="dcard">12</div><div class="dcard d"></div>
    </div>''', nav="时间墙"),
  meta(
    ["同步阶段清单（获取日期清单 → 比对本地版本 → 拉取日文件 → 下载封面 → 本地统计 → AI 评估）",
     "批量进度与评估进度「评估中 N / M」", "「取消同步」按钮", "已同步卡片可浏览区"],
    ["点击「取消同步」", "继续浏览已同步内容", f"切底部导航 {to('B1 / E1 / F1 / G1 / H1')}"],
    [f"全部成功 {to('B1 年视图')}", f"用户取消 {to('A8 已取消')}",
     f"部分日期失败 {to('A10 部分成功')}", f"整体失败 {to('A9 同步失败')}",
     f"401/403 {to('A6 鉴权失败')}"],
    ["「取消同步」停止发起新请求，中断正在传输的请求，已完整落盘的日文件与封面图保留；同时清空待执行的 AI 评估队列，正在执行的单日评估保留至结束。",
     "评估调度：本次新增或变更的全部日期立即入队，按日期倒序从最近开始，并发 3，单次同步上限 300 个日期。",
     "超过 300 个时取最近 300 个入队，更早日期保持待评估，用户进入其日详情时触发单日评估。",
     "当天为进行中日期，不进入评估队列，跨入次日后入队。",
     "下载封面阶段只下载本地缺失或内容有变化的封面图，多个日期共用一张图时只下载一次；封面下载失败不计入失败日期，下次同步补拉。",
     "同步不阻塞浏览。"])))

# A8 已取消
w(screen("A8", "同步已取消", "A7 用户点击取消同步后",
  phone("时间墙", '''<div class="box" style="background:#f0f0f0">
      <div style="font-weight:700;font-size:10px">同步已取消</div>
      <div style="font-size:9px;color:#555;margin-top:2px">已同步 12 天，剩余 18 天未同步</div>
    </div>
    <div class="btn pri" style="width:100%">继续同步</div>
    <div class="hr"></div>
    <div class="lbl">已同步日期可正常浏览</div>
    <div class="g3">
      <div class="dcard">11</div><div class="dcard">12</div><div class="dcard d" style="color:#aaa">未同步</div>
    </div>''', nav="时间墙"),
  meta(
    ["取消状态条「同步已取消」", "进度摘要「已同步 N 天，剩余 M 天未同步」",
     "「继续同步」按钮", "已同步与未同步日卡片并存"],
    ["点击「继续同步」", "浏览已同步日期", f"切底部导航 {to('B1 / E1 / F1 / G1 / H1')}"],
    [f"继续同步 {to('A7 同步中（断点续传）')}",
     f"浏览未同步日 {to('D7b 该日未同步')}"],
    ["继续同步从未完成日期断点续传，不重新拉取已落盘日期。"])))

# A9 同步失败
w(screen("A9", "同步失败（异常恢复）", "A7 之后分支 · 网络/超时/服务端/重试耗尽",
  phone("", '''<div class="ctr">
    <div class="box" style="width:58px;height:58px;display:flex;align-items:center;justify-content:center;font-size:20px">⚠</div>
    <div style="font-size:11px;font-weight:700">同步失败</div>
    <div class="box" style="width:100%;font-size:9px;text-align:left;line-height:1.7">
      失败原因：请求超时<br>
      上次成功同步：11-12 23:00
    </div>
    <div class="btn pri" style="width:100%">重试同步</div>
    <div class="btn" style="width:100%">离线查看已同步内容</div>
  </div>''', bar=True),
  meta(
    ["整页失败态", "失败原因分类（网络不可用 / 请求超时 / 服务端错误 / 重试次数耗尽）",
     "最近一次同步时间", "「重试同步」与「离线查看已同步内容」"],
    ["点击「重试同步」", "点击「离线查看已同步内容」"],
    [f"重试成功 {to('B1 年视图')}", f"部分成功 {to('A10 部分成功')}",
     f"再次失败 {to('A9 本屏')}", f"离线查看 {to('B1 年视图（仅已同步数据）')}"],
    ["同步失败按整页失败态呈现，展示失败原因分类与最近成功同步时间。"])))

# A10 部分成功
w(screen("A10", "部分成功（异常恢复）", "A7 之后分支 · 部分日期拉取失败",
  phone("", '''<div class="ttl"><span>同步结果</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9.5px">
      成功 27 天 · 失败 3 天
    </div>
    <div class="lbl">失败日期</div>
    <div class="box" style="font-size:9px;padding:3px">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-05 请求超时</span><span class="btn" style="padding:1px 4px">重试</span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-08 服务端错误</span><span class="btn" style="padding:1px 4px">重试</span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-09 请求超时</span><span class="btn" style="padding:1px 4px">重试</span></div>
    </div>
    <div class="btn pri" style="width:100%">重试全部失败项</div>
    <div class="btn" style="width:100%">继续浏览</div>''', bar=True),
  meta(
    ["成功/失败天数摘要", "失败日期列表（来源 SyncState.failedDates，每条含日期与失败原因）",
     "每行单日「重试」按钮", "底部「重试全部失败项」按钮"],
    ["点击某日期行的「重试」（仅重拉该日）", "点击「重试全部失败项」", "点击「继续浏览」"],
    [f"该日成功则从列表移除；全部成功 {to('B1 年视图')}",
     f"仍有失败 {to('A10 本屏（列表更新）')}", f"继续浏览 {to('B1 年视图')}"],
    ["向用户暴露失败日期列表，重试粒度同时支持单日与批量。",
     "设置页同样提供该列表入口（H7 失败日期列表），两处使用同一组件。"])))
endgrp()
print("A 组完成：10 屏")

# ═══════════════════════════════════════════════ B 时间墙
grp("gb", "B · 时间墙 年 → 月份 → 月（需求 4.1-4.3）",
    "四级导航：年视图 → 年内月份选择页 → 月视图日卡片墙 → 日详情。年视图不展示年度关系天气。"
    "月视图日卡片按 2 列排列，顶部为月份切换器。")

# B0 空状态
w(screen("B0", "时间墙 · 无数据（空状态）", "首次启动且无任何已同步日期",
  phone("时间墙", '''<div class="ctr">
    <div class="img" style="width:54px;height:54px">空</div>
    <div style="font-size:10.5px;font-weight:700">还没有聊天记录</div>
    <div class="box" style="width:100%;font-size:9px;color:#555">
      应用会按配置自动同步聊天记录，同步完成后这里会按年月展示
    </div>
    <div class="btn" style="width:100%">查看同步状态</div>
  </div>''', nav="时间墙"),
  meta(
    ["空状态插图与标题「还没有聊天记录」",
     "说明行「应用会按配置自动同步聊天记录，同步完成后这里会按年月展示」",
     "「查看同步状态」按钮"],
    ["点击「查看同步状态」"],
    [f"查看同步状态 {to('H1 设置首页同步分组')}",
     f"同步产生数据后 {to('B1 年视图')}"],
    ["同步由启动自动同步开关与定时同步间隔驱动；"
     "用户侧手动触发入口统一收在设置页（H1「立即同步」）。"])))

# B1 年视图
w(screen("B1", "时间墙 · 年视图（正常）", "同步成功后的默认落地屏",
  phone("时间墙", '''<div class="box">
      <div style="font-weight:700;font-size:12px">2026</div>
      <div style="font-size:9px;color:#555;margin-top:2px">
        有记录 3 个月 · 共 62 天<br>平均总分 78 · 平均亲密度 81</div>
    </div>
    <div class="box">
      <div style="font-weight:700;font-size:12px">2025</div>
      <div style="font-size:9px;color:#555;margin-top:2px">
        有记录 12 个月 · 共 340 天<br>平均总分 74 · 平均亲密度 76</div>
    </div>
    <div class="box d" style="color:#aaa;font-size:9px">更早年份…</div>''', nav="时间墙"),
  meta(
    ["年份卡片列表（倒序）",
     "每卡显示：年份、有记录月份数、总天数、平均总分、平均亲密度",
     "年度均分与记录量"],
    ["点击年份卡片"],
    [f"点击年份 {to('B2 年内月份选择页')}"],
    ["年视图不展示年度关系天气，周期天气仅在月份格、月视图顶部与趋势页展示。"])))

# B2 年内月份选择页（新增）
w(screen("B2", "年内月份选择页", "B1 点击年份后进入 · 12 格宫格",
  phone("2026", '''<div class="g3" style="gap:5px">
      <div class="box" style="text-align:center;font-size:9px;padding:4px">
        <b style="font-size:11px">1月</b><br>31天<br>☀ 82</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px">
        <b style="font-size:11px">2月</b><br>28天<br>⛅ 76</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px">
        <b style="font-size:11px">3月</b><br>30天<br>☁ 68</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px;color:#bbb;background:#f5f5f5">
        <b style="font-size:11px">4月</b><br>无记录</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px;color:#bbb;background:#f5f5f5">
        <b style="font-size:11px">5月</b><br>无记录</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px;color:#bbb;background:#f5f5f5">
        <b style="font-size:11px">6月</b><br>无记录</div>
      <div class="box d" style="text-align:center;font-size:9px;padding:4px;color:#bbb">7月</div>
      <div class="box d" style="text-align:center;font-size:9px;padding:4px;color:#bbb">8月</div>
      <div class="box d" style="text-align:center;font-size:9px;padding:4px;color:#bbb">9月</div>
      <div class="box d" style="text-align:center;font-size:9px;padding:4px;color:#bbb">10月</div>
      <div class="box" style="text-align:center;font-size:9px;padding:4px">
        <b style="font-size:11px">11月</b><br>13天<br>🌈 88</div>
      <div class="box d" style="text-align:center;font-size:9px;padding:4px;color:#bbb">12月</div>
    </div>''', nav="时间墙",
    ics='<span class="ic">← 2026 →</span>'),
  meta(
    ["12 个月宫格，3 列 × 4 行",
     "每格显示：月份名、该月有记录天数、该月关系天气图标、该月平均总分",
     "无记录月份格为禁用态",
     "顶部年份标题与上下年切换"],
    ["点击有记录的月份格", "切换上一年 / 下一年", "返回年视图"],
    [f"点击有记录月份 {to('B3 月视图')}",
     f"点击置灰月份 → 无响应",
     f"返回 {to('B1 年视图')}"],
    ["点击年份后先进入 12 个月的该年维度展示页，再点击某个月进入月视图，不直接落到某个月。",
     "月份格展示该月关系天气（按该月有评估日期的天气综合分平均值映射）。"])))

# B3 月视图
w(screen("B3", "月视图 · 日卡片墙（正常，核心屏）", "B2 点击月份后进入 · 2 列卡片墙",
  phone("", '''<div class="ttl" style="font-size:11px;display:flex;justify-content:space-between;align-items:center">
      <span><span class="ic">◀</span> 2026年11月 <span class="ic">▶</span></span><span class="ic" aria-label="切换为正序" style="font-size:15px">↓</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      本月 🌈 彩虹 · 均分 88 · 亲密度 85</div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:62px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;top:2px;right:3px;font-size:8px">★📝</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>11日</b> 🌈 87</div>
        <div style="position:absolute;bottom:12px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:62px;position:relative">
        <div style="font-size:7.6px"><b>12日</b> ☀ 😌</div>
        <div style="font-size:8px;line-height:1.45;margin-top:2px">日常闲聊，中午聊到各自的午饭，氛围轻松。</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:62px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>13日</b> ⛅ 79</div>
        <div style="position:absolute;bottom:12px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard d" style="min-height:62px;background:#f5f5f5;color:#aaa;align-items:center;justify-content:center;position:relative">
        <div style="text-align:center;font-size:8.5px">14<br>未同步</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #bbb;background:#fff;font-size:8px;padding:0 3px;color:#999">›</div>
      </div>
    </div>''', nav="时间墙"),
  meta(
    ["顶部月份切换器：◀ 2026年11月 ▶，右侧单个方向图标切换月卡正序／倒序；点击年月文字返回月份选择页",
     "顶部摘要：本月关系天气、本月平均总分、本月平均亲密度",
     "日卡片 2 列排列，卡片面积更大以容纳总结态文字",
     "封面态卡片左下角信息条：日期、天气图标、天气分数",
     "卡片角标区：高光标记 ★、收藏标记、备注标记 📝",
     "卡片右下角独立箭头按钮 ›",
     "同屏卡片可处于不同状态，图中第 2 张为总结态、其余为封面态",
     "未同步日卡片置灰并显示「未同步」占位"],
    ["点击卡片主体 → 在封面态与总结态之间切换该张卡片",
     "点击卡片右下角箭头 → 进入日详情",
     "长按卡片 → 底部动作面板",
     "点击 ◀ ▶ 切换上下月", "点击排序图标切换月卡顺序", "点击年月文字返回月份选择页"],
    [f"点击主体 {to('C1 封面态 ⇄ C2 一句话总结态')}",
     f"点击箭头 {to('D1 日详情')}",
     f"长按 {to('C5 底部动作面板')}",
     f"点击年月 {to('B2 月份选择页')}",
     f"未同步日点箭头 {to('D7b 该日未同步')}"],
    ["点击主体切换该张卡片的状态，卡片上的独立箭头进入详情，两个目标各自独立。",
     "月份切换采用顶部切换器，卡片墙 2 列。",
     "未同步日在月视图置灰并标注「未同步」。"])))
endgrp()
print("B 组完成：7 屏")

# B4 月视图周定位态
w(screen("B4", "月视图 · 周定位态", "从 E1 趋势月粒度数据点跳入",
  phone("", '''<div class="ttl" style="font-size:11px;display:flex;justify-content:space-between;align-items:center">
      <span><span class="ic">◀</span> 2026年11月 <span class="ic">▶</span></span><span class="ic" aria-label="切换为正序" style="font-size:15px">↓</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      本月 🌈 彩虹 · 均分 88 · 亲密度 85</div>
    <div class="box" style="font-size:8.6px;padding:3px;display:flex;justify-content:space-between;align-items:center">
      <span>2026 年第 46 周 · 11/9-11/15 · ⛅ · 均分 82</span>
      <span class="ic">显示全月</span></div>
    <div class="g2">
      <div class="dcard" style="min-height:52px;border:1.6px solid #333">9<br><span style="font-size:7px">晴 · 85</span></div>
      <div class="dcard" style="min-height:52px;border:1.6px solid #333">10<br><span style="font-size:7px">多云 · 79</span></div>
      <div class="dcard" style="min-height:52px;border:1.6px solid #333">11<br><span style="font-size:7px">晴 · 86</span></div>
      <div class="dcard" style="min-height:52px;border:1.6px solid #333">12<br><span style="font-size:7px">阴 · 72</span></div>
    </div>
    <div class="g2" style="margin-top:4px">
      <div class="dcard" style="min-height:52px;opacity:.5">16<br><span style="font-size:7px">晴 · 88</span></div>
      <div class="dcard" style="min-height:52px;opacity:.5">17<br><span style="font-size:7px">多云 · 76</span></div>
    </div>''', nav="时间墙"),
  meta(
    ["顶部月份切换器与本月摘要，与 B3 一致",
     "摘要区下方插入一行周摘要：周序号、起止日期、周天气、周均分",
     "周摘要行右侧「显示全月」按钮",
     "该周 7 张卡片加描边高亮，其余卡片常规展示"],
    ["浏览该周卡片", "点击「显示全月」清除高亮", "点击卡片主体切换该张卡片状态",
     "点击右下角箭头进入日详情"],
    [f"显示全月 {to('B3 月视图（普通态）')}",
     f"点击箭头 {to('D1 日详情')}",
     f"切换月份 {to('B3 月视图（普通态）')}"],
    ["进入方式：趋势页月粒度曲线的数据点对应单周，点击后跳转该周起始日所属月份的月视图并自动滚动至该周第一张卡片。",
     "跨月的周在起始日所属月份展示，落在其他月份的日期不加高亮。",
     "点击「显示全月」清除高亮与周摘要行，回到 B3 普通月视图。"])))

# B5 月视图 · 纪念日标签
w(screen("B5", "月视图 · 纪念日标签", "B3 当月某日命中纪念日时的卡片表现",
  phone("", '''<div class="ttl" style="font-size:11px;display:flex;justify-content:space-between;align-items:center">
      <span><span class="ic">◀</span> 2026年11月 <span class="ic">▶</span></span><span class="ic" aria-label="切换为正序" style="font-size:15px">↓</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      本月 🌈 彩虹 · 均分 88 · 亲密度 85</div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:74px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;top:2px;right:3px;font-size:9px">★ 📝</div>
        <div style="position:absolute;bottom:13px;left:2px;right:2px;display:flex;gap:2px;flex-wrap:wrap">
          <span style="background:#ffe1e1;color:#c0392b;border-radius:3px;padding:0 3px;font-size:7px">恋爱三周年</span>
          <span style="background:#e1ecff;color:#1f5fbf;border-radius:3px;padding:0 3px;font-size:7px">生日</span>
        </div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>11日</b> 🌈 87</div>
        <div style="position:absolute;bottom:11px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:74px;position:relative">
        <div style="font-size:7.6px"><b>12日</b> ☀ 😌</div>
        <div style="font-size:8px;line-height:1.45;margin-top:2px">日常闲聊，中午聊到各自的午饭。</div>
        <div style="display:flex;gap:2px;margin-top:2px">
          <span style="background:#e6f7e6;color:#2e7d32;border-radius:3px;padding:0 3px;font-size:7px">结婚纪念日</span>
          <span style="background:#fff3cd;color:#8a6d00;border-radius:3px;padding:0 3px;font-size:7px">+1</span>
        </div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="box d" style="font-size:8px;color:#666;line-height:1.5">
      标签颜色按纪念日固定分配：同一天最多 3 个，超出折叠为「+N」；封面态与总结态均展示。</div>''', nav="时间墙"),
  meta(
    ["纪念日以彩色标签展示在日卡片上，标签文字为纪念日名称",
     "同一纪念日在所有日期上颜色一致，不同纪念日颜色不同，颜色按创建顺序从预置调色板轮转",
     "每张卡片最多展示 3 个标签，超出显示「+N」",
     "标签在封面态与总结态、当天卡片、无消息日与未同步日上均可展示"],
    ["浏览带纪念日标签的卡片", "点击卡片右下角箭头进入日详情"],
    [f"点击箭头 {to('D1 日详情')}",
     f"点击纪念日条目 {to('G6 回忆 · 时间线 Tab')}",
     f"新增纪念日 {to('G8 新增纪念日')}"],
    ["标签只读，点击标签不跳转；进入日详情仍走卡片右下角箭头或卡片主体。",
     "纪念日命中包含重复展开后的发生日，规则见 8.7。",
     "时间墙与时间线读取同一份纪念日数据，颜色保持一致。"])))

# B6 月视图 · 排序图标切换
w(screen("B6", "月视图 · 排序图标切换", "B3 顶部月份切换器旁单图标切换排列顺序",
  phone("", '''<div class="ttl" style="font-size:11px;display:flex;justify-content:space-between;align-items:center">
      <span><span class="ic">◀</span> 2026年11月 <span class="ic">▶</span></span>
      <span class="ic" aria-label="切换为正序" style="font-size:15px">↓</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      本月 🌈 彩虹 · 均分 88 · 亲密度 85</div>
    <div class="g2">
      <div class="dcard" style="min-height:44px">30<br><span style="font-size:7px">晴 · 84</span></div>
      <div class="dcard" style="min-height:44px">29<br><span style="font-size:7px">多云 · 79</span></div>
      <div class="dcard" style="min-height:44px">28<br><span style="font-size:7px">晴 · 86</span></div>
      <div class="dcard" style="min-height:44px">27<br><span style="font-size:7px">阴 · 72</span></div>
    </div>
    ''', nav="时间墙"),
  meta(
    ["顶部月份切换器右侧单个方向图标：向下表示当前倒序，向上表示当前正序；图标有语义提示",
     "倒序：日期从大到小，月末在上；正序：日期从小到大，月初在上",
     "默认倒序，与年视图、月份选择页口径一致"],
    ["点击排序图标在正序与倒序间切换", "切换月份", "点击卡片主体切换状态"],
    [f"切换顺序 {to('B3 月视图（同一组卡片）')}",
     f"点击箭头 {to('D1 日详情')}"],
    ["排序只改变卡片排列顺序，不改变每张卡片各自的两态状态、纪念日标签与周定位高亮。",
     "排序偏好跨会话保留，仅影响月视图排列，不回写后端。"])))

# ═══════════════════════════════════════════════ C 日卡片两态与长按
grp("gc", "C · 日卡片两态与长按（需求 4.4-4.7）",
    "两态互切：封面态 ⇄ 一句话总结态，点击卡片主体在两态之间来回切换。"
    "<b>每张卡片独立切换</b>，点击一张卡片只改变这张卡片的状态，同屏可同时存在封面态与总结态，界面不提供全部切换入口；"
    "默认状态在设置页 H3 显示偏好配置。长按面板含收藏、编辑总结、添加备注，重新评估入口位于日详情 D1。当日已同步但无消息的日期按 C8 的弱化样式呈现。"
    "聊天记录设为不可见时，总结态正文替换为「内容已隐藏」，按 C9 呈现。")

# C1 封面态
w(screen("C1", "日卡片 · 封面态（默认态）", "B3 月视图卡片状态之一",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard" style="min-height:76px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;top:2px;right:3px;font-size:9px">★ 📝</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;
                    font-size:8.5px;padding:2px 3px;display:flex;align-items:center;gap:3px">
          <b>11月11日</b><span>🌈</span><span>87</span></div>
        <div style="position:absolute;bottom:14px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:76px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;
                    font-size:8.5px;padding:2px 3px;display:flex;align-items:center;gap:3px">
          <b>11月12日</b><span>☀</span><span>82</span></div>
        <div style="position:absolute;bottom:14px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:76px;position:relative">
        <div style="font-size:8px;display:flex;justify-content:space-between">
          <span><b>11月13日</b> ⛅ 😌</span><span class="tag">AI</span></div>
        <div style="font-size:8.6px;line-height:1.5;margin-top:3px">
          下午聊了周末的安排，说好一起去看那家新开的书店，晚上又聊回最近的工作。</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:76px;padding:0;position:relative">
        <div style="flex:1;background:#f3f3f3"></div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;
                    font-size:8.5px;padding:2px 3px;display:flex;align-items:center;gap:3px">
          <b>11月14日</b><span>☁</span><span>72</span></div>
        <div style="position:absolute;bottom:14px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>''', nav="时间墙"),
  meta(
    ["服务端为该日期分配的封面图铺满卡片，图片透明区域露出当前主题的卡片底色",
     "左下角信息条：日期、天气图标、天气分数，置于半透明暗色底衬之上以保证图片上的可读性",
     "右上角角标：高光标记 ★、收藏标记、备注标记 📝",
     "右下角独立箭头 ›",
     "同屏第 3 张为总结态，示意两态按张独立切换",
     "同屏第 4 张示意封面图未下载：图片位为当前主题的浅色占位块，不带文字与错误提示，信息条与角标照常展示"],
    ["点击卡片主体切换到一句话总结态", "点击箭头进入日详情", "长按打开动作面板"],
    [f"点击主体 {to('C3 一句话总结态（仅该张卡片）')}",
     f"点击箭头 {to('D1 日详情')}", f"长按 {to('C5 动作面板')}"],
    ["进入月视图时按显示偏好里的默认卡片状态初始化全部卡片，之后每张卡片的状态各自保持，离开月视图回到默认状态。",
     "封面图由服务端按日期分配，同步时预取并按内容哈希缓存在本地；本期全部有消息的日期使用同一张图。",
     "封面图未下载、下载失败或文件损坏时展示浅色占位块，下次同步补拉成功后替换为封面图。",
     "有成功评估结果的日期在封面图上叠加情绪色蒙层，不透明度随主题：纸月历与星图 15%、色域 45%、磨砂玻璃 30%。"])))

# C2 一句话总结态
w(screen("C2", "日卡片 · 一句话总结态", "C1 点击主体后 · 仅该张卡片",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard" style="min-height:94px;position:relative">
        <div style="font-size:8px;display:flex;justify-content:space-between">
          <span><b>11月11日</b> 🌈 😊</span><span class="tag k">已编辑</span></div>
        <div style="font-size:8.6px;line-height:1.5;margin-top:3px">
          今天聊了明年春天的旅行计划，先定了想去的两座城市，又一起翻了住处和路线，
          互相分享了很多期待，最后说好这个周末一起把行程表落下来。</div>
        <div style="position:absolute;bottom:2px;left:3px;font-size:8px">★ 📝</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:94px;position:relative">
        <div style="font-size:8px;display:flex;justify-content:space-between">
          <span><b>11月12日</b> ☀ 😌</span><span class="tag">AI</span></div>
        <div style="font-size:8.6px;line-height:1.5;margin-top:3px">
          日常闲聊，中午聊到各自的午饭，晚上说了几句工作上的小事，氛围轻松。</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="lbl">来源标识</div>
    <div class="box" style="font-size:8.5px;padding:3px">
      <span class="tag k">已编辑</span> 用户改过 ·
      <span class="tag">AI</span> AI 原始总结</div>''', nav="时间墙"),
  meta(
    ["总结文字占据卡片主体，上限 120 字在卡片内完整展示不截断",
     "顶部一行：日期、天气图标、情绪图标",
     "总结右上角来源标识：「已编辑」或「AI」",
     "角标区：高光 ★、收藏、备注 📝",
     "右下角独立箭头 ›"],
    ["点击卡片主体切回封面态", "点击箭头进入日详情", "长按打开动作面板"],
    [f"点击主体 {to('C1 封面态（仅该张卡片）')}",
     f"点击箭头 {to('D1 日详情')}", f"长按 {to('C5 动作面板')}"],
    ["界面标明总结来源：用户编辑过显示「已编辑」标签，未编辑显示「AI」标签。",
     "总结上限 120 字：卡片宽 179pt、可用高 193pt，13pt 字号下可排 10 行每行约 12 字，120 字在不缩小字号的前提下完整落下。"])))

# C3 评估缺失降级
w(screen("C3", "日卡片 · 评估缺失降级（异常/首次）", "评估未完成或失败时的卡片表现",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard" style="min-height:70px;padding:0;position:relative">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;top:2px;left:3px;font-size:8.5px;background:#fff;padding:0 2px">15</div>
        <div style="position:absolute;top:2px;right:3px;font-size:9px">⏳</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:70px;position:relative">
        <div style="font-size:8px">16 ⏳</div>
        <div style="font-size:9px;color:#999;line-height:1.5;margin-top:3px">今天还没有总结</div>
        <div style="font-size:8px;color:#777;margin-top:auto">评估进行中…</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="lbl">总结为空时的三种文案</div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.7">
      评估未完成 → 今天还没有总结<br>
      评估失败 → 总结生成失败<br>
      未同步日 → 这天还没有同步</div>''', nav="时间墙"),
  meta(
    ["封面态照常展示服务端分配的封面图，不叠加情绪色蒙层",
     "天气图标显示 ⏳ 待评估 PENDING",
     "总结态按三种情形显示对应浅灰文案",
     "卡片底部提供对应操作提示", "两态切换继续可用"],
    ["点击主体仍可在封面态与总结态之间切换", "点击箭头进入日详情查看评估状态", "长按打开动作面板"],
    [f"点击箭头（评估中） {to('D3 评估中')}",
     f"点击箭头（评估失败） {to('D4 评估失败')}",
     f"长按 {to('C5 动作面板')}"],
    ["总结为空时按评估未完成、评估失败、未同步三种情形显示不同文案，均为浅灰色。",
     "评估未完成或失败的日期没有情绪类型，封面图上不叠加蒙层；封面图未下载时同样展示浅色占位块。"])))

# C4 未同步日卡片
w(screen("C4", "日卡片 · 未同步日", "该日期在服务端存在、本地尚未拉取",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard d" style="min-height:70px;background:#f5f5f5;color:#aaa;align-items:center;justify-content:center;position:relative">
        <div style="text-align:center;font-size:9px;line-height:1.6">
          <span style="font-size:18px;font-weight:700">14</span><br>未同步</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #bbb;background:#fff;font-size:8px;padding:0 3px;color:#999">›</div>
      </div>
      <div class="dcard d" style="min-height:70px;background:#f5f5f5;color:#aaa;align-items:center;justify-content:center;position:relative">
        <div style="text-align:center;font-size:9px;line-height:1.6">
          <span style="font-size:18px;font-weight:700">17</span><br>未同步</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #bbb;background:#fff;font-size:8px;padding:0 3px;color:#999">›</div>
      </div>
    </div>
    <div class="hr"></div>
    <div class="box" style="font-size:9px">点击箭头进入日详情的未同步空状态，<br>在那里可「同步这一天」</div>''', nav="时间墙"),
  meta(
    ["卡片整体置灰", "显示日期与「未同步」占位标识",
     "卡片主体为占位区，长按可编辑总结与备注", "右下角箭头进入日详情"],
    ["点击右下角箭头进入日详情未同步态"],
    [f"点击箭头 {to('D7b 该日未同步（提供「同步这一天」）')}"],
    ["未同步日在月视图置灰并标注「未同步」，单日同步入口放在日详情（D7b）。"])))

# C5 长按动作面板
w(screen("C5", "日卡片长按 · 底部动作面板", "B3 / C1-C3 长按卡片后弹出",
  phone("2026年11月", '''<div class="row" style="gap:5px;opacity:.45">
      <div class="dcard" style="min-height:52px"><div class="img" style="flex:1;border:0"></div></div>
      <div class="dcard" style="min-height:52px"><div class="img" style="flex:1;border:0"></div></div>
    </div>
    <div class="ovl"><div class="sheet">
      <div style="font-size:9px;color:#666;text-align:center">11月11日</div>
      <div class="hr"></div>
      <div class="btn">★ 收藏</div>
      <div class="btn">编辑总结</div>
      <div class="btn">添加备注</div>
      <div class="hr"></div>
      <div class="btn">取消</div>
    </div></div>''', nav="时间墙"),
  meta(
    ["底部动作面板，顶部显示日期",
     "操作项：收藏 / 取消收藏、编辑总结、添加备注 / 编辑备注、取消",
     "重新评估入口位于日详情"],
    ["点击「收藏」切换 favorite", "点击「编辑总结」", "点击「添加备注」", "点击「取消」或遮罩关闭"],
    [f"收藏 → 写 DayCardUserData.favorite，关闭面板 {to('B3 月视图（标记刷新）')}",
     f"编辑总结 {to('C6 编辑一句话总结')}",
     f"添加备注 {to('C7 添加 / 编辑备注')}",
     f"取消 {to('B3 月视图')}"],
    ["菜单形态为底部动作面板。",
     "重新评估入口位于日详情 D1。"])))

# C6 编辑总结
w(screen("C6", "编辑一句话总结", "C5 / D1 进入 · 上限 120 字",
  phone("编辑总结", '''<div class="lbl">11月11日</div>
    <div class="inp" style="min-height:66px;color:#111;font-size:9.5px;line-height:1.6">
      今天聊了明年春天的旅行计划，先定了想去的两座城市，又一起翻了住处和路线，
      互相分享了很多期待，最后说好这个周末一起把行程表落下来。</div>
    <div style="display:flex;justify-content:flex-end;font-size:8.5px;color:#666">
      <span>72 / 120</span></div>
    <div class="btn">恢复为 AI 总结</div>
    <div class="hr"></div>
    <div class="lbl">AI 原始总结</div>
    <div class="box d" style="font-size:9px;color:#777">日常闲聊，氛围轻松。</div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">取消</div><div class="btn pri">保存</div></div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["文本输入框，预填当前展示的总结",
     "实时字数计数 72 / 120",
     "「恢复为 AI 总结」按钮（AI 原始总结为空时置灰）",
     "AI 原始总结只读对照区", "取消 / 保存按钮"],
    ["编辑文本", "点击「恢复为 AI 总结」（输入框替换为 AI 原始总结）",
     "点击保存", "点击取消或返回"],
    [f"保存 → 写 userSummary，来源标识变「已编辑」 {to('调用来源屏')}",
     f"恢复为 AI 总结并保存 → 清空 userSummary，标识回「AI」 {to('调用来源屏')}",
     f"有改动点返回 {to('C7a 未保存二次确认')}",
     f"无改动点返回 {to('调用来源屏')}"],
    ["用户总结同样受 120 字限制，超出时禁用保存并提示「总结不超过 120 字」。",
     "提供「恢复为 AI 总结」能力。",
     "未保存退出需二次确认。",
     "无评估的日期也允许编辑总结。"])))

# C7 备注
w(screen("C7", "添加 / 编辑备注", "C5 / D1 进入 · 上限 200 字",
  phone("备注", '''<div class="lbl">11月11日</div>
    <div class="inp" style="min-height:84px;color:#111;font-size:9.5px">
      这天她提到想去北海道看雪，<br>记一下，冬天可以安排。</div>
    <div style="display:flex;justify-content:flex-end;font-size:8.5px;color:#666">
      <span>28 / 200</span></div>
    <div class="box" style="font-size:8.5px;padding:3px">
      备注非空时，日卡片两态均显示 📝 标记</div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">取消</div><div class="btn pri">保存</div></div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["多行文本输入框", "实时字数计数 28 / 200",
     "备注标记说明", "取消 / 保存按钮"],
    ["编辑备注文本", "点击保存", "点击取消或返回"],
    [f"保存 → 写 DayCardUserData.note，卡片显示 📝 {to('调用来源屏')}",
     f"有改动点返回 {to('C8a 未保存二次确认')}",
     f"无改动点返回 {to('调用来源屏')}"],
    ["备注字数上限 200 字，超出时禁用保存并提示「备注不超过 200 字」。",
     "备注非空时在日卡片角标区增加备注图标 📝。",
     "未保存退出需二次确认，文案「备注尚未保存，确认放弃修改？」。"])))

# C8 无消息日弱化卡片
w(screen("C8", "日卡片 · 当日无消息（弱化样式）", "该日期已同步，文件内消息为空",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard" style="min-height:70px;padding:0;position:relative;box-shadow:2px 2px 0 #111">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>19日</b> ☀ 85</div>
        <div style="position:absolute;bottom:12px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:70px;border:0;background:#fafafa;opacity:.4;position:relative">
        <div style="font-size:7.6px;color:#999"><b>20日</b></div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #ccc;background:#fff;font-size:8px;padding:0 3px;color:#aaa">›</div>
      </div>
    </div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:70px;border:0;background:#fafafa;opacity:.4;position:relative">
        <div style="font-size:7.6px;color:#999"><b>21日</b></div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #ccc;background:#fff;font-size:8px;padding:0 3px;color:#aaa">›</div>
      </div>
      <div class="dcard" style="min-height:70px;position:relative;box-shadow:2px 2px 0 #111">
        <div style="font-size:7.6px"><b>22日</b> ⛅ 😌</div>
        <div style="font-size:8px;line-height:1.45;margin-top:2px">下午聊了周末的安排，晚上互道晚安。</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="lbl">写过总结或备注后，卡片恢复正常</div>
    <div class="g2">
      <div class="dcard" style="min-height:40px;position:relative;box-shadow:2px 2px 0 #111">
        <div style="font-size:7.6px"><b>20日</b> <span class="tag k">已编辑</span></div>
        <div style="font-size:8px;line-height:1.4;margin-top:2px">今天各自忙，没顾上聊天。</div></div>
      <div class="box d" style="font-size:7.8px;color:#666;align-self:start">
        写过总结或备注后，这张卡片重新显示内容</div>
    </div>''', nav="时间墙"),
  meta(
    ["无消息日卡片：只显示日期一项，不展示封面图、天气图标、情绪图标、分数与总结区",
     "底色取主题最浅中性色，整卡不透明度 40%，日期文字取次级文字色",
     "不展示边框与投影，与有消息卡片的层次差异来自投影的有无",
     "右下角箭头按钮保留",
     "用户写入总结或备注后恢复全不透明并展示该内容"],
    ["点击卡片主体 → 无响应，两态切换不适用",
     "点击右下角箭头 → 进入日详情",
     "长按卡片 → 底部动作面板"],
    [f"点击箭头 {to('D7a 当日无消息')}",
     f"长按 {to('C5 动作面板（收藏 / 编辑总结 / 添加备注 三项可用）')}",
     f"写入总结 {to('C6 编辑一句话总结')}"],
    ["无消息日在月视图弱化呈现，使注意力落在有消息的卡片上，月视图的滚动浏览节奏由有消息的卡片决定。",
     "弱化样式与未同步日的置灰占位是两种不同呈现：无消息日不显示占位文字，未同步日显示「未同步」并提供同步入口。",
     "用户写入内容后该日期不再属于弱化样式。"])))

# C9 聊天记录不可见
w(screen("C9", "日卡片 · 聊天记录不可见", "设置中将聊天记录设为不可见后 · 月视图总结态替换文案",
  phone("2026年11月", '''<div class="row" style="gap:5px">
      <div class="dcard" style="min-height:94px;position:relative">
        <div style="font-size:8px;display:flex;justify-content:space-between">
          <span><b>11月11日</b> 🌈 😊</span></div>
        <div style="font-size:8.6px;line-height:1.5;margin-top:3px;color:#999">内容已隐藏</div>
        <div style="position:absolute;bottom:2px;left:3px;font-size:8px">★ 📝</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:94px;padding:0;position:relative;box-shadow:2px 2px 0 #111">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>12日</b> ☀ 82</div>
        <div style="position:absolute;bottom:12px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:94px;position:relative">
        <div style="font-size:8px;display:flex;justify-content:space-between">
          <span><b>11月13日</b> ⛅ 😌</span></div>
        <div style="font-size:8.6px;line-height:1.5;margin-top:3px;color:#999">内容已隐藏</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard" style="min-height:94px;padding:0;position:relative;box-shadow:2px 2px 0 #111">
        <div class="img" style="flex:1;border:0;font-size:8px">封面图</div>
        <div style="position:absolute;bottom:0;left:0;right:0;background:rgba(0,0,0,.55);color:#fff;font-size:7.6px;padding:1px 3px">
          <b>14日</b> ☀ 89</div>
        <div style="position:absolute;bottom:12px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
    </div>
    <div class="lbl">隐藏替换的是什么：总结正文与来源标识</div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.55">
      总结态正文统一替换为「内容已隐藏」，<span class="tag k">已编辑</span> / <span class="tag">AI</span>
      来源标识一并去掉。封面态照常展示——封面由情绪分生成，不含聊天原文。</div>
    <div class="box d" style="font-size:8px;color:#666;line-height:1.5">
      长按面板只剩「收藏 / 取消收藏」：编辑总结与添加备注入口隐藏，避免经编辑框读到原文。</div>''', nav="时间墙"),
  meta(
    ["总结态正文替换为「内容已隐藏」，不展示总结文字与来源标识",
     "封面态不受影响：封面、日期、天气、情绪与分数照常展示",
     "同屏混合两种状态仅用于对照；真实情况是设备级开关，全天一致",
     "长按面板精简为收藏 / 取消收藏"],
    ["点击卡片主体 → 总结态与封面态仍可切换（隐藏的是正文，不是交互）",
     "点击右下角箭头 → 进入日详情的不可见呈现",
     "长按卡片 → 精简动作面板"],
    [f"点击箭头 {to('D9 聊天记录不可见')}",
     f"长按 {to('C5 动作面板（精简：仅收藏）')}",
     f"改回可见 {to('C2 一句话总结态（恢复正常总结）')}"],
    ["需求 12.4：不可见只影响展示，不影响数据；聊天记录、总结、亮点照常同步与保存，AI 评估照常执行。",
     "封面由情绪分生成，不含聊天原文，因此封面态无需隐藏。",
     "来源标识会暗示这天是否被编辑过，与正文一起隐藏。",
     "隐藏是本机设备级开关，不随用户偏好回写后端。"])))

# C10 当天卡片
w(screen("C10", "日卡片 · 当天进行中", "月视图中当天的卡片",
  phone("2026年12月", '''<div class="ttl" style="font-size:11px">
      <span class="ic">◀</span><span>2026年12月</span><span class="ic">▶</span></div>
    <div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      本月 ⛅ 多云 · 均分 80 · 亲密度 78</div>
    <div class="row" style="gap:5px">
      <div class="dcard" style="min-height:78px;position:relative;border:1.6px solid #333">
        <div style="display:flex;justify-content:space-between;font-size:7.6px">
          <span><b>12月1日</b>
            <span style="background:#333;color:#fff;border-radius:3px;padding:0 3px;font-size:6.5px">今天</span></span>
          <span>📝</span></div>
        <div style="font-size:8.2px;color:#999;line-height:1.5;margin-top:10px">今天正在进行中</div>
        <div style="display:flex;gap:2px;margin-top:4px">
          <span style="background:#ffe1e1;color:#c0392b;border-radius:3px;padding:0 3px;font-size:7px">恋爱三周年</span></div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #111;background:#fff;font-size:8px;padding:0 3px">›</div>
      </div>
      <div class="dcard d" style="min-height:78px;background:#f5f5f5;color:#aaa;align-items:center;justify-content:center;position:relative">
        <div style="text-align:center;font-size:8.5px">30<br>昨天</div>
        <div style="position:absolute;bottom:2px;right:2px;border:1px solid #bbb;background:#fff;font-size:8px;padding:0 3px;color:#999">›</div>
      </div>
    </div>
    <div class="lbl">当天卡片可用操作</div>
    <div class="box" style="font-size:8.4px;padding:3px;line-height:1.75">
      <b>可用</b>：收藏 / 取消收藏　·　添加备注<br>
      <span style="color:#bbb"><b>置灰</b>：编辑总结　·　重新评估　·　互动统计　·　对话流</span></div>''', nav="时间墙"),
  meta(
    ["当天卡片展示日期与「今天」标识",
     "不展示总结、天气评分、情绪、互动统计与对话流",
     "可用操作仅「添加备注」与「收藏 / 取消收藏」",
     "编辑总结、重新评估、互动统计、对话流等置灰不可用",
     "当天有备注时展示备注图标；命中纪念日时展示纪念日标签"],
    ["长按卡片打开动作面板（仅收藏与备注可用）",
     "添加备注", "收藏 / 取消收藏"],
    [f"添加备注 {to('C7 添加 / 编辑备注')}",
     f"长按 {to('C5 动作面板（当天仅收藏与备注可用）')}"],
    ["「今天」按设备本地日期判定。",
     "跨入次日并完成同步与评估后，该卡片转为普通日卡片，按 4.6 正常展示两态。",
     "当天卡片的置灰项只影响操作入口，不影响卡片上的纪念日标签与备注图标。"])))
endgrp()
print("C 组完成：10 屏")

# ═══════════════════════════════════════════════ D 日详情与评估
grp("gd", "D · 日详情与评估（需求 4.8-4.10 / 6 / 12.4）",
    "由 B3 卡片右下角箭头进入。沟通比由客户端从互动统计计算，沟通比 &lt;40 时日天气映射为雾并显示提示行。"
    "亮点与有趣内容只读。当日无消息与该日未同步为两种独立空状态。"
    "聊天记录设为不可见时取 D9 的呈现：隐藏全部消息呈现、亮点、有趣内容与一句话总结，保留分数与互动统计。"
    "D1a、D1b 是 D1 对话流的消息形态，不是另一个页面。")

# D1 对话流
w(screen("D1", "日详情 · 对话流（评估成功，核心屏）", "B3 点击卡片右下角箭头进入",
  phone("11月11日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      🌈 彩虹 · 😊 开心 82 · 总分 88 · 亲密度 85 · 沟通比 85</div>
    <div class="box d" style="font-size:9px;display:flex;justify-content:space-between">
      <span>▸ 互动统计</span><span>展开</span></div>
    <details open><summary style="font-size:9px;font-weight:700">▾ 对话流 · 4 条</summary>
    <div class="lbl" style="margin-left:auto">09:12</div>
    <div class="bub">早安，今天天气不错</div>
    <div class="lbl">09:14</div>
    <div class="bub me">刚醒，准备出门了</div>
    <div class="lbl" style="margin-left:auto">09:18</div>
    <div class="bub">要不要周末去看看那家店</div>
    <div class="lbl">09:21</div>
    <div class="bub me">好啊，我查下营业时间</div>
    </details>
    <div class="lbl">备注</div>
    <div class="box d" style="font-size:8.5px">周末一起去看看那家店，记得提前预约。</div>
    <div class="hr"></div>
    <div class="lbl">亮点（只读）</div>
    <div class="box d" style="font-size:8.5px">一起确定了旅行日期</div>
    <div class="lbl">有趣内容（只读）</div>
    <div class="box d" style="font-size:8.5px">互相吐槽表情包</div>''',
    nav="时间墙", ics='<span class="ic">←</span><span class="ic">⋯</span>'),
  meta(
    ["顶部评估条：天气、情绪、总分、亲密度、沟通比（缺失时显示「--」）",
     "「互动统计」折叠区（默认展开状态由 H3 显示偏好控制）",
     "「对话流」标题显示条数，默认展开；点击标题切换折叠与展开，仅隐藏消息列表",
     "文本气泡对话流，左右区分双方，气泡外标注 HH:mm",
     "非文本消息的形态见 D1a、D1b",
     "非空备注以只读区展示，独立于对话流折叠状态",
     "亮点区与有趣内容区（只读，不可编辑）",
     "右上角 ⋯ 菜单：重新评估、标记为高光、编辑总结、编辑备注、收藏"],
    ["展开互动统计", "点击对话流标题折叠或展开", "滚动浏览对话流", "点击 ⋯ 打开操作菜单", "点击「重新评估」", "点击「标记为高光」",
     "编辑总结 / 备注 / 切换收藏"],
    [f"展开统计 {to('D2 互动统计展开')}",
     f"重新评估 {to('D3 评估中')}",
     f"标记为高光 → 生成手动高光 {to('G1 高光列表可见')}",
     f"编辑总结 {to('C6')}", f"编辑备注 {to('C7')}",
     f"返回 {to('B3 月视图')}"],
    ["亮点与有趣内容只读展示，不可编辑。",
     "「标记为高光」入口在日详情提供，手动高光类型固定为综合高光。",
     "「重新评估」入口仅在本屏提供。",
     "消息按时间顺序排列，我方靠右、对方靠左，时间标在气泡外。"])))

# D1a 消息形态
w(screen("D1a", "日详情 · 消息形态：引用、图片、语音、视频、表情", "D1 对话流内，遇到对应类型时",
  phone("11月11日", '''
    <div class="lbl">09:26</div>
    <div class="bub me" style="padding:0;overflow:hidden">
      <div style="background:#ddd;padding:3px 5px;font-size:8px;color:#444;white-space:normal;overflow-wrap:anywhere">李安娜<br>你的朋友圈很有趣，大家都在认真记录生活。上周分享的那段旅行照片和路线我都看完了，也想和你一起去走走。</div>
      <div style="padding:4px 5px">哈哈哈，职业风也是一种独特风格</div>
    </div>
    <div class="lbl" style="margin-left:auto">09:31</div>
    <div class="bub" style="padding:3px">
      <div class="img" style="width:92px;height:68px">图片<br>1080 × 1440</div>
    </div>
    <div class="lbl">09:33</div>
    <div class="bub me" style="display:flex;justify-content:space-between;gap:8px;min-width:96px">
      <span>语音</span><span>0:07</span>
    </div>
    <div class="lbl" style="margin-left:auto">09:40</div>
    <div class="bub" style="padding:3px">
      <div class="img" style="width:108px;height:62px">视频<br>▶ 0:48</div>
    </div>
    <div class="lbl">09:41</div>
    <div class="bub me" style="width:52px;height:52px;display:flex;align-items:center;justify-content:center">表情</div>
    ''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["引用回复：回复正文在气泡内，上方灰色引用条显示被引用人与完整文本", "图片：斜线占位框，标注「图片」与缩略图宽高，不加载图片", "语音条：标注「语音」与时长，无转写", "视频：斜线占位卡片，标注「视频」与播放时长", "表情：固定大小的「表情」占位块，不加载表情图"],
    ["滚动浏览", "返回 D1 的评估与菜单区"],
    [f"这些形态都不可点击，不打开媒体、不跳转", f"返回 {to('B3 月视图')}"],
    ["引用正文取 appmsg/title；文本引用完整换行展示，不限制行数与码点数。媒体引用写类型占位，不展示其中的 XML。", "语音时长由 voicelength 毫秒换算，四舍五入到秒；视频时长直接用 playlength 秒。字段缺失时不显示 0:00。", "日文件没有媒体字节。图片宽高取 cdnthumbwidth、cdnthumbheight；表情的 desc 是编码串，不解码、不展示。", "字数只统计文本。引用回复只计回复正文，被引用内容不计。"])))

# D1b 消息形态
w(screen("D1b", "日详情 · 消息形态：链接、文件、位置、转账、红包、通话、系统", "D1 对话流内，遇到对应类型时",
  phone("11月11日", '''
    <div class="lbl" style="margin-left:auto">10:02</div>
    <div class="bub" style="max-width:88%">
      <b>世博源</b>
      <div style="color:#555">世博大道1368号</div>
      <div class="lbl">链接</div>
    </div>
    <div class="lbl">10:16</div>
    <div class="bub me" style="max-width:88%">
      <b>尽职调查问题清单.xlsx</b>
      <div class="lbl">文件 · 13.7 KB</div>
    </div>
    <div class="lbl" style="margin-left:auto">11:05</div>
    <div class="bub" style="max-width:88%">
      <b>晶晨半导体</b>
      <div style="color:#555">上海市浦东新区康桥镇康桥绿洲E5栋</div>
      <div class="lbl">位置</div>
    </div>
    <div class="lbl">14:20</div>
    <div class="bub me" style="max-width:78%">
      <b>￥520.00</b>
      <div class="lbl">转账 · 待收款</div>
    </div>
    <div class="lbl" style="margin-left:auto">18:02</div>
    <div class="bub" style="max-width:70%">
      <b>微信红包</b>
      <div class="lbl">红包</div>
    </div>
    <div style="text-align:center;font-size:8.5px;color:#666;padding:2px 0">20:19 · 视频通话 · 通话时长 17:09</div>
    <div style="text-align:center;font-size:8.5px;color:#888;padding:2px 0">「玲玲」撤回了一条消息</div>
    ''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["链接卡片：标题、摘要、类型标注「链接」，不显示网址", "文件卡片：文件名与可读大小", "位置卡片：地点名与地址，无地图", "转账卡片：金额与收款状态", "红包卡片：只显示「微信红包」，无金额", "通话与系统消息居中，不使用左右气泡"],
    ["滚动浏览"],
    [f"卡片与居中行都不可点击，不打开链接、文件、地图或支付页"],
    ["链接标题是「当前版本不支持展示该内容，请升级至最新版本。」时，卡片改为「链接 · 当前无法展示内容」。", "文件大小由 totallen 字节换算：B、KB、MB、GB，KB 及以上保留 1 位小数。", "转账状态只看 paysubtype：1 待收款，3 已收款，4 已退还。不使用 des 里的升级提示。金额缺失时显示「微信转账」。", "红包不从任何字段推断金额。通话用 room_type 区分语音与视频，结果文字用 VoIPBubbleMsg/msg。系统消息优先显示撤回说明，其余不能识别的系统 XML 显示「系统消息」。", "字段解析失败时，该条显示「暂不支持展示这条消息」，不回退为 XML 原文。"])))

# D2 互动统计
w(screen("D2", "日详情 · 互动统计展开（12 项图形化）", "D1 展开折叠区后",
  phone("11月11日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      ▾ 互动统计</div>
    <div class="row" style="gap:4px">
      <div class="box" style="text-align:center;font-size:8.5px;padding:3px">
        <b style="font-size:13px">146</b><br>消息总条数</div>
      <div class="box" style="text-align:center;font-size:8.5px;padding:3px">
        <b style="font-size:13px">2,380</b><br>消息总字数</div>
    </div>
    <div class="lbl">条数占比</div>
    <div style="display:flex;height:13px;border:1px solid #999;font-size:8px">
      <div style="flex:62;background:#111;color:#fff;text-align:center">我 62%</div>
      <div style="flex:38;background:#ddd;text-align:center">TA 38%</div></div>
    <div class="lbl">字数占比</div>
    <div style="display:flex;height:13px;border:1px solid #999;font-size:8px">
      <div style="flex:55;background:#111;color:#fff;text-align:center">我 55%</div>
      <div style="flex:45;background:#ddd;text-align:center">TA 45%</div></div>
    <div class="row" style="gap:4px">
      <div class="box" style="text-align:center;font-size:8px;padding:2px">
        <b>16.3</b><br>平均字数</div>
      <div class="box" style="text-align:center;font-size:8px;padding:2px">
        <b>14/19</b><br>双方均值</div>
    </div>
    <div class="lbl">时间轴</div>
    <div class="box" style="font-size:8px;padding:2px;display:flex;justify-content:space-between">
      <span>08:12 首条</span><span>──────</span><span>23:41 末条</span></div>
    <div class="g3" style="gap:3px">
      <div class="box" style="text-align:center;font-size:7.5px;padding:2px"><b>5</b><br>对话段</div>
      <div class="box" style="text-align:center;font-size:7.5px;padding:2px"><b>38</b><br>最长段</div>
      <div class="box" style="text-align:center;font-size:7.5px;padding:2px"><b>4分</b><br>间隔中位</div>
    </div>
    <div class="lbl">沟通比 85</div>
    <div class="box" style="font-size:7.8px;padding:3px;line-height:1.7">
      投入对等 88 · 发起对等 80<br>响应对等 86 · 接续对等 84
      <div style="color:#666;margin-top:1px">看双方是否对等，不看聊得多少</div></div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["1-2 数值卡片：消息总条数、总字数",
     "3-4 条数双色堆叠条 + 百分比标注",
     "5-6 字数双色堆叠条 + 百分比标注",
     "7-8 平均每条字数、双方平均并列卡片",
     "9 首末消息时间轴起止标注",
     "10-12 连续对话段数、最长连续条数、回复间隔中位数",
     "沟通比区：总分值与投入、发起、响应、接续四个分项对等度",
     "沟通比缺失时该区显示「--」与一句说明"],
    ["折叠统计区", "滚动查看全部 12 项与沟通比分项"],
    [f"折叠 {to('D1 对话流')}"],
    ["统计项按固定顺序呈现并图形化：占比用双色水平堆叠条，时间用时间轴，其余用数值卡片。",
     "连续对话段判定：相邻消息间隔超过 30 分钟视为新段。",
     "沟通比由客户端从本屏同一份互动统计计算，四个分项为投入对等 0.30、发起对等 0.25、"
     "响应对等 0.25、接续对等 0.20，分项不可用时剔除并按剩余权重归一化。",
     "消息总条数少于 4 条时沟通比缺失，不参与天气判定与趋势曲线。"])))

# D3 评估中
w(screen("D3", "日详情 · 评估中（加载中）", "首次评估或点击重新评估后",
  phone("11月15日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      ⏳ 评估中…</div>
    <div class="skel" style="width:80%"></div>
    <div class="skel" style="width:55%"></div>
    <div class="hr"></div>
    <div class="bub">今天加班到很晚</div>
    <div class="bub me">辛苦了，早点休息</div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["评估状态条「评估中…」", "评估结果区骨架占位",
     "对话流正常展示", "统计区可展开（本地计算，与 AI 评估相互独立）"],
    ["浏览对话流", "展开互动统计", "返回月视图"],
    [f"评估成功 {to('D1 对话流（评估结果填充）')}",
     f"评估失败 {to('D4 评估失败')}", f"返回 {to('B3 月视图')}"],
    None)))

# D4 评估失败
w(screen("D4", "日详情 · 评估失败（异常恢复）", "AI 调用失败或 JSON 解析失败",
  phone("11月16日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      ⚠ 评估失败
      <div style="font-size:8.5px;color:#555;margin-top:2px">AI 返回内容解析失败</div></div>
    <div class="btn" style="width:100%">重试评估</div>
    <div class="hr"></div>
    <div class="bub">在忙吗</div>
    <div class="bub me">刚开完会</div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["失败状态条与失败原因", "「重试评估」按钮",
     "对话流正常展示", "已有评估数据保留不被清空"],
    ["点击「重试评估」", "浏览对话流", "展开互动统计", "编辑总结（无评估也可编辑）"],
    [f"重试成功 {to('D1 对话流')}", f"重试仍失败 {to('D4 本屏')}",
     f"编辑总结 {to('C6')}"],
    ["评估失败时保留已有数据，同步与对话流继续可用；卡片总结状态显示「总结生成失败」。"])))

# D5 待重评
w(screen("D5", "日详情 · 待重新评估（状态提示）", "该日期聊天文件变更后",
  phone("11月10日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      ↻ 待重评
      <div style="font-size:8.5px;color:#555;margin-top:2px">聊天文件已更新，当前评估基于旧版本</div></div>
    <div class="btn pri" style="width:100%">重新评估</div>
    <div class="hr"></div>
    <div class="box" style="font-size:9px;padding:3px">
      ☀ 晴 · 😌 平静 72 · 总分 80 · 亲密度 78 · 沟通比 74
      <div style="font-size:8px;color:#777">以上为上次评估结果</div></div>
    <div class="bub">刚补了几条消息</div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["待重评状态条与原因说明",
     "沿用上次成功评估的分数、天气、情绪与总结",
     "「重新评估」按钮", "旧评估结果正常展示"],
    ["点击「重新评估」", "继续浏览旧结果"],
    [f"重新评估 {to('D3 评估中')}",
     f"评估完成 → 覆盖 AI 原始结果、evalVersion 加 1 {to('D1 对话流')}"],
    ["评估缓存键 = 日期 + 聊天文件哈希 + 提示词版本号。该日期聊天文件变更时进入 STALE。",
     "STALE 期间沿用上次成功评估的分数、天气、封面与情绪着色参与各处计算，卡片角标显示「待重评」。",
     "提示词版本策略：新版本对其生效后新同步的日期生效；历史日期保留原结果与原 promptVersion，手动点击「重新评估」时使用当前版本。"])))

# D6 单向对话
w(screen("D6", "日详情 · 单向对话提示", "沟通比低于 40 时",
  phone("11月18日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      🌫 雾 · 😐 中性 48 · 总分 52 · 亲密度 50 · 沟通比 23</div>
    <div class="box" style="font-size:8.5px;padding:3px;border-style:dashed">
      ⓘ 这天的对话偏单向
      <div style="color:#666;margin-top:1px">一方发得多，另一方回得少</div></div>
    <div class="btn" style="width:100%">重新评估</div>
    <div class="hr"></div>
    <div class="bub me">在吗</div>
    <div class="bub me">今天开会好累</div>
    <div class="bub me">晚上想吃火锅</div>
    <div class="bub">嗯</div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["天气显示为 🌫 雾（沟通比 &lt;40 的判定结果）",
     "提示行「这天的对话偏单向」与一句原因说明",
     "顶部评估条照常展示沟通比数值",
     "封面与分数仍按评估结果展示",
     "「重新评估」按钮"],
    ["点击「重新评估」", "展开互动统计查看四个分项", "浏览对话流"],
    [f"重新评估 {to('D3 评估中')}",
     f"展开统计看分项 {to('D2 互动统计展开')}",
     f"沟通比回到 ≥40 → 天气按分数区间映射 {to('D1 对话流')}"],
    ["沟通比由客户端从互动统计计算，不由 AI 输出，重新评估不改变沟通比。",
     "沟通比 &lt;40 → 日天气映射为雾，日详情显示单向对话提示行。",
     "沟通比只看双方对等程度：少量来回对等的对话得高分，一方刷屏另一方零星回应得低分。"])))

# D7a 当日无消息
w(screen("D7a", "日详情 · 当日无消息（空状态）", "该日期已同步，文件内消息为空",
  phone("11月20日", '''<div class="ctr">
    <div class="img" style="width:50px;height:50px">空</div>
    <div style="font-size:10.5px;font-weight:700">这天没有聊天记录</div>
    <div class="box" style="width:100%;font-size:9px;color:#555">
      该日期已同步，文件内消息为空</div>
    <div class="lbl" style="align-self:flex-start">备注</div>
    <div class="box d" style="width:100%;font-size:8.5px;text-align:left">这天一起散步，记下路边新开的店。</div>
    <div class="btn" style="width:100%">写一句话总结</div>
    <div class="btn" style="width:100%">添加备注</div>
  </div>''', nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["空状态标题「这天没有聊天记录」",
     "说明行「该日期已同步，文件内消息为空」",
     "已保存的非空备注以只读区展示；备注为空时不显示",
     "「写一句话总结」与「添加备注」按钮",
     "操作限于编辑总结与备注"],
    ["点击「写一句话总结」", "点击「添加备注」", "返回月视图"],
    [f"写总结 {to('C6 编辑一句话总结')}",
     f"添加备注 {to('C7 备注')}", f"返回 {to('B3 月视图')}"],
    ["当日无消息与该日未同步为两种独立空状态，文案与可执行操作不同。",
     "无评估日期允许用户编辑一句话总结。"])))

# D7b 该日未同步
w(screen("D7b", "日详情 · 该日未同步（空状态）", "该日期在服务端存在，本地尚未拉取",
  phone("11月14日", '''<div class="ctr">
    <div class="img d" style="width:50px;height:50px">未同步</div>
    <div style="font-size:10.5px;font-weight:700">这天还没有同步</div>
    <div class="box" style="width:100%;font-size:9px;color:#555">
      该日期在服务端存在，本地尚未拉取</div>
    <div class="btn pri" style="width:100%">同步这一天</div>
    <div class="btn" style="width:100%">写一句话总结</div>
  </div>''', nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["空状态标题「这天还没有同步」",
     "说明行「该日期在服务端存在，本地尚未拉取」",
     "「同步这一天」按钮（仅拉取该日期文件）",
     "「写一句话总结」按钮"],
    ["点击「同步这一天」", "点击「写一句话总结」", "返回月视图"],
    [f"同步后有消息 {to('D1 对话流')}",
     f"同步后文件为空 {to('D7a 当日无消息')}",
     f"同步失败 → 停留本屏并提示失败原因",
     f"写总结 {to('C6')}"],
    ["提供单日重试同步入口，与 A10 的单日重试使用同一服务能力。"])))

# D8 当天进行中
w(screen("D8", "日详情 · 当天进行中（状态提示）", "按后端时区计算的当天",
  phone("11月17日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      ⏱ 今天还在进行中
      <div style="font-size:8.5px;color:#555;margin-top:2px">评估在次日生成，今天先看聊天与统计</div></div>
    <div class="box" style="font-size:9px;padding:3px">
      天气 待评估 · 情绪 待评估 · 总分 -- · 亲密度 -- · 沟通比 81</div>
    <div class="box d" style="font-size:8.6px;padding:3px">
      互动统计 42 条 · 1860 字 · 按当前已同步消息实时计算 <span class="ic">展开 ›</span></div>
    <div class="hr"></div>
    <div class="bub">午饭吃什么</div>
    <div class="bub me">楼下那家吧</div>
    <div class="row" style="margin-top:4px">
      <div class="btn">写一句话总结</div><div class="btn">添加备注</div></div>''',
    nav="时间墙", ics='<span class="ic">←</span>'),
  meta(
    ["进行中状态条「今天还在进行中」与说明行",
     "评估结果区：天气与情绪显示待评估，AI 分数显示「--」",
     "沟通比随互动统计按当前已同步消息实时计算并展示",
     "互动统计按当前已同步消息实时计算",
     "对话流正常展示",
     "「写一句话总结」与「添加备注」入口"],
    ["浏览对话流", "展开互动统计", "编辑总结", "添加备注", "切换收藏"],
    [f"写总结 {to('C6 编辑一句话总结')}",
     f"添加备注 {to('C7 添加 / 编辑备注')}",
     f"跨入次日后入队评估 {to('D3 评估中')}",
     f"返回 {to('B3 月视图')}"],
    ["日期归属以后端切分日文件的时区为权威，设备时区变化不改变日期归属与统计结果。",
     "进行中日期不进入评估队列，评估状态保持 PENDING，日天气按优先级 1 显示为待评估，封面照常展示服务端分配的图且不叠加情绪色蒙层。",
     "沟通比由本地互动统计算出，与 AI 评估相互独立，进行中日期随新消息到达实时刷新。",
     "进行中日期不计入年/月均分、周期天气与趋势曲线。",
     "跨入次日后进入评估队列，评估完成时封面、天气、情绪、总结一次性落定，达标则生成高光。"])))

# D9 聊天记录不可见
w(screen("D9", "日详情 · 聊天记录不可见", "H9 将聊天记录设为不可见后",
  phone("11月11日", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      🌈 彩虹 · 😊 开心 82 · 总分 88 · 亲密度 85 · 沟通比 85</div>
    <div class="box d" style="font-size:9px;display:flex;justify-content:space-between">
      <span>▸ 互动统计</span><span>展开</span></div>
    <div class="box" style="font-size:8.6px;color:#666;padding:6px;text-align:center;line-height:1.8">
      🔒 聊天记录当前设为不可见<br>可在设置中更改</div>''',
    nav="时间墙", ics='<span class="ic">←</span><span class="ic">⋯</span>'),
  meta(
    ["顶部评估条照常展示：天气、情绪、总分、亲密度、沟通比",
     "「互动统计」折叠区照常可展开",
     "说明行「聊天记录当前设为不可见，可在设置中更改」",
     "不展示文本气泡、类型卡片与居中系统行",
     "不展示亮点区与有趣内容区",
     "不展示一句话总结与备注正文",
     "右上角 ⋯ 菜单只含重新评估与收藏"],
    ["展开互动统计", "点击 ⋯ 打开操作菜单", "点击「重新评估」", "返回"],
    [f"展开统计 {to('D2 互动统计展开')}",
     f"重新评估 {to('D3 评估中')}",
     f"改为可见 {to('H8 内容密码校验')}",
     f"返回 {to('B3 月视图')}"],
    ["文本气泡、类型卡片、居中系统行、亮点、有趣内容、一句话总结与备注正文一并隐藏。",
     "日期、天气、情绪、三个分数与 12 项互动统计为数值，照常展示。",
     "编辑总结与添加备注入口隐藏，避免经编辑框读到原文。",
     "重新评估入口保留，评估结果写入后仍按隐藏规则呈现。",
     "该设置仅本机生效，改为可见需经内容密码校验。"])))

endgrp()
print("D 组完成：10 屏")

# ═══════════════════════════════════════════════ E 趋势
grp("ge", "E · 趋势与情绪日历（需求 9）",
    "曲线与情绪日历为同页两个 Tab。粒度为周/月/年三种，选择后默认显示当前周期。"
    "30 种情绪归入 6 个色系，色系表类型、明度表情绪分。缺评估日期曲线断开。")

# E1 曲线
w(screen("E1", "趋势 · 曲线 Tab（正常）", "底部导航「趋势」默认落地",
  phone("趋势", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">曲线</div>
      <div style="flex:1;text-align:center;padding:3px">情绪日历</div></div>
    <div><span class="chip on">总分</span><span class="chip">亲密度</span>
      <span class="chip">情绪分</span><span class="chip">沟通比</span></div>
    <div><span class="chip">周</span><span class="chip on">月</span><span class="chip">年</span></div>
    <div class="box" style="font-size:9px;padding:2px;display:flex;justify-content:space-between;align-items:center">
      <span class="ic">◀</span><span>2026年11月 · ⛅ 多云</span><span class="ic">▶</span></div>
    <div class="box" style="height:96px;position:relative;padding:4px">
      <div class="box d" style="font-size:8px;padding:3px 5px;margin:0 0 3px">11月11日 · 总分 88 · 亲密度 85 · 情绪分 82</div>
      <svg viewBox="0 0 200 66" style="width:100%;height:66px" aria-label="折线绘图区">
        <polyline points="8,44 32,30 56,36 80,18" fill="none" stroke="#111" stroke-width="2"/>
        <polyline points="128,24 152,12 176,20" fill="none" stroke="#111" stroke-width="2"/>
        <circle cx="80" cy="18" r="3.4" fill="#111"/>
        <text x="86" y="14" font-size="7" fill="#111">★高光</text>
        <line x1="80" y1="18" x2="128" y2="24" stroke="#bbb" stroke-width="1" stroke-dasharray="2,2"/>
        <text x="92" y="38" font-size="6.5" fill="#888">缺评估·断开</text>
        <circle cx="8" cy="44" r="2.4" fill="#111"/><circle cx="32" cy="30" r="2.4" fill="#111"/>
        <circle cx="56" cy="36" r="2.4" fill="#111"/>
        <circle cx="128" cy="24" r="2.4" fill="#111"/><circle cx="152" cy="12" r="2.4" fill="#111"/>
        <circle cx="176" cy="20" r="2.4" fill="#111"/>
      </svg>
    </div>''', nav="趋势"),
  meta(
    ["顶部 Tab：曲线 / 情绪日历",
     "指标切换：总分 / 亲密度 / 情绪分 / 沟通比，支持单选或叠加",
     "粒度切换：周 / 月 / 年（无日粒度）",
     "周期切换器 ◀ 当前周期 ▶，并显示该周期关系天气",
     "点选后在图框内独立读数区显示日期和可见指标；读数区位于绘图区上方，不遮挡数据点",
     "曲线含高光日标记 ★",
     "缺评估日期处曲线断开，不连线不补零"],
    ["切换指标", "切换粒度", "左右切换周期", "点击曲线数据点", "切到情绪日历 Tab"],
    [f"周粒度点击点（对应单日）{to('D1 日详情')}",
     f"月粒度点击点（对应单周）{to('该周日卡片列表')}",
     f"年粒度点击点（对应单月）{to('B3 该月月视图')}",
     f"切 Tab {to('E2 情绪日历')}"],
    ["粒度只有周/月/年，选择后默认显示当周/当月/当年，可左右切换其他周期。",
     "点击数据点跳转到该点对应的周期对象，不固定跳到天。",
     "缺评估日期曲线断开处理。",
     "沟通比缺失的日期在沟通比曲线上断开，与缺评估断开为两个独立判定。",
     "曲线与热力图为 Tab 切换，非跳转页面。",
     "从周粒度数据点进入日详情后，返回曲线及原先的粒度和指标选择。"])))

# E2 情绪日历
calendar_colors = ["#ffd34d", "#ffe9a3", "#ff9fc4", "#b8e6c4", "#a8d8ff", "#ffb380", "#c9c0b5"]
calendar_weather = ["☀", "⛅", "🌈", "☁", "🌧", "☀", "🌫"]
calendar_cells = '<div style="height:21px"></div>' * 6 + ''.join(
    f'<div style="height:21px;background:{calendar_colors[(day - 1) % 7]};border:1px solid #aaa;'
    f'font-size:7px;text-align:center">{day}<br>{calendar_weather[(day - 1) % 7]}</div>'
    for day in range(1, 31)
) + '<div style="height:21px"></div>' * 6
w(screen("E2", "趋势 · 情绪日历 Tab（正常）", "E1 切换 Tab 后",
  phone("趋势", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px">曲线</div>
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">情绪日历</div></div>
    <div class="box" style="font-size:9px;padding:2px;display:flex;justify-content:space-between">
      <span class="ic">◀</span><span>2026年11月</span><span class="ic">▶</span></div>
    <div class="g7" style="gap:2px;font-size:7px;text-align:center;color:#666">
      <span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span><span>日</span></div>
    <div class="g7" style="gap:2px">CALENDAR_CELLS</div>
    <div class="lbl">色系图例</div>
    <div style="font-size:7.5px;line-height:1.9">
      <span style="display:inline-block;width:9px;height:9px;background:#ffd34d;border:1px solid #999"></span> 暖黄·愉悦
      <span style="display:inline-block;width:9px;height:9px;background:#ff9fc4;border:1px solid #999;margin-left:4px"></span> 粉红·亲密
      <span style="display:inline-block;width:9px;height:9px;background:#b8e6c4;border:1px solid #999;margin-left:4px"></span> 浅绿·平和<br>
      <span style="display:inline-block;width:9px;height:9px;background:#a8d8ff;border:1px solid #999"></span> 浅蓝·低落
      <span style="display:inline-block;width:9px;height:9px;background:#ffb380;border:1px solid #999;margin-left:4px"></span> 橙红·激动
      <span style="display:inline-block;width:9px;height:9px;background:#c9c0b5;border:1px solid #999;margin-left:4px"></span> 灰褐·疲惫<br>
      <span style="display:inline-block;width:9px;height:9px;background:#eaeaea;border:1px dashed #999"></span> 中性灰·待评估
    </div>'''.replace("CALENDAR_CELLS", calendar_cells), nav="趋势"),
  meta(
    ["月历网格 7 列，含星期表头",
     "当前月完整展示，月初月末保留空格位；前后按钮每次切换一个月",
     "有记录的日期格同时显示关系天气图标",
     "格子色系由情绪类型决定，明度与饱和度由情绪分决定",
     "情绪分越高越鲜艳明亮，越低越灰暗",
     "待评估日期中性灰填充（虚线边框）",
     "底部 6 色系图例 + 待评估图例", "月份切换器"],
    ["切换月份", "点击日期格", "切到曲线 Tab", "查看图例"],
    [f"点击日期 {to('D1 日详情')}", f"切 Tab {to('E1 曲线')}"],
    ["30 种情绪归入 6 个色系：暖黄（愉悦）、粉红（亲密）、浅绿（平和）、浅蓝（低落）、橙红（激动）、灰褐（疲惫）。",
     "色相表情绪类型，明度与饱和度表情绪分，同类型情绪同色系。",
     "明度档：76-100 最鲜艳、51-75 中高、26-50 中低、0-25 最灰暗。",
     "从日期格进入日详情后，返回原月份的情绪日历。"])))

# E3 色系映射速查
w(screen("E3", "情绪色系映射速查（规则屏）", "E2 图例展开 / H5 规则说明页同表",
  phone("情绪色系", '''<div style="font-size:7.8px;line-height:1.75">
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:2px">
        <span style="width:11px;height:11px;background:#ffd34d;border:1px solid #999;flex:0 0 11px"></span>
        <b>暖黄系</b> 开心·兴奋·调皮·骄傲·期待</div>
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:2px">
        <span style="width:11px;height:11px;background:#ff9fc4;border:1px solid #999;flex:0 0 11px"></span>
        <b>粉红系</b> 亲昵·宠溺·感动·感激·吃醋</div>
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:2px">
        <span style="width:11px;height:11px;background:#b8e6c4;border:1px solid #999;flex:0 0 11px"></span>
        <b>浅绿系</b> 平静·治愈·释然·中性</div>
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:2px">
        <span style="width:11px;height:11px;background:#a8d8ff;border:1px solid #999;flex:0 0 11px"></span>
        <b>浅蓝系</b> 低落·难过·委屈·失望·怀念</div>
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:2px">
        <span style="width:11px;height:11px;background:#ffb380;border:1px solid #999;flex:0 0 11px"></span>
        <b>橙红系</b> 生气·烦躁·焦虑·纠结</div>
      <div style="display:flex;gap:3px;align-items:center;margin-bottom:3px">
        <span style="width:11px;height:11px;background:#c9c0b5;border:1px solid #999;flex:0 0 11px"></span>
        <b>灰褐系</b> 无聊·疲惫·冷淡·尴尬·无奈·愧疚·惊讶</div>
    </div>
    <div class="hr"></div>
    <div class="lbl">明度随情绪分变化（以暖黄系为例）</div>
    <div style="display:flex;gap:2px">
      <div style="flex:1;height:17px;background:#ffd34d;border:1px solid #999;font-size:6.5px;text-align:center;line-height:17px">76-100</div>
      <div style="flex:1;height:17px;background:#ffe9a3;border:1px solid #999;font-size:6.5px;text-align:center;line-height:17px">51-75</div>
      <div style="flex:1;height:17px;background:#f2e6c4;border:1px solid #999;font-size:6.5px;text-align:center;line-height:17px">26-50</div>
      <div style="flex:1;height:17px;background:#dcd8cd;border:1px solid #999;font-size:6.5px;text-align:center;line-height:17px">0-25</div>
    </div>''', ics='<span class="ic">←</span>'),
  meta(
    ["6 个色系与 30 种情绪的完整映射表",
     "每色系的色块示例与所含情绪类型",
     "明度随情绪分变化的 4 档示例"],
    ["查阅映射关系", "返回"],
    [f"返回 {to('E2 情绪日历 / H5 规则说明')}"],
    ["颜色越鲜艳明亮代表情绪越好，越灰暗代表越差，与用户直觉对应。",
     "映射关系通过配置文件可调整。"])))

# E4 趋势空状态
w(screen("E4", "趋势 · 无数据（空状态）", "尚无任何评估结果时",
  phone("趋势", '''<div class="ctr">
    <div class="img" style="width:54px;height:54px">空</div>
    <div style="font-size:10.5px;font-weight:700">还没有可用的趋势数据</div>
    <div class="box" style="width:100%;font-size:9px;color:#555">
      完成聊天记录同步并生成每日评估后，这里会显示分数曲线与情绪日历</div>
    <div class="btn" style="width:100%">去时间墙看看</div>
  </div>''', nav="趋势"),
  meta(
    ["空状态标题「还没有可用的趋势数据」",
     "说明行「完成聊天记录同步并生成每日评估后，这里会显示分数曲线与情绪日历」",
     "「去时间墙看看」引导按钮"],
    ["点击「去时间墙看看」"],
    [f"点击引导 {to('B1 年视图')}",
     f"产生评估后 {to('E1 曲线')}"],
    ["空状态文案与引导按钮为本版新定。"])))
endgrp()
print("E 组完成：4 屏")

# ═══════════════════════════════════════════════ F 喜好与礼物
grp("gf", "F · 喜好与礼物（需求 10-11）",
    "同页双 Tab。喜好默认按星级降序，礼物默认按计划日期升序。筛选统一为底部浮层，常用维度默认展开、其余收进「更多筛选」，"
    "支持多选且跨会话保留。删除统一为长按触发 + 二次确认。共同喜好为喜好条目上的标记字段，通过筛选查看。"
    "条目图片每条一张，选择后 1:1 裁剪、客户端压缩再上传，列表位展示后端生成的缩略图。")

# F1 喜好列表
w(screen("F1", "喜好 Tab · 列表（正常，核心屏）", "底部导航「喜好礼物」默认落地",
  phone("喜好与礼物", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">喜好</div>
      <div style="flex:1;text-align:center;padding:3px">礼物</div></div>
    <div style="display:flex;justify-content:space-between;align-items:center">
      <span class="lbl">按星级降序 · 24 条</span>
      <span class="btn" style="padding:1px 5px;font-size:9px">筛选</span></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>草莓蛋糕</b><span>★★★★★</span></div>
      <div style="font-size:8px;color:#666">喜欢 · 甜点 · 共同喜欢 · 已加礼物</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>香菜</b><span>★★★★★</span></div>
      <div style="font-size:8px;color:#666">不喜欢 · 饮食 · 雷区</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>宫崎骏电影</b><span>★★★★☆</span></div>
      <div style="font-size:8px;color:#666">喜欢 · 影视 · 共同喜欢</div></div>
    <div class="box d" style="font-size:9px;color:#aaa;padding:3px">更多…</div>
    <div style="margin-top:auto"></div>
    <div class="btn pri" style="width:100%">+ 添加喜好</div>''', nav="喜好礼物", ics='<span class="ic">🔍</span>'),
  meta(
    ["双 Tab：喜好 / 礼物",
     "排序说明「按星级降序」与总条数",
     "条目行：名称、星级、类型标识、分类、共同喜好标记、已加礼物标记",
     "喜欢与不喜欢统一列表，用类型标识区分",
     "搜索入口与筛选按钮", "底部「+ 添加喜好」"],
    ["点击条目查看/编辑", "长按条目打开操作面板", "点击「筛选」", "搜索", "点击「+ 添加喜好」"],
    [f"点击条目 {to('F2 编辑喜好')}",
     f"长按 {to('F4 操作面板（编辑 / 删除 / 加入礼物清单）')}",
     f"筛选 {to('F5 喜好筛选浮层')}",
     f"添加 {to('F2 新增喜好')}",
     f"切 Tab {to('F8 礼物清单')}"],
    ["默认排序：按星级降序，星级相同按更新时间降序。",
     "删除操作由长按触发。"])))

# F2 喜好编辑
w(screen("F2", "新增 / 编辑喜好条目", "F1 点击条目或「+ 添加喜好」",
  phone("添加喜好", '''<div class="lbl">名称（必填）</div>
    <div class="inp" style="border-color:#c00;color:#111">　</div>
    <div style="font-size:8.5px;color:#c00">请填写喜好名称</div>
    <div class="lbl">类型</div>
    <div><span class="chip on">喜欢</span><span class="chip">不喜欢</span></div>
    <div class="lbl">分类</div>
    <div class="inp" style="display:flex;justify-content:space-between"><span>其他</span><span>▾</span></div>
    <div class="lbl">星级</div>
    <div style="font-size:12px">★★★☆☆ <span style="font-size:8.5px;color:#666">默认 3</span></div>
    <div class="lbl">共同喜好标记</div>
    <div class="inp" style="display:flex;justify-content:space-between"><span>未设置</span><span>▾</span></div>
    <div class="lbl">备注（≤200）· 图片</div>
    <div class="row"><div class="inp">　</div><div class="img" style="height:22px">+图</div></div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">取消</div><div class="btn dis">保存</div></div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["名称输入框（必填，校验失败时边框变红）",
     "字段级红色提示「请填写喜好名称」",
     "类型选择：喜欢 / 不喜欢，默认「喜欢」",
     "分类下拉（默认「其他」）",
     "星级 1-5 星，默认 3",
     "共同喜好标记下拉：共同喜欢 / 共同不喜欢 / TA 喜欢我不喜欢 / 待确认 / 独立喜好",
     "备注（≤200 字）、图片（1:1 裁剪后压缩上传，上传中显示占位与重试入口）",
     "名称为空时保存按钮为禁用态"],
    ["填写名称", "选择类型 / 分类 / 星级 / 共同喜好标记",
     "点击分类下拉进入分类管理", "点击保存", "点击取消"],
    [f"保存成功 {to('F1 喜好列表')}",
     f"名称为空点保存 → 显示红色提示，停留本屏",
     f"分类下拉 {to('F3 分类管理')}", f"取消 {to('F1')}"],
    ["必填校验：名称为空时保存按钮为禁用态；点击后字段下方显示红色提示并将输入框边框变红，用户开始输入后提示消失。",
     "类型、分类均有默认值，表单打开即为已选中状态。",
     "「类型」代表 TA 的态度，共同喜好标记代表双方态度的组合关系；类型为喜欢且标记为「TA 喜欢我不喜欢」即 CONFLICT。"])))

# F3 分类管理
w(screen("F3", "分类管理", "F2 分类下拉中进入",
  phone("选择分类", '''<div class="lbl">内置分类（不可编辑删除）</div>
    <div style="font-size:8.5px;line-height:1.9">
      <span class="chip">饮食</span><span class="chip">饮品</span><span class="chip on">甜点</span>
      <span class="chip">音乐</span><span class="chip">影视</span><span class="chip">动漫</span>
      <span class="chip">游戏</span><span class="chip">书籍</span><span class="chip">运动</span>
      <span class="chip">旅行</span><span class="chip">其他</span>
      <span class="chip" style="color:#999">…共 26 项</span></div>
    <div class="hr"></div>
    <div class="lbl">我的分类（可编辑删除）</div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>手冲咖啡</span><span style="font-size:8px">改 · 删</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>露营装备</span><span style="font-size:8px">改 · 删</span></div>
    <div class="btn" style="width:100%">+ 新增分类</div>
    <div class="box d" style="font-size:8px;color:#777">
      删除自定义分类后，使用该分类的喜好重置为「其他」</div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["内置分类区（26 项，chip 展示，不可编辑删除）",
     "我的分类区（用户自定义，每项带「改」「删」）",
     "「+ 新增分类」入口",
     "删除影响说明"],
    ["点击分类选中并返回", "点击「+ 新增分类」输入名称",
     "点击自定义分类的「改」重命名", "点击「删」删除自定义分类"],
    [f"选中分类 {to('F2 编辑喜好（分类已填）')}",
     f"新增分类 → 写入 PreferenceCategoryCustom，立即可选",
     f"删除自定义分类 → 相关喜好分类重置为「其他」"],
    ["分类支持自定义新增：内置分类不可编辑删除，用户新增的可编辑可删除。",
     "删除自定义分类时，使用该分类的喜好条目分类重置为「其他」。"])))

# F4 喜好长按面板 + 删除确认
w(screen("F4", "喜好长按面板 + 删除确认", "F1 长按条目后",
  phone("", '''<div class="box" style="font-size:9px;padding:3px;opacity:.45">草莓蛋糕 ★★★★★</div>
    <div class="box" style="font-size:9px;padding:3px;opacity:.45">香菜 ★★★★★</div>
    <div class="ovl mid"><div class="sheet" style="width:94%">
      <div style="font-weight:700;font-size:10px;text-align:center">删除确认</div>
      <div style="font-size:9px;text-align:center;line-height:1.6">
        删除后不可恢复，<br>确认删除「草莓蛋糕」？</div>
      <div class="box d" style="font-size:8px;color:#666">
        由它生成的礼物条目将保留，<br>并显示「来源喜好已删除」</div>
      <div class="row"><div class="btn">取消</div><div class="btn pri">删除</div></div>
    </div></div>''', nav="喜好礼物"),
  meta(
    ["长按先弹出操作面板：编辑、删除、加入礼物清单、取消",
     "选择删除后弹出二次确认弹窗",
     "确认文案「删除后不可恢复，确认删除「XXX」？」",
     "关联礼物处理说明"],
    ["点击「编辑」", "点击「删除」→ 二次确认", "点击「加入礼物清单」", "确认删除 / 取消"],
    [f"编辑 {to('F2 编辑喜好')}",
     f"加入礼物清单 {to('F6 加入礼物清单表单')}",
     f"确认删除 → 关联礼物保留、preferenceId 置空 {to('F1 列表（已移除该条）')}",
     f"取消 {to('F1 列表')}"],
    ["删除喜好需二次确认。",
     "删除后由它生成的礼物条目保留并断开关联，礼物详情显示「来源喜好已删除」。"])))

# F5 喜好筛选浮层
w(screen("F5", "喜好筛选（底部浮层）", "F1 点击「筛选」后",
  phone("", '''<div class="box" style="font-size:9px;padding:3px;opacity:.35">草莓蛋糕</div>
    <div class="ovl"><div class="sheet">
      <div style="display:flex;justify-content:space-between;font-size:10px;font-weight:700">
        <span>筛选</span><span style="font-size:8.5px;font-weight:400">重置筛选</span></div>
      <div class="hr"></div>
      <div class="lbl">类型（多选）</div>
      <div><span class="chip on">喜欢</span><span class="chip">不喜欢</span></div>
      <div class="lbl">分类（多选）</div>
      <div><span class="chip on">甜点</span><span class="chip on">影视</span>
        <span class="chip">饮食</span><span class="chip">音乐</span>
        <span class="chip" style="color:#999">展开全部</span></div>
      <div class="lbl">星级（多选）</div>
      <div><span class="chip">1</span><span class="chip">2</span><span class="chip">3</span>
        <span class="chip on">4</span><span class="chip on">5</span></div>
      <div class="hr"></div>
      <div class="box d" style="font-size:9px;text-align:center">▾ 更多筛选（3 项）</div>
      <div class="btn pri">查看 12 条结果</div>
    </div></div>''', nav="喜好礼物"),
  meta(
    ["底部浮层形态",
     "常用筛选默认展开：类型、分类、星级",
     "「更多筛选」折叠区：共同喜好状态（5 项）、是否已加入礼物清单、是否有图片",
     "所有维度支持多选（chip 多选态）",
     "「重置筛选」与结果数量按钮"],
    ["多选各维度条件", "展开「更多筛选」", "点击「重置筛选」", "点击「查看 N 条结果」"],
    [f"确认筛选 {to('F1 喜好列表（已过滤）')}",
     f"无匹配结果 {to('F7 无匹配结果态')}",
     f"重置 {to('F1 全量列表')}"],
    ["筛选维度多时，常用 3 个默认展开，其余收进「更多筛选」折叠区。",
     "各维度支持多选，筛选条件跨会话保留（写入 FilterState）。",
     "筛选呈现为底部浮层。"])))

# F6 加入礼物清单
w(screen("F6", "加入礼物清单（表单）", "F4 长按面板选择「加入礼物清单」",
  phone("加入礼物清单", '''<div class="lbl">礼物名称（带入喜好名称）</div>
    <div class="inp" style="color:#111">草莓蛋糕</div>
    <div class="lbl">礼物分类 · 礼物等级</div>
    <div class="row">
      <div class="inp" style="font-size:9px">日常小礼物 ▾</div>
      <div class="inp" style="font-size:9px">小 ▾</div></div>
    <div class="lbl">场合 · 预算档</div>
    <div class="row">
      <div class="inp" style="font-size:9px">生日 ▾</div>
      <div class="inp" style="font-size:9px">100-500 ▾</div></div>
    <div class="lbl">状态 · 优先级</div>
    <div class="row">
      <div class="inp" style="font-size:9px">想法 ▾</div>
      <div class="inp" style="font-size:9px">高 ▾</div></div>
    <div class="lbl">计划日期 · 备注</div>
    <div class="row">
      <div class="inp" style="font-size:9px">2026-12-20</div>
      <div class="inp" style="font-size:9px">　</div></div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">取消</div><div class="btn pri">保存</div></div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["礼物名称自动带入喜好名称",
     "礼物分类、礼物等级", "场合、预算档",
     "状态、优先级",
     "计划日期、备注",
     "preferenceId 关联说明"],
    ["修改带入的名称", "选择各维度", "点击保存", "点击取消"],
    [f"保存成功 → 跳转礼物 Tab 并定位新建条目 {to('F8 礼物清单')}",
     f"取消 {to('F1 喜好列表')}"],
    ["表单包含优先级字段。",
     "保存后跳转礼物清单并定位到新建条目。",
     "一个喜好可生成多个礼物条目。"])))

# F7 喜好空状态
w(screen("F7", "喜好列表 · 空状态 / 无匹配结果", "无数据或筛选后无结果",
  phone("", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">喜好</div>
      <div style="flex:1;text-align:center;padding:3px">礼物</div></div>
    <div class="ctr">
      <div class="img" style="width:48px;height:48px">空</div>
      <div style="font-size:10px;font-weight:700">还没有记录喜好</div>
      <div class="box" style="width:100%;font-size:8.5px;color:#555">
        记下 TA 喜欢和不喜欢的东西，挑礼物的时候就有参考了</div>
      <div class="btn pri" style="width:100%">添加第一条喜好</div>
    </div>
    <div class="hr"></div>
    <div class="lbl">筛选后无结果时</div>
    <div class="box d" style="font-size:8.5px;text-align:center;line-height:1.6">
      没有符合条件的喜好<br>
      <span style="color:#666">试着减少筛选条件</span><br>
      <span class="btn" style="display:inline-block;padding:1px 6px;margin-top:2px">重置筛选</span></div>''',
    nav="喜好礼物"),
  meta(
    ["空状态：标题「还没有记录喜好」+ 说明行 + 「添加第一条喜好」",
     "无匹配结果：标题「没有符合条件的喜好」+ 说明行「试着减少筛选条件」+ 「重置筛选」",
     "两种空态文案与按钮不同"],
    ["点击「添加第一条喜好」", "点击「重置筛选」"],
    [f"添加 {to('F2 新增喜好')}", f"重置筛选 {to('F1 全量列表')}"],
    ["空状态与无匹配结果文案均为本版新定，两者区分呈现。"])))

# F8 礼物清单
w(screen("F8", "礼物 Tab · 清单（正常，核心屏）", "F1 切换 Tab 或 F6 保存后跳入",
  phone("喜好与礼物", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px">喜好</div>
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">礼物</div></div>
    <div style="display:flex;justify-content:space-between;align-items:center">
      <span class="lbl">按计划日期升序 · 9 条</span>
      <span class="btn" style="padding:1px 5px;font-size:9px">筛选</span></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>草莓蛋糕</b><span class="tag k">想法</span></div>
      <div style="font-size:8px;color:#666">日常小礼物 · 小 · 生日 · 高 · 计划 12-20</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>蓝牙耳机</b><span class="tag">已购买</span></div>
      <div style="font-size:8px;color:#666">实用礼物 · 中 · 纪念日 · 中 · 计划 12-25</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>手冲壶</b><span class="tag">已送出</span></div>
      <div style="font-size:8px;color:#666">定制礼物 · 中 · 日常 · 低 · 送出 11-08</div></div>
    <div class="box d" style="font-size:8px;color:#777">已取消 / 已归档条目不在此列表</div>
    <div style="margin-top:auto"></div>
    <div class="row">
      <div class="btn">归档视图</div><div class="btn pri">+ 添加礼物</div></div>''',
    nav="喜好礼物", ics='<span class="ic">🔍</span>'),
  meta(
    ["排序说明「按计划日期升序」与总条数",
     "条目行：名称、状态标签、分类、等级、场合、优先级、计划/送出日期",
     "主列表隐藏「已取消」与「已归档」",
     "「归档视图」入口与「+ 添加礼物」"],
    ["点击条目编辑", "长按条目删除", "点击状态标签流转状态",
     "点击「筛选」", "点击「归档视图」", "点击「+ 添加礼物」"],
    [f"点击条目 {to('F9 编辑礼物')}",
     f"点击状态标签 {to('F10 状态流转浮层')}",
     f"筛选 {to('F11 礼物筛选浮层')}",
     f"归档视图 {to('F13 归档视图')}",
     f"长按 → 删除二次确认 {to('F8 列表')}"],
    ["默认排序：按计划日期升序，无计划日期排在最后并按更新时间降序。",
     "主列表隐藏已取消与已归档，另设独立归档视图。"])))

# F9 礼物编辑
w(screen("F9", "新增 / 编辑礼物条目", "F8 点击条目或「+ 添加礼物」",
  phone("编辑礼物", '''<div class="lbl">礼物名称（必填）</div>
    <div class="inp" style="color:#111">蓝牙耳机</div>
    <div class="lbl">关联喜好（下拉选择，可解除）</div>
    <div class="inp" style="display:flex;justify-content:space-between;font-size:9px">
      <span>无线耳机</span><span>▾</span></div>
    <div class="lbl">分类 · 等级 · 场合</div>
    <div class="g3" style="gap:3px">
      <div class="inp" style="font-size:8px">实用 ▾</div>
      <div class="inp" style="font-size:8px">中 ▾</div>
      <div class="inp" style="font-size:8px">纪念日 ▾</div></div>
    <div class="lbl">状态 · 优先级 · 预算档</div>
    <div class="g3" style="gap:3px">
      <div class="inp" style="font-size:8px">已购买 ▾</div>
      <div class="inp" style="font-size:8px">中 ▾</div>
      <div class="inp" style="font-size:8px">500-1000 ▾</div></div>
    <div class="lbl">计划日期 · 送出日期</div>
    <div class="row">
      <div class="inp" style="font-size:9px">2026-12-25</div>
      <div class="inp" style="font-size:9px;color:#aaa">未送出</div></div>
    <div class="lbl">备注（≤200）· 图片</div>
    <div class="row"><div class="inp">　</div><div class="img" style="height:22px">+图</div></div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">取消</div><div class="btn pri">保存</div></div>''',
    ics='<span class="ic">←</span>'),
  meta(
    ["礼物名称（必填）",
     "关联喜好通过下拉选择变更或解除关联",
     "分类、等级、场合（均必填且有默认值）",
     "状态、优先级、预算档",
     "计划日期、送出日期（状态流转自动写入，可手动改）",
     "备注（≤200 字）、图片（1:1 裁剪后压缩上传，上传中显示占位与重试入口）"],
    ["填写名称", "下拉变更或解除关联喜好", "选择各维度", "修改送出日期", "保存 / 取消"],
    [f"保存成功 {to('F8 礼物清单')}",
     f"名称为空点保存 → 红色提示「请填写礼物名称」",
     f"取消 {to('F8')}"],
    ["必填字段：礼物名称；分类、等级、场合、状态、优先级均有默认值。",
     "关联喜好通过下拉选择变更或解除，不手动编辑内容。",
     "送出日期在条目详情与列表项上展示。"])))

# F10 状态流转
w(screen("F10", "礼物状态流转（浮层）", "F8 点击状态标签后",
  phone("", '''<div class="box" style="font-size:9px;padding:3px;opacity:.35">蓝牙耳机 已购买</div>
    <div class="ovl"><div class="sheet">
      <div style="font-size:10px;font-weight:700;text-align:center">蓝牙耳机 · 状态</div>
      <div class="hr"></div>
      <div class="btn">想法</div>
      <div class="btn">待购买</div>
      <div class="btn pri">已购买（当前）</div>
      <div class="btn">已送出</div>
      <div class="btn">已收到</div>
      <div class="hr"></div>
      <div class="btn">已取消</div>
      <div class="btn">已归档</div>
      <div class="box d" style="font-size:7.8px;color:#666;line-height:1.5">
        已送出＝已寄出或交付，尚未确认收到<br>
        已收到＝已确认对方收到<br>
        改为已送出或已收到时，自动记下当天为送出日期</div>
    </div></div>''', nav="喜好礼物"),
  meta(
    ["全部 7 个状态直接列出，可任意跳转与回退",
     "当前状态高亮标注",
     "已送出 / 已收到语义说明",
     "送出日期自动写入说明"],
    ["点击任意状态直接切换"],
    [f"切到已送出 → 自动写入当天为送出日期 {to('F8 列表（状态与日期刷新）')}",
     f"切到已收到 → 送出日期为空时自动写入当天 {to('F8 列表')}",
     f"切到已取消 / 已归档 → 从主列表移除 {to('F13 归档视图可见')}"],
    ["状态支持任意跳转与回退，不限制只能正向流转。",
     "已送出表示快递已寄出或已交付但尚未确认收到；已收到表示已确认对方收到。",
     "状态变更为已送出或已收到时自动写入送出日期。"])))

# F11 礼物筛选
w(screen("F11", "礼物筛选（底部浮层）", "F8 点击「筛选」后",
  phone("", '''<div class="box" style="font-size:9px;padding:3px;opacity:.35">草莓蛋糕</div>
    <div class="ovl"><div class="sheet">
      <div style="display:flex;justify-content:space-between;font-size:10px;font-weight:700">
        <span>筛选</span><span style="font-size:8.5px;font-weight:400">重置筛选</span></div>
      <div class="hr"></div>
      <div class="lbl">状态（多选）</div>
      <div><span class="chip on">想法</span><span class="chip on">待购买</span>
        <span class="chip">已购买</span><span class="chip">已送出</span><span class="chip">已收到</span></div>
      <div class="lbl">分类（多选）</div>
      <div><span class="chip on">日常小礼物</span><span class="chip">生日礼物</span>
        <span class="chip" style="color:#999">展开全部</span></div>
      <div class="lbl">优先级（多选）</div>
      <div><span class="chip">低</span><span class="chip on">中</span><span class="chip on">高</span></div>
      <div class="hr"></div>
      <div class="box d" style="font-size:9px;text-align:center">▾ 更多筛选（4 项）</div>
      <div class="btn pri">查看 5 条结果</div>
    </div></div>''', nav="喜好礼物"),
  meta(
    ["底部浮层形态",
     "常用筛选默认展开：状态、分类、优先级",
     "「更多筛选」折叠区：等级、场合、<b>预算档</b>、是否有关联喜好",
     "所有维度支持多选", "「重置筛选」与结果数量按钮"],
    ["多选各维度", "展开「更多筛选」", "重置筛选", "查看结果"],
    [f"确认筛选 {to('F8 礼物清单（已过滤）')}",
     f"无匹配 {to('F14 无匹配结果态')}", f"重置 {to('F8 全量列表')}"],
    ["礼物筛选维度补充预算档。",
     "支持多选且条件跨会话持久化。",
     "常用 3 项默认展开，其余 4 项收进「更多筛选」。"])))

# F12 来源追溯
w(screen("F12", "礼物详情 · 来源追溯", "F8 点击条目进入详情区",
  phone("蓝牙耳机", '''<div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>蓝牙耳机</b><span class="tag">已购买</span></div>
      <div style="font-size:8px;color:#666;margin-top:2px">
        实用礼物 · 中 · 纪念日 · 优先级 中<br>预算 500-1000 · 计划 12-25</div></div>
    <div class="lbl">来源喜好</div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>无线耳机</span><span class="ic">查看 ›</span></div>
    <div class="hr"></div>
    <div class="lbl">其他两种来源状态</div>
    <div class="box d" style="font-size:8.5px;padding:3px">无关联喜好</div>
    <div class="box d" style="font-size:8.5px;padding:3px;color:#999">
      来源喜好已删除<span style="font-size:7.5px">（纯文本）</span></div>
    <div style="margin-top:auto"></div>
    <div class="row"><div class="btn">编辑</div><div class="btn">状态</div></div>''',
    nav="喜好礼物", ics='<span class="ic">←</span>'),
  meta(
    ["礼物信息摘要区",
     "来源喜好行，可点击跳转",
     "三种来源状态：可跳转 / 无关联喜好 / 来源喜好已删除（显示为纯文本）",
     "编辑与状态入口"],
    ["点击来源喜好「查看」", "点击「编辑」", "点击「状态」"],
    [f"点击来源喜好 {to('F1 喜好 Tab 并定位该条目')}",
     f"编辑 {to('F9 编辑礼物')}", f"状态 {to('F10 状态流转')}"],
    ["礼物条目可反向跳转到来源喜好并定位。",
     "preferenceId 为空显示「无关联喜好」；来源喜好已删除时该行显示为纯文本「来源喜好已删除」。"])))

# F13 归档视图
w(screen("F13", "礼物归档视图", "F8 点击「归档视图」",
  phone("归档", '''<div class="lbl">已取消 / 已归档 · 4 条</div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>限量手办</b><span class="tag">已取消</span></div>
      <div style="font-size:8px;color:#666">收藏品 · 大 · 生日 · 已下架</div>
      <div class="btn" style="margin-top:3px;padding:1px">恢复为「想法」</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>去年的围巾</b><span class="tag">已归档</span></div>
      <div style="font-size:8px;color:#666">实用礼物 · 小 · 已送出 2025-12-24</div>
      <div class="btn" style="margin-top:3px;padding:1px">恢复为「已送出」</div></div>
    <div class="box d" style="font-size:8px;color:#aaa">更多…</div>
    <div class="hr"></div>
    <div class="box d" style="font-size:8.5px;text-align:center;color:#777">
      归档为空时：没有已归档的礼物</div>''',
    nav="喜好礼物", ics='<span class="ic">←</span>'),
  meta(
    ["归档列表，展示已取消与已归档条目",
     "每条带「恢复为 XXX」按钮",
     "空状态文案「没有已归档的礼物」"],
    ["点击条目查看详情", "点击「恢复为 XXX」", "长按删除", "返回主列表"],
    [f"恢复状态 {to('F8 主列表（重新可见）')}",
     f"点击条目 {to('F9 编辑礼物')}", f"返回 {to('F8 礼物清单')}"],
    ["已取消与已归档条目默认在主列表隐藏，另设独立归档视图，支持恢复为其他状态。"])))

# F14 礼物空状态
w(screen("F14", "礼物清单 · 空状态 / 无匹配结果", "无数据或筛选后无结果",
  phone("", '''<div style="display:flex;font-size:9px;border-bottom:1px solid #111">
      <div style="flex:1;text-align:center;padding:3px">喜好</div>
      <div style="flex:1;text-align:center;padding:3px;background:#111;color:#fff;font-weight:700">礼物</div></div>
    <div class="ctr">
      <div class="img" style="width:48px;height:48px">空</div>
      <div style="font-size:10px;font-weight:700">礼物清单还是空的</div>
      <div class="box" style="width:100%;font-size:8.5px;color:#555">
        把想送的东西记下来，到了日子就不会手忙脚乱</div>
      <div class="btn pri" style="width:100%">添加第一个礼物</div>
    </div>
    <div class="hr"></div>
    <div class="lbl">筛选后无结果时</div>
    <div class="box d" style="font-size:8.5px;text-align:center;line-height:1.6">
      没有符合条件的礼物<br>
      <span style="color:#666">试着减少筛选条件</span><br>
      <span class="btn" style="display:inline-block;padding:1px 6px;margin-top:2px">重置筛选</span></div>''',
    nav="喜好礼物"),
  meta(
    ["空状态：标题「礼物清单还是空的」+ 说明行 + 「添加第一个礼物」",
     "无匹配结果：标题「没有符合条件的礼物」+ 「重置筛选」",
     "归档视图空态另有文案「没有已归档的礼物」"],
    ["点击「添加第一个礼物」", "点击「重置筛选」"],
    [f"添加 {to('F9 新增礼物')}", f"重置筛选 {to('F8 全量列表')}"],
    ["空状态文案与引导按钮为本版新定，三种空态（无数据 / 无匹配 / 归档为空）文案各自区分。"])))
endgrp()
print("F 组完成：14 屏")

# ═══════════════════════════════════════════════ G 回忆
grp("gg", "G · 回忆（时间线与高光）（需求 8 / 12.4）",
    "顶部「时间线」「高光」两个 Tab，默认落「时间线」，时间线在前。"
    "时间线汇总备注与未来 90 天内的纪念日，按日期倒序并以竖线贯穿；纪念日可经「管理纪念日」页集中增删改查（G10），改动实时反映到时间线与时间墙标签。"
    "高光 Tab 自动触发：总分≥85 且情绪分≥70，或总分≥90。类型按综合高光 → 高亲密 → 高情绪 → 有趣对话 → 高总分的优先级判定。"
    "聊天记录设为不可见时，高光类型标签与总结隐藏，按 G5 呈现。")

# G1 高光列表
w(screen("G1", "回忆 · 高光列表（正常）", "底部导航「回忆」→ 高光 Tab（默认落在时间线，此为其后切换的高光 Tab）",
  phone("回忆", '''<div style="display:flex;gap:4px;font-size:9px;margin-bottom:3px">
      <span class="chip">时间线</span><span class="chip on">高光</span></div>
    <div style="font-size:8.5px">
      <span class="chip on">全部</span><span class="chip">综合</span><span class="chip">高亲密</span>
      <span class="chip">高情绪</span><span class="chip">有趣</span><span class="chip">高总分</span></div>
    <div class="lbl">按日期倒序 · 7 条</div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between">
          <b>11月11日</b><span class="tag k">综合高光</span></div>
        <div style="font-size:8px;color:#666">🌈 88 / 85 · 😊 开心</div>
        <div style="font-size:8px">今天聊了旅行计划…</div></div></div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between">
          <b>11月03日</b><span class="tag">高亲密</span></div>
        <div style="font-size:8px;color:#666">☀ 91 / 93 · 🥰 亲昵</div>
        <div style="font-size:8px">说了很多心里话…</div></div></div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between">
          <b>10月28日</b><span class="tag">有趣对话</span></div>
        <div style="font-size:8px;color:#666">☀ 87 / 80 · 😄 调皮</div>
        <div style="font-size:8px">互相讲冷笑话…</div></div></div>''', nav="回忆"),
  meta(
    ["顶部类型筛选条：全部 + 5 种高光类型",
     "列表按日期倒序",
     "每条：封面缩略图、日期、高光类型标签、天气、总分/亲密度、情绪、总结摘要"],
    ["点击类型筛选条过滤", "点击条目进入日详情", "长按条目删除"],
    [f"点击条目 {to('D1 日详情')}",
     f"点击类型筛选 {to('G3 类型筛选态')}",
     f"长按 {to('G2 删除确认')}"],
    ["高光列表支持按高光类型筛选。",
     "高光快照含：日期、总分、情绪类型、情绪分、亲密度、沟通比、总结、亮点、封面等级、天气、高光类型。",
     "从高光条目进入日详情后，返回原高光列表及其筛选状态。"])))

# G2 删除确认
w(screen("G2", "删除高光确认（弹窗）", "G1 长按条目后",
  phone("回忆", '''<div class="box" style="font-size:9px;padding:3px;opacity:.4">11月11日 综合高光</div>
    <div class="box" style="font-size:9px;padding:3px;opacity:.4">11月03日 高亲密</div>
    <div class="ovl mid"><div class="sheet" style="width:94%">
      <div style="font-weight:700;font-size:10px;text-align:center">删除高光回忆</div>
      <div style="font-size:9px;text-align:center;line-height:1.6">
        确认删除 11月11日 的高光回忆？</div>
      <div class="box d" style="font-size:8px;color:#666;line-height:1.5">
        该日聊天记录与评估数据保持完整<br>
        删除为终态<br>
        重新评估若仍达标会再次自动生成</div>
      <div class="row"><div class="btn">取消</div><div class="btn pri">删除</div></div>
    </div></div>''', nav="回忆"),
  meta(
    ["删除确认弹窗", "影响说明三条",
     "取消 / 删除按钮"],
    ["点击「删除」", "点击「取消」或遮罩"],
    [f"删除 → 标记 HighlightMemory.deleted {to('G1 列表（已移除）')}",
     f"取消 {to('G1 列表')}"],
    ["长按触发删除，删除后标记 deleted，原始日数据保持完整。",
     "删除后该日期重新评估并仍达标时重新生成高光记录。",
     "已删除高光的日期重新评估后若仍满足触发条件，重新自动生成。"])))

# G3 类型筛选态
w(screen("G3", "回忆 · 类型筛选态", "G1 点击类型筛选条后",
  phone("回忆", '''<div style="display:flex;gap:4px;font-size:9px;margin-bottom:3px">
      <span class="chip">时间线</span><span class="chip on">高光</span></div>
    <div style="font-size:8.5px">
      <span class="chip">全部</span><span class="chip">综合</span><span class="chip on">高亲密</span>
      <span class="chip">高情绪</span><span class="chip">有趣</span><span class="chip">高总分</span></div>
    <div class="lbl">高亲密 · 2 条</div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between">
          <b>11月03日</b><span class="tag">高亲密</span></div>
        <div style="font-size:8px;color:#666">☀ 91 / 93 · 🥰 亲昵</div></div></div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between">
          <b>09月14日</b><span class="tag">高亲密</span></div>
        <div style="font-size:8px;color:#666">🌈 89 / 92 · 🥰 亲昵</div></div></div>
    <div class="hr"></div>
    <div class="lbl">类型判定优先级</div>
    <div class="box" style="font-size:7.8px;line-height:1.6;padding:3px">
      1 综合高光 总分≥90 且情绪≥85 且亲密≥85<br>
      2 高亲密 亲密度≥90<br>
      3 高情绪 情绪分≥90<br>
      4 有趣对话 有趣内容≥2 条<br>
      5 高总分 其余达标情况</div>''', nav="回忆"),
  meta(
    ["选中的类型 chip 高亮",
     "结果数量提示",
     "过滤后的高光列表",
     "类型判定优先级速查"],
    ["切换类型筛选", "点击「全部」恢复", "点击条目进入日详情"],
    [f"点击条目 {to('D1 日详情')}", f"点击全部 {to('G1 完整列表')}"],
    ["高光类型按 5 级优先级判定，前一条命中即停止。",
     "手动标记的高光类型固定为综合高光。"])))

# G4 空状态
w(screen("G4", "回忆 · 无高光（空状态）", "尚无满足阈值的日期",
  phone("回忆", '''<div class="ctr">
    <div class="img" style="width:50px;height:50px">空</div>
    <div style="font-size:10.5px;font-weight:700">还没有高光回忆</div>
    <div class="box" style="width:100%;font-size:8.5px;color:#555;line-height:1.6">
      总分达到 85 且情绪分达到 70，<br>或总分达到 90 的日期<br>会自动成为高光回忆</div>
    <div class="btn pri" style="width:100%">去时间墙看看</div>
  </div>''', nav="回忆"),
  meta(
    ["空状态标题「还没有高光回忆」",
     "说明行展示当前阈值（85/70/90，从配置读取）",
     "「去时间墙看看」引导按钮"],
    ["点击「去时间墙看看」"],
    [f"点击引导 {to('B1 年视图')}",
     f"产生高光后 {to('G1 高光列表')}"],
    ["空状态向用户暴露具体阈值数字，数字从配置读取，不硬编码在文案中。"])))

# G5 聊天记录不可见
w(screen("G5", "回忆 · 聊天记录不可见", "设置中将聊天记录设为不可见后 · 高光列表隐藏类型与总结",
  phone("回忆", '''<div style="display:flex;gap:4px;font-size:9px;margin-bottom:3px">
      <span class="chip">时间线</span><span class="chip on">高光</span></div>
    <div style="font-size:8.5px">
      <span class="chip on">全部</span><span class="chip">综合</span><span class="chip">高亲密</span>
      <span class="chip">高情绪</span><span class="chip">有趣</span><span class="chip">高总分</span></div>
    <div class="box d" style="font-size:8.4px;padding:3px;line-height:1.5">
      <b>聊天记录当前设为不可见。</b>高光的类型标签与总结已隐藏，日期、分数、天气与情绪照常展示。</div>
    <div class="lbl">按日期倒序 · 7 条</div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between"><b>11月11日</b></div>
        <div style="font-size:8px;color:#666">🌈 88 / 85 · 😊 开心</div>
        <div style="font-size:8px;color:#999">内容已隐藏</div></div></div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between"><b>11月03日</b></div>
        <div style="font-size:8px;color:#666">☀ 91 / 93 · 🥰 亲昵</div>
        <div style="font-size:8px;color:#999">内容已隐藏</div></div></div>
    <div class="box" style="font-size:9px;padding:0;display:flex;gap:4px">
      <div class="img" style="width:46px;height:46px;border:0;font-size:7px">封面</div>
      <div style="padding:3px;flex:1">
        <div style="display:flex;justify-content:space-between"><b>10月28日</b></div>
        <div style="font-size:8px;color:#666">☀ 87 / 80 · 😄 调皮</div>
        <div style="font-size:8px;color:#999">内容已隐藏</div></div></div>''', nav="回忆"),
  meta(
    ["顶部提示行说明处于不可见状态及其影响范围",
     "筛选条保留：高光类型仍按已判定的类型筛选",
     "条目保留封面缩略图、日期、天气、总分/亲密度、情绪",
     "条目不展示高光类型标签与总结摘要"],
    ["点击条目 → 进入日详情的不可见呈现",
     "长按条目 → 删除高光确认（不涉及原文）",
     "在设置中改回可见 → 列表恢复类型与总结"],
    [f"点击条目 {to('D9 聊天记录不可见')}",
     f"长按 {to('G2 删除高光确认')}",
     f"改回可见 {to('H9 聊天记录可见性')}"],
    ["需求 12.4：高光类型由总结与亮点判定，二者都是原文概括，因此类型标签与总结一起隐藏。",
     "封面由情绪分生成，不含原文，保留展示。",
     "隐藏不影响高光记录本身，也不影响同步与评估。"])))

# G6 回忆 · 时间线 Tab
w(screen("G6", "回忆 · 时间线 Tab", "底部导航「回忆」（默认落在时间线 Tab）",
  phone("回忆", '''<div style="display:flex;gap:4px;font-size:9px;margin-bottom:3px">
      <span class="chip on">时间线</span><span class="chip">高光</span></div>
    <div style="display:flex;justify-content:flex-end;font-size:8px;color:#5a8fd6;margin-bottom:3px">管理纪念日 ›</div>
    <div style="border-left:2px solid #c9b8d6;margin-left:6px;padding-left:10px">
      <div style="margin-bottom:5px;display:flex;gap:4px;align-items:flex-start">
        <span style="width:7px;height:7px;border-radius:50%;background:#c0392b;margin-left:-14px;margin-top:6px;flex:none"></span>
        <div class="box" style="flex:1;font-size:9px;padding:4px;display:flex;gap:5px;align-items:center">
          <span style="background:#ffe1e1;color:#c0392b;border-radius:3px;padding:0 4px;font-size:7px">纪念日</span>
          <div style="flex:1"><b style="font-size:9px">恋爱三周年</b><br>
            <span style="font-size:8px;color:#666">距离还有 12 天 · 12月13日</span></div></div></div>
      <div style="margin-bottom:4px">
        <div style="display:flex;align-items:center;gap:3px;margin-bottom:2px">
          <span style="width:7px;height:7px;border-radius:50%;background:#5a8fd6;margin-left:-14px;flex:none"></span>
          <span style="font-size:8.5px;color:#555;font-weight:700">11月20日</span></div>
        <div class="box" style="font-size:8.6px;padding:3px;line-height:1.5">
          <span style="background:#eef;color:#444;border-radius:3px;padding:0 3px;font-size:7px">备注</span>
          今天一起去看了新开的书店，聊了很多。</div></div>
      <div style="margin-bottom:4px">
        <div style="display:flex;align-items:center;gap:3px;margin-bottom:2px">
          <span style="width:7px;height:7px;border-radius:50%;background:#5a8fd6;margin-left:-14px;flex:none"></span>
          <span style="font-size:8.5px;color:#555;font-weight:700">11月03日</span></div>
        <div class="box" style="font-size:8.6px;padding:3px;line-height:1.5">
          <span style="background:#eef;color:#444;border-radius:3px;padding:0 3px;font-size:7px">备注</span>
          说了很多心里话。</div>
        <div class="box" style="font-size:8.6px;padding:3px;line-height:1.5;margin-top:2px">
          <span style="background:#e6f7e6;color:#2e7d32;border-radius:3px;padding:0 3px;font-size:7px">纪念日</span>
          <b>结婚纪念日</b> · 已过 30 天</div></div>
    </div>
    <div class="box d" style="font-size:7.8px;color:#888;margin-top:3px">
      只展示有备注或纪念日的日期 · 纪念日收录未来 90 天</div>''', nav="回忆"),
  meta(
    ["顶部两个 Tab：时间线 / 高光，默认选中「时间线」",
     "右上角「管理纪念日」入口进入纪念日管理页",
     "竖线纵向贯穿各日期节点，节点圆点连接日期",
     "未来发生的纪念日在上并显示倒数",
     "按日期倒序的条目列表：备注条目显示备注正文摘要，纪念日条目显示名称与倒数或正数",
     "同一天同时有备注与纪念日时合并为一个日期分组",
     "只展示有备注或纪念日的日期"],
    ["切换时间线 / 高光 Tab", "点击备注条目进入日详情", "点击纪念日条目进入纪念日编辑", "点击「管理纪念日」进入管理页"],
    [f"切换 {to('G1 高光列表')}",
     f"点击备注条目 {to('D1 日详情')}",
     f"点击纪念日 {to('G8 新增 / 编辑纪念日')}",
     f"新增纪念日 {to('G8 新增 / 编辑纪念日')}",
     f"管理纪念日 {to('G10 纪念日管理')}"],
    ["时间线按日期倒序；未来发生的纪念日在上显示倒数，今天及过去的备注与已过纪念日在下。",
     "纪念日只纳入今天及未来 90 天内的发生日；备注展示全部已填写备注的日期。",
     "只渲染有备注或纪念日的日期，其他日期不出现。",
     "时间线以竖线纵向贯穿各日期节点，节点圆点与竖线相连。",
     "聊天记录设为不可见时，备注条目隐藏正文并显示「内容已隐藏」，纪念日条目照常展示。",
     "从备注条目进入日详情后，返回原时间线及其滚动位置。"])))

# G7 回忆 · 时间线空状态
w(screen("G7", "回忆 · 时间线空状态", "时间线无任何条目",
  phone("回忆", '''<div style="display:flex;gap:4px;font-size:9px;margin-bottom:3px">
      <span class="chip on">时间线</span><span class="chip">高光</span></div>
    <div style="display:flex;justify-content:flex-end;font-size:8px;color:#5a8fd6;margin-bottom:3px">管理纪念日 ›</div>
    <div class="ctr">
      <div class="img" style="width:48px;height:48px">空</div>
      <div style="font-size:10.5px;font-weight:700">这段时间没有即将到来的纪念日</div>
      <div class="box" style="width:100%;font-size:8.5px;color:#555;line-height:1.6">
        未来90天没有纪念日或还未添加备注。<br>添加纪念日后会出现在这里。</div>
      <div class="btn pri" style="width:100%">去添加纪念日</div>
    </div>''', nav="回忆"),
  meta(
    ["时间线 Tab 空状态标题「这段时间没有即将到来的纪念日」",
     "说明行说明未来 90 天无纪念日或尚未添加备注",
     "「去添加纪念日」按钮"],
    ["点击「去添加纪念日」", "切换回高光 Tab"],
    [f"添加纪念日 {to('G8 新增 / 编辑纪念日')}",
     f"切换 {to('G1 高光列表')}"],
    ["空状态判定为时间线没有任何条目：未来 90 天无纪念日且未添加任何备注。",
     "只要时间线存在任意一条备注或纪念日，即展示列表情形而非空状态。"])))

# G8 新增 / 编辑纪念日
w(screen("G8", "新增 / 编辑纪念日", "G6 时间线、G7 空状态或 G10 管理页进入 · 表单页",
  phone("新增纪念日", '''<div class="lbl">事件名称</div>
    <div class="inp" style="font-size:9.5px">恋爱纪念日</div>
    <div class="lbl">目标日</div>
    <div class="box" style="font-size:9px;display:flex;justify-content:space-between">
      <span>2026-12-13（公历）</span><span class="ic">选择日期</span></div>
    <div class="box d" style="font-size:7.8px;color:#888">点「选择日期」在弹窗内切换公历／农历</div>
    <div class="lbl">重复设置</div>
    <div class="box" style="font-size:8.6px;padding:4px;display:flex;gap:4px;align-items:center">
      <span class="chip">不重复</span><span class="chip">每周</span>
      <span class="chip">每月</span><span class="chip on">每年</span></div>
    <div class="box" style="font-size:8.6px;padding:4px;display:flex;gap:6px;align-items:center">
      每 <span style="border:1px solid #999;padding:0 6px">1</span> 年重复</div>
    <div class="box" style="font-size:8.6px;display:flex;justify-content:space-between">
      <span>固定天数纪念日（多选）</span><span>⌄</span></div>
    <div class="box" style="font-size:8.4px;padding:3px;line-height:1.6;color:#555">
      预览：目标日在未来显示「距离还有 12 天」；<br>
      目标日在过去显示「已过 N 天」。</div>
    <div class="btn pri" style="width:100%">保存</div>''', nav="回忆"),
  meta(
    ["事件名称输入框（必填，≤ 20 字）",
     "目标日日期选择（必填），点击后在 G9 弹窗内选择日期并切换公历／农历",
     "重复设置：不重复 / 每周 / 每月 / 每年，配合 x 设置「每 x 周/月/年」",
     "固定天数纪念日默认折叠，可多选 100／200／300／520／1000／1314 天",
     "实时预览：未来目标日倒数、过去目标日正数"],
    ["输入事件名称", "点击『选择日期』打开 G9 弹窗选择目标日与公历／农历", "选择重复设置与间隔 x", "展开固定天数并多选", "保存", "编辑态可删除纪念日"],
    [f"选择日期 {to('G9 选择日期 · 公历 / 农历')}",
     f"保存 {to('G6 时间线（新增条目）')}",
     f"返回 {to('G6 时间线')}",
     f"删除 {to('G6 时间线（已移除）')}"],
    ["事件名称必填、≤ 20 字；目标日必填；间隔 x 为正整数。",
     "在 G9 弹窗内切换农历时按农历录入并保留原值；发生日按当年公历日期参与倒数、重复与命中判定。",
     "重复设置为不重复时，不展示间隔 x，只在该目标日当天命中。",
     "固定天数从目标日经过相应自然日后一次性命中，和原重复规则独立生效。",
     "未来目标日显示倒数，过去目标日显示为正数；重复纪念日按最近一次发生日计算。",
     "删除纪念日只移除该纪念日，不影响备注与评估数据。"])))

# G9 选择日期 · 公历 / 农历
w(screen("G9", "选择日期 · 公历 / 农历", "G8 点击『选择日期』后弹出 · 选择目标日弹窗",
  phone("新增纪念日", '''<div style="opacity:.4">
      <div class="lbl">事件名称</div>
      <div class="inp" style="font-size:9.5px">恋爱纪念日</div>
      <div class="lbl">目标日</div>
      <div class="box" style="font-size:9px">2026-12-13（公历）</div>
    </div>
    <div class="ovl mid"><div class="sheet" style="width:92%">
      <div style="display:flex;justify-content:space-between;align-items:center;font-size:9px;font-weight:700">
        <span>选择目标日</span>
        <span style="display:flex;border:1px solid #999;border-radius:8px;overflow:hidden;font-size:7.5px;font-weight:400">
          <span style="padding:0 5px;background:#ffd84d;font-weight:700">公历</span>
          <span style="padding:0 5px">农历</span></span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between;align-items:center;font-size:8.5px;color:#333">
        <span>◀</span><b>2026 年</b><b>12 月</b><span>▶</span></div>
      <div class="box d" style="font-size:7.6px">点击年份／月份打开纵向滚轮，上下滑动快速选择</div>
      <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:2px;text-align:center;font-size:7px;color:#999">
        <span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span><span>日</span></div>
      <div style="display:grid;grid-template-columns:repeat(7,1fr);gap:2px;text-align:center;font-size:7.6px">
        <span style="color:#ccc">30</span><span>1</span><span>2</span><span>3</span><span>4</span><span>5</span><span>6</span>
        <span>7</span><span>8</span><span>9</span><span>10</span><span>11</span><span>12</span>
        <span style="background:#111;color:#fff;border-radius:50%">13</span><span>14</span><span>15</span><span>16</span><span>17</span><span>18</span><span>19</span>
        <span>20</span><span>21</span><span>22</span><span>23</span><span>24</span><span>25</span><span>26</span>
        <span>27</span><span>28</span><span>29</span><span>30</span><span>31</span>
        <span style="color:#ccc">1</span><span style="color:#ccc">2</span><span style="color:#ccc">3</span></div>
      <div class="box d" style="font-size:7.6px;color:#888">切到农历后按农历日期选择，确定后保留农历日期</div>
      <div class="row"><div class="btn">取消</div><div class="btn pri">确定</div></div>
    </div></div>''', nav="回忆"),
  meta(
    ["居中日期选择弹窗，底部遮罩覆盖表单",
     "弹窗顶部「公历／农历」分段切换，默认公历",
     "年／月快速选择：点击年份或月份打开纵向滚轮，上下滑动选择（农历月份含闰月）",
     "月份切换与星期表头，选中日高亮",
     "确定后把所选日期回填到目标日字段"],
    ["切换公历／农历", "点击年份／月份滚动快速选择", "切换月份", "点选日期", "确定回填", "取消关闭"],
    [f"确定 {to('G8 新增 / 编辑纪念日（目标日已回填）')}",
     f"取消 {to('G8 新增 / 编辑纪念日')}"],
    ["公历模式下按公历日期选择；农历模式下按农历日期选择。",
     "农历所选日期在确定时保留农历原值，回填到 G8 的目标日字段。",
     "切换年月后若原选中日超出新月份长度，自动选新月份月末。",
     "取消不改变原有目标日。"])))

# G10 纪念日管理
w(screen("G10", "纪念日管理", "G6 时间线点击『管理纪念日』进入 · 列表页",
  phone("纪念日管理", '''<div class="inp" style="font-size:8.6px;color:#999">🔍 搜索纪念日名称</div>
    <div class="btn pri" style="width:100%;font-size:9px">＋ 新增纪念日</div>
    <div class="lbl">全部纪念日 · 按目标日倒序 · 4 条</div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>恋爱三周年</b><span style="font-size:7.5px;color:#5a8fd6">编辑 · 删除</span></div>
      <div style="font-size:8px;color:#666">12月13日 · 每年 · 距离还有 12 天</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>结婚纪念日</b><span style="font-size:7.5px;color:#5a8fd6">编辑 · 删除</span></div>
      <div style="font-size:8px;color:#666">11月28日 · 每年 · 已过 3 天</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>初次见面</b><span style="font-size:7.5px;color:#5a8fd6">编辑 · 删除</span></div>
      <div style="font-size:8px;color:#666">10月01日 · 农历 · 不重复</div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <b>每月纪念</b><span style="font-size:7.5px;color:#5a8fd6">编辑 · 删除</span></div>
      <div style="font-size:8px;color:#666">每月 · 距离还有 8 天</div></div>
    <div class="box d" style="font-size:7.6px;color:#888;margin-top:3px">
      改动实时同步到时间线与时间墙标签</div>''', nav="回忆"),
  meta(
    ["顶部搜索框按名称查询，为空时展示全部",
     "「＋ 新增纪念日」进入新增表单",
     "列表按目标日倒序，每项显示名称、目标日（农历录入加标记）、重复设置与倒数或正数",
     "每项提供「编辑」与「删除」"],
    ["输入名称搜索", "清空搜索恢复全部", "新增纪念日", "编辑纪念日", "删除纪念日（二次确认）", "左滑删除"],
    [f"新增 {to('G8 新增 / 编辑纪念日')}",
     f"编辑 {to('G8 新增 / 编辑纪念日')}",
     f"删除后返回 {to('G6 时间线（条目已移除）')}"],
    ["纪念日为唯一数据源：新增、编辑、删除后时间线（8.6）与时间墙 / 月视图纪念日标签（8.7）实时更新。",
     "删除纪念日只移除该纪念日及其标签，备注、评估与其他纪念日不受影响。",
     "搜索只过滤列表展示，不改变纪念日数据与时间线。",
     "农历录入的纪念日在此展示农历原值并加「农历」标记。"])))
endgrp()
print("G 组完成：10 屏")

# ═══════════════════════════════════════════════ H 设置
grp("gh", "H · 设置（需求 12）",
    "设置页提供同步状态与「立即同步」作为 A7/A9/A10 重试流程的用户侧落点。"
    "主题提供纸月历、星图、色域、磨砂玻璃 4 套，点击即应用。"
    "默认卡片状态决定进入月视图时全部卡片的初始状态，单张卡片的切换结果为视图层临时状态。"
    "聊天记录可见性由独立的内容密码保护，经 H8 校验后在 H9 切换，仅本机生效。"
    "「关于」页提供「检查更新」入口，发现新版本后经 H10 展示版本信息与更新说明，"
    "在 H11 应用内下载并展示进度，下载完成后在 H12 启动系统安装器覆盖升级。")

# H1 设置首页
w(screen("H1", "设置首页", "底部导航「设置」",
  phone("设置", '''<div class="lbl">同步</div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between">
        <span>同步状态</span><b>部分成功</b></div>
      <div style="font-size:8px;color:#666;margin-top:2px">
        上次同步 11-13 23:00<br>已同步 27 天 · 失败 3 天</div>
      <div class="row" style="margin-top:3px">
        <div class="btn">查看失败日期</div><div class="btn pri">立即同步</div></div></div>
    <div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>待同步</span><b>2 条</b></div>
      <div style="font-size:8px;color:#666;margin-top:2px">
        离线期间的编辑会在联网后自动提交</div>
      <div class="btn" style="width:100%;margin-top:3px">立即重试</div></div>
    <div class="lbl">偏好</div>
    <div class="box" style="font-size:9px;padding:3px">
      <div style="display:flex;justify-content:space-between">
        <span>聊天记录可见性</span><span style="color:#666">可见 ›</span></div>
      <div style="font-size:8px;color:#666;margin-top:2px">
        仅本机生效，更改需要内容密码</div></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>主题</span><span style="color:#666">纸月历 ›</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>显示偏好</span><span>›</span></div>
    <div class="lbl">说明</div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>隐私说明</span><span>›</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>封面与天气规则说明</span><span>›</span></div>
    <div class="lbl">其他</div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>关于</span><span>›</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>锁定</span><span style="color:#666">立即需要密码 ›</span></div>''', nav="设置"),
  meta(
    ["同步分组：同步状态、上次同步时间、已同步天数、失败天数",
     "「立即同步」按钮",
     "失败天数不为零时显示「查看失败日期」",
     "待同步行：待提交的编辑条数与「立即重试」按钮",
     "偏好分组：聊天记录可见性（右侧显示当前状态并说明仅本机生效）、主题（右侧显示当前主题名）、显示偏好",
     "说明分组：隐私说明、封面与天气规则说明",
     "其他分组：关于、锁定"],
    ["点击「立即同步」", "点击「查看失败日期」", "点击「立即重试」提交待同步的编辑",
     "点击「聊天记录可见性」", "点击「锁定」", "进入各子页"],
    [f"立即同步 {to('A7 同步中')}",
     f"查看失败日期 {to('H7 失败日期列表')}",
     f"立即重试 {to('H1 本屏（提交成功后条数减少，全部成功后该行显示「全部已同步」）')}",
     f"锁定 {to('A2 密码门禁')}",
     f"聊天记录可见性 {to('H8 内容密码校验')}",
     f"主题 {to('H2 主题选择')}", f"显示偏好 {to('H3')}", f"隐私说明 {to('H4')}",
     f"规则说明 {to('H5')}", f"关于 {to('H6')}"],
    ["设置页展示同步状态并提供「立即同步」，作为 A7/A9/A10 重试流程的用户侧落点。",
     "待同步行在有待提交编辑时展示条数与「立即重试」；全部提交完成后该行展示「全部已同步」。",
     "点击「锁定」立即清除密码免输入有效期，返回门禁页重新输入。",
     "聊天记录可见性行右侧展示当前状态，点击先进入内容密码校验，校验通过后才进入开关页。",
     "内容密码与访问密码各自保存、各自修改，默认值相同。"])))

# H2 主题选择
w(screen("H2", "主题选择", "H1 进入 · 4 套主题单选",
  phone("主题", '''<div class="g2">
      <div class="box" style="padding:3px">
        <div class="img" style="height:46px">11日 ☀<br>纸月历预览</div>
        <div style="font-size:9px;font-weight:700;margin-top:2px">纸月历 ✓</div>
        <div style="font-size:7.6px;color:#666">米白纸张 · 细网格 · 衬线标题</div></div>
      <div class="box" style="padding:3px">
        <div class="img" style="height:46px">11日 ☀<br>星图预览</div>
        <div style="font-size:9px;font-weight:700;margin-top:2px">星图</div>
        <div style="font-size:7.6px;color:#666">深蓝夜空 · 星点连线</div></div>
      <div class="box" style="padding:3px">
        <div class="img" style="height:46px">11日 ☀<br>色域预览</div>
        <div style="font-size:9px;font-weight:700;margin-top:2px">色域</div>
        <div style="font-size:7.6px;color:#666">纯白底 · 情绪色块铺满</div></div>
      <div class="box" style="padding:3px">
        <div class="img" style="height:46px">11日 ☀<br>磨砂玻璃预览</div>
        <div style="font-size:9px;font-weight:700;margin-top:2px">磨砂玻璃</div>
        <div style="font-size:7.6px;color:#666">封面模糊 · 半透明面板</div></div>
    </div>''', nav="设置"),
  meta(
    ["2 列网格，4 个带天气图标的主题预览日格",
     "每格：预览图、主题名、视觉特征说明",
     "当前选中项带勾选标识",
     "主题枚举：PAPER_CALENDAR / STAR_MAP / COLOR_FIELD / FROSTED_GLASS"],
    ["点击任一主题立即应用", "返回设置首页"],
    [f"选择主题 → 立即应用并返回 {to('H1 设置首页（主题行显示新主题名）')}",
     f"切主题后回时间墙查看呈现 {to('B3 月视图')}"],
    ["点击立即应用并写入 UserPreference.theme，返回即生效。",
     "主题作用范围：全局底色、卡片容器样式、字体族、分隔线、按钮与标签样式。",
     "封面等级、天气图标、情绪色系的映射规则在 4 套主题下保持一致，随主题变化的部分限于呈现样式。",
     "情绪色系在各主题下保持相同色相序列，由主题调整饱和度与底色对比，越鲜艳明亮越好的辨识方向在 4 套主题下一致。",
     "封面状态在 4 套主题下均展示封面图，情绪色块以蒙层叠加：纸月历与星图 15%、色域 45%、磨砂玻璃 30%。"
     "日期角标、天气与情绪图标绘制在蒙层之上。"])))

# H3 显示偏好
w(screen("H3", "显示偏好", "H1 进入 · 5 项配置",
  phone("显示偏好", '''<div class="lbl">默认卡片状态</div>
    <div class="box" style="font-size:9px;padding:3px">
      <div style="display:flex;justify-content:space-between"><span>封面</span><span>●</span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between"><span>一句话总结</span><span>○</span></div></div>
    <div class="box d" style="font-size:8px;color:#666">
      下次进入月视图时，日卡片按所选状态初始化</div>
    <div class="lbl">趋势默认指标</div>
    <div><span class="chip on">总分</span><span class="chip">亲密度</span>
      <span class="chip">情绪分</span><span class="chip">沟通比</span></div>
    <div class="lbl">趋势默认粒度</div>
    <div><span class="chip">周</span><span class="chip on">月</span><span class="chip">年</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>曲线叠加显示</span><span>○—</span></div>
    <div class="box" style="font-size:9px;padding:3px;display:flex;justify-content:space-between">
      <span>日详情互动统计默认展开</span><span>—●</span></div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["默认卡片状态单选：封面 / 一句话总结",
     "下次进入月视图时按所选状态初始化",
     "趋势默认指标单选：总分 / 亲密度 / 情绪分 / 沟通比", "趋势默认粒度单选",
     "曲线叠加显示开关", "日详情互动统计默认展开开关"],
    ["选择默认卡片状态", "选择趋势默认指标与粒度", "切换两个开关"],
    [f"修改默认卡片状态 → 下次进入月视图生效 {to('B3 月视图')}",
     f"修改趋势偏好 {to('E1 曲线（按新默认加载）')}"],
    ["默认卡片状态作用于进入月视图时的初始化；进入后每张卡片独立切换，切换结果随月视图生命周期存在。",
     "显示偏好共 5 项：默认卡片状态、趋势默认指标、趋势默认粒度、曲线叠加、统计默认展开。"])))

# H4 隐私说明
w(screen("H4", "隐私说明（只读）", "H1 进入",
  phone("隐私说明", '''<div class="box" style="font-size:9px;padding:4px;line-height:1.8">
      <b>本地存储</b><br>
      聊天记录在本地加密存储</div>
    <div class="box" style="font-size:9px;padding:4px;line-height:1.8">
      <b>凭据保管</b><br>
      后端 Token 与 AI Key 存入系统安全存储</div>
    <div class="box" style="font-size:9px;padding:4px;line-height:1.8">
      <b>AI 调用</b><br>
      AI 调用对手机号、身份证号、银行卡号、<br>邮箱、详细地址、验证码执行替换<br>本地保留原文</div>
    <div class="box" style="font-size:9px;padding:4px;line-height:1.8">
      <b>用户编辑数据</b><br>
      总结、备注、收藏、喜好、礼物仅保存在本地</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["本地加密存储说明", "Token 与 AI Key 安全存储说明",
     "AI 调用脱敏说明（替换对象清单）", "用户编辑数据仅本地保存说明"],
    ["阅读", "返回"],
    [f"返回 {to('H1 设置首页')}"],
    None)))

# H5 封面与天气规则
w(screen("H5", "封面与天气规则说明（只读）", "H1 进入 · 合并展示封面、天气、沟通比与情绪色系规则",
  phone("规则说明", '''<div class="lbl">关系分</div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.6">
      由亲密度与情绪分合成 0-100 的关系分<br>
      <span style="color:#666">亲密度占比更高，情绪分为辅</span></div>
    <div class="lbl">封面等级</div>
    <div class="box" style="font-size:8px;padding:3px;line-height:1.7">
      按关系分分 5 档，档位越高关系越亲近<br>
      第 1 档 0-20 · 第 2 档 21-40 · 第 3 档 41-60<br>第 4 档 61-80 · 第 5 档 81-100</div>
    <div class="lbl">亲密与情绪档位</div>
    <div class="box" style="font-size:8px;padding:3px;line-height:1.7">
      亲密度 5 档：0-20 · 21-40 · 41-60 · 61-80 · 81-100<br>
      情绪分 4 档：0-25 · 26-50 · 51-75 · 76-100</div>
    <div class="lbl">封面图</div>
    <div class="box" style="font-size:7.6px;padding:3px;line-height:1.6">
      封面图由服务端按日期提供，与封面等级相互独立<br>
      评估完成后在图上叠加当天的情绪色<br>
      纸月历与星图 15% · 色域 45% · 磨砂玻璃 30%<br>
      <span style="color:#666">图片未下载时显示浅色底，下次同步后补上</span></div>
    <div class="lbl">天气分</div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.6">
      由总分、情绪分、沟通比与亲密度合成<br>
      <span style="color:#666">总分占比最高，情绪分次之，沟通比再次之，亲密度最末<br>
        与封面的关系分各自计算，天气分侧重当天体感</span></div>
    <div class="lbl">沟通比</div>
    <div class="box" style="font-size:8px;padding:3px;line-height:1.7">
      看双方是否对等，不看聊得多少<br>
      投入对等 谁发的条数与字数占多少<br>
      发起对等 谁更常开口说第一句<br>
      响应对等 谁回得更快<br>
      接续对等 话题由谁往下接<br>
      <span style="color:#666">四项越接近越高分，少量来回也能满分<br>
        当天消息不足 4 条时沟通比不计算</span></div>
    <div class="lbl">日天气判定优先级</div>
    <div class="box" style="font-size:7.6px;padding:3px;line-height:1.6">
      1 待评估 未同步或评估未完成<br>
      2 🌫 雾 对话偏单向<br>
      3 ❄ 雪 当天消息很少且情绪平稳<br>
      4-12 按天气分区间：<br>
      🌈95-100 ☀85-94 ⛅75-84 ☁65-74<br>
      🌬55-64 🌦45-54 🌧35-44 ⛈25-34 ⚡0-24</div>
    <div class="box d" style="font-size:7.8px;color:#666">
      雪与雾优先于分数区间，同一分数不会命中两种天气<br>
      周与月的天气按天气分平均值映射，不出现雾与雪</div>
    <div class="lbl">情绪色系</div>
    <div class="box" style="font-size:7.6px;padding:3px">
      暖黄·粉红·浅绿·浅蓝·橙红·灰褐 6 色系<br>
      色相表类型，明度表情绪分 <span class="ic">查看全表 ›</span></div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["关系分构成说明与 5 档区间表",
     "亲密度 5 档与情绪分 4 档的区间",
     "封面图说明：由服务端按日期提供、与封面等级相互独立、评估完成后叠加情绪色蒙层及各主题不透明度、缺图时显示浅色底",
     "天气分构成说明与四项权重的主次顺序",
     "沟通比说明：四个分项的含义、对等度口径与 4 条消息的计算门槛",
     "日天气判定优先级表（含雾与雪的触发情形）",
     "雪雾优先级与周期天气说明",
     "情绪色系概览与查看全表入口"],
    ["阅读规则", "点击「查看全表」", "返回"],
    [f"查看色系全表 {to('E3 情绪色系映射速查')}",
     f"返回 {to('H1 设置首页')}"],
    ["界面用自然语言陈述规则；可执行口径为综合关系分 = 亲密度×0.6 + 情绪分×0.4，"
     "天气综合分 = 总分×0.4 + 情绪分×0.25 + 沟通比×0.2 + 亲密度×0.15，封面等级 L1-L5 对应 5 档区间。",
     "封面等级 L1-L5 与亲密度档 D1-D5、情绪档 E1-E4 只用于本页说明与高光快照，不参与选图。",
     "沟通比 = 投入对等×0.30 + 发起对等×0.25 + 响应对等×0.25 + 接续对等×0.20，"
     "单项对等度 = 2×min(甲,乙)÷(甲+乙)×100，分项不可用时剔除并按剩余权重归一化。",
     "沟通比缺失时天气综合分剔除该项并按剩余权重 0.8 归一化。",
     "雪的可执行阈值：消息总条数 &lt; 10 且情绪分 ≥ 50，界面表述为「当天消息很少且情绪平稳」。",
     "雾的可执行阈值：沟通比 &lt;40，界面表述为「对话偏单向」。",
     "按优先级依次判定，前一条命中即停止，消除分数区间重叠冲突。",
     "本页同时展示封面规则、天气规则与沟通比规则。"])))

# H6 关于
w(screen("H6", "关于（只读）", "H1 进入",
  phone("关于", '''<div class="ctr" style="flex:0 0 auto;padding:6px 0">
      <div class="img" style="width:44px;height:44px">LOGO</div>
      <div style="font-size:10px;font-weight:700">LingLing</div>
      <div style="font-size:8.5px;color:#666">版本 1.1.0</div></div>
    <div class="box" style="font-size:8.5px;padding:3px;display:flex;justify-content:space-between">
      <span>数据库结构版本</span><span class="mono">1</span></div>
    <div class="box" style="font-size:8.5px;padding:3px;display:flex;justify-content:space-between">
      <span>规则版本</span><span class="mono">2</span></div>
    <div class="box" style="font-size:8.5px;padding:3px;display:flex;justify-content:space-between">
      <span>AI 提示词版本</span><span class="mono">v2</span></div>
    <div class="box" style="font-size:8.5px;padding:3px;display:flex;justify-content:space-between">
      <span>封面资源版本</span><span class="mono">c-3f9a1b2e</span></div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.7">
      <b>数据来源</b><br>
      聊天记录来自配置的后端服务<br>
      评估由 AI 服务生成</div>
    <div class="box" style="font-size:8.5px;padding:3px;line-height:1.7">
      <b>本地存储位置</b><br>
      <span style="font-size:7.8px">应用沙盒内的 Documents 目录</span></div>
    <div class="btn pri" style="width:100%;margin-top:3px">检查更新</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["应用名称与应用版本",
     "数据库结构、规则、AI 提示词、封面资源四条版本与应用版本同屏展示",
     "数据来源说明", "本地数据存储位置说明",
     "「检查更新」按钮"],
    ["阅读", "检查更新", "返回"],
    [f"点击「检查更新」发现新版本 {to('H10 检查更新')}",
     f"已是最新 / 暂无发布 / 失败 {to('H10 检查更新（提示态）')}",
     f"返回 {to('H1 设置首页')}"],
    ["五条版本轴同屏展示，一张截图即可读全排查所需的版本信息。",
     "界面只呈现版本数值，字段名 appVersion、schemaVersion、ruleVersion、promptVersion、"
     "coverPoolVersion 留在实现层，五者各自独立取值互不换算。",
     "封面资源版本取最近一次同步时服务端下发的 coverVersion，从未同步时显示「--」。",
     "「检查更新」以语义版本号与构建号比较，详见 12.8。"])))

# H7 失败日期列表
w(screen("H7", "失败日期列表", "H1 点击「查看失败日期」· 与 A10 同组件",
  phone("失败日期", '''<div class="box" style="background:#f0f0f0;font-size:9px;padding:3px">
      失败 3 天 · 上次尝试 11-13 23:00</div>
    <div class="box" style="font-size:9px;padding:3px">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-05 请求超时</span><span class="btn" style="padding:1px 4px">重试</span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-08 服务端错误</span><span class="btn" style="padding:1px 4px">重试</span></div>
      <div class="hr"></div>
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span>11-09 请求超时</span><span class="btn" style="padding:1px 4px">重试</span></div>
    </div>
    <div class="btn pri" style="width:100%">重试全部失败项</div>
    <div class="box d" style="font-size:8px;color:#777">
      与 A10 部分成功页使用同一组件</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["失败天数与上次尝试时间",
     "失败日期列表（日期 + 失败原因 + 单日重试按钮）",
     "「重试全部失败项」按钮"],
    ["单日重试", "批量重试", "返回设置"],
    [f"重试成功则移除该行；全部成功 {to('H1 设置首页（状态更新）')}",
     f"返回 {to('H1 设置首页')}"],
    ["与 A10 使用同一组件，保证两处重试粒度一致。"])))

# H8 内容密码校验
w(screen("H8", "内容密码校验", "H1 点击「聊天记录可见性」· 每次更改必经",
  phone("内容密码", '''<div class="ctr">
    <div style="font-size:10px;font-weight:700">更改聊天记录可见性</div>
    <div style="font-size:9px;color:#666;text-align:center">请输入内容密码</div>
    <div class="inp" style="width:100%;text-align:center;letter-spacing:3px;font-size:12px">● ● ● ● ● ●</div>
    <div class="btn pri" style="width:100%">确认</div>
    <div class="box" style="width:100%;font-size:8px;color:#666;line-height:1.7">
      内容密码与访问密码各自独立<br>更改一个不影响另一个</div>
  </div>''', nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["标题「更改聊天记录可见性」与提示文案「请输入内容密码」",
     "密码输入框，输入内容以圆点遮蔽",
     "「确认」按钮，输入框为空时置灰",
     "说明：内容密码与访问密码各自独立",
     "页面不展示任何聊天、评分或总结内容"],
    ["输入内容密码", "点击「确认」", "返回"],
    [f"密码正确 {to('H9 聊天记录可见性')}",
     f"密码错误 {to('H8 本屏（提示「密码错误」并清空输入框）')}",
     f"连续错误 5 次 {to('H8 本屏（输入框禁用并显示剩余秒数）')}",
     f"返回 {to('H1 设置首页')}"],
    ["每次更改可见性都要求输入内容密码，不存在免输入有效期。",
     "错误次数上限 5 次、锁定时长 60 秒，与访问密码取同一组阈值而计数各自独立，一处锁定不影响另一处。",
     "客户端在本地比对密码哈希，不发起网络请求，断网时照常校验。",
     "内容密码由后端持有并在每次成功同步时刷新，默认值与访问密码相同而各自保存。"])))

# H9 聊天记录可见性
w(screen("H9", "聊天记录可见性", "H8 校验通过后进入",
  phone("聊天记录可见性", '''<div class="box" style="font-size:9px;padding:4px">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <span><b>显示聊天记录</b></span>
        <span class="btn pri" style="padding:1px 6px">已开启</span></div>
      <div style="font-size:8px;color:#666;margin-top:3px;line-height:1.7">
        关闭后日详情不显示消息气泡、亮点与<br>有趣内容、一句话总结</div></div>
    <div class="box" style="font-size:8.5px;padding:4px;line-height:1.8">
      <b>关闭后仍然显示</b><br>
      日期 · 天气 · 情绪 · 总分 · 亲密度<br>
      沟通比 · 互动统计 · 趋势与月视图</div>
    <div class="box" style="font-size:8.5px;padding:4px;line-height:1.8">
      <b>生效范围</b><br>
      仅本机生效，不影响其他设备<br>
      重启应用后保持当前设置</div>
    <div class="box" style="font-size:8.5px;padding:4px;line-height:1.8">
      <b>与数据无关</b><br>
      聊天记录照常同步与保存<br>
      AI 评估照常执行</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["「显示聊天记录」开关与当前状态",
     "关闭后隐藏内容的说明：消息气泡、亮点与有趣内容、一句话总结",
     "关闭后仍然显示的内容清单",
     "生效范围说明：仅本机生效、重启后保持",
     "与数据无关说明：同步、保存、AI 评估照常"],
    ["切换开关", "返回"],
    [f"切换后立即生效 {to('H1 设置首页（该行状态同步更新）')}",
     f"返回 {to('H1 设置首页')}"],
    ["切换后立即生效并返回设置页，不需要二次确认。",
     "该设置仅本机生效，不随用户偏好回写后端，一台设备设为不可见不影响其他设备。",
     "设为不可见后重启应用保持不可见，状态存于本机加密缓存。",
     "不可见只影响展示：聊天记录、总结、亮点照常同步与保存，AI 评估照常执行。",
     "不可见时长按面板只保留收藏与取消，编辑总结与添加备注入口隐藏，避免经编辑框读到原文。"])))

# H10 检查更新
w(screen("H10", "检查更新（发现新版本）", "H6 关于 点击「检查更新」",
  phone("检查更新", '''<div class="box" style="font-size:9px;padding:5px;background:#f2f2f2">
      <div style="display:flex;justify-content:space-between;align-items:center">
        <b style="font-size:11px">发现新版本 1.2.0</b>
        <span style="font-size:8px;color:#666">当前 1.1.0</span></div>
      <div style="font-size:8px;color:#666;margin-top:2px">安装包大小 28.6 MB</div></div>
    <div class="lbl">更新说明</div>
    <div class="box" style="font-size:8.5px;padding:4px;line-height:1.8">
      · 新增纪念日农历录入与重复设置<br>
      · 优化对话流消息类型展示<br>
      · 修复部分设备同步失败的问题</div>
    <div class="btn pri" style="width:100%;margin-top:3px">下载并更新</div>
    <div class="box d" style="font-size:7.8px;color:#777">
      仅从 HTTPS 地址下载，安装前校验包名与签名</div>
    <div class="box" style="font-size:8px;color:#666;line-height:1.7">
      已是最新：当前已是最新版本<br>
      无发布：暂无发布版本<br>
      请求失败：检查更新失败，请稍后重试</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["新版本号、当前版本号与安装包大小",
     "更新说明（纯文本，不渲染链接）",
     "「下载并更新」按钮",
     "提示态文案：当前已是最新版本 / 暂无发布版本 / 检查更新失败，请稍后重试"],
    ["下载并更新", "返回"],
    [f"点击「下载并更新」 {to('H11 下载中')}",
     f"已是最新 / 暂无发布 / 失败 {to('H10 本屏（仅显示提示态文案，不出现下载入口）')}",
     f"返回 {to('H6 关于')}"],
    ["以语义版本号与构建号比较，安装包版本高于当前安装版本才视为有新版本。",
     "版本相同或更旧时提示「当前已是最新版本」，不出现下载入口。",
     "发布接口 404 提示「暂无发布版本」，请求失败提示「检查更新失败，请稍后重试」。",
     "更新说明仅以纯文本展示，不解析为可点击链接。"])))

# H11 下载中
w(screen("H11", "下载中", "H10 点击「下载并更新」",
  phone("下载中", '''<div class="lbl">正在下载新版本 1.2.0</div>
    <div class="box" style="padding:5px">
      <div style="height:6px;background:#ddd;border-radius:3px;overflow:hidden">
        <div style="width:62%;height:100%;background:#444"></div></div>
      <div style="display:flex;justify-content:space-between;font-size:8px;margin-top:3px">
        <span>已下载 17.8 MB / 28.6 MB</span><b>62%</b></div></div>
    <div class="btn" style="width:100%;margin-top:3px">取消下载</div>
    <div class="box" style="font-size:8px;color:#666;line-height:1.7">
      下载在应用内进行，不再跳转外部浏览器<br>
      失败或中断可点击「重新下载」，已下载内容在本地缓存</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["进度条、百分比",
     "已下载大小 / 总大小",
     "「取消下载」按钮",
     "进行中提示文案"],
    ["取消下载", "返回"],
    [f"下载完成 {to('H12 下载完成·安装')}",
     f"取消下载 {to('H10 检查更新（保留「重新下载」入口）')}",
     f"下载失败 {to('H11 本屏（提示「下载失败，请重试」并提供重新下载）')}"],
    ["下载在应用内进行并展示进度条、百分比与已下载／总大小。",
     "支持取消下载，取消后保留「重新下载」入口。",
     "已下载完成的安装包在本地缓存，再次进入可跳过下载直接安装。",
     "仅允许从 HTTPS 地址下载，非 HTTPS 地址视为无效发布并不予下载。"])))

# H12 下载完成·安装
w(screen("H12", "下载完成·安装", "H11 下载完成",
  phone("下载完成", '''<div class="ctr" style="flex:0 0 auto;padding:6px 0">
      <div class="img" style="width:44px;height:44px">APK</div>
      <div style="font-size:10px;font-weight:700">新版本 1.2.0 已下载</div>
      <div style="font-size:8px;color:#666">28.6 MB · 已校验包名与签名</div></div>
    <div class="btn pri" style="width:100%">安装</div>
    <div class="box" style="font-size:8px;color:#666;line-height:1.7">
      点击「安装」将打开系统安装器<br>
      「允许安装未知来源应用」等授权由系统弹窗处理</div>
    <div class="box d" style="font-size:7.8px;color:#777">
      应用不静默安装、不绕过系统确认；取消后保留再次安装入口</div>''',
    nav="设置", ics='<span class="ic">←</span>'),
  meta(
    ["下载完成的版本号与安装包大小",
     "「已校验包名与签名」状态",
     "「安装」按钮",
     "系统授权由系统弹窗处理的说明"],
    ["安装", "返回"],
    [f"点击「安装」 {to('系统安装器（PackageInstaller）覆盖安装 → 安装成功后 H6 显示新版本号')}",
     f"包名或签名不一致 {to('H12 本屏（提示「安装包校验失败」并拒绝安装）')}",
     f"取消系统安装弹窗 {to('H12 本屏（保持当前版本，保留再次安装入口）')}"],
    ["点击「安装」启动系统安装器（PackageInstaller）发起覆盖安装。",
     "安装前校验下载文件的包名与签名与当前应用一致，不一致拒绝并提示「安装包校验失败」。",
     "系统授权由系统弹窗处理，应用不静默安装、不绕过系统确认。",
     "安装成功后再次进入「关于」页显示新版本号；用户取消系统弹窗时保持当前版本。"])))
endgrp()
print("H 组完成：12 屏")

# ═══════════════════════════════════════════════ 规则速查
w('''<div class="grp" id="rules">
<h2>规则速查</h2>
<div class="gnote">全部可执行规则速查，与需求文档一致。</div>
<div class="doc" style="margin-top:16px">
<table class="tb">
<tr><th style="width:130px">规则项</th><th>规则内容</th></tr>
<tr><td>启动页</td><td>存在。配置加载超时上限 8 秒，超时文案「配置加载超时，请检查应用配置文件后重新启动」+「重新加载」按钮（重新计时）</td></tr>
<tr><td>登录流程</td><td>鉴权凭据由配置文件提供，配置有效后进入密码门禁</td></tr>
<tr><td>密码门禁</td><td>配置加载成功后进入 A2 密码门禁，密码正确进入同步流程，密码错误显示「密码错误」并清空输入框，门禁页不展示任何数据内容</td></tr>
<tr><td>免输入有效期</td><td>校验通过后 10 分钟内重新进入直接放行，有效期按单调时钟计时，修改设备系统时间不延长有效期；退到后台不清除有效期，设置页点击「锁定」立即清除</td></tr>
<tr><td>门禁错误锁定</td><td>连续错误 5 次锁定 60 秒，期间输入框禁用并显示剩余秒数；锁定状态与错误次数保存在本地，重启应用后继续生效，锁定结束后再次输错立即重新锁定</td></tr>
<tr><td>密码来源</td><td>后端下发加盐哈希与盐值，客户端在本地比对哈希，断网时门禁照常工作；每次成功同步刷新缓存的哈希与盐值，后台改密码后各端在下一次同步后生效</td></tr>
<tr><td>内容密码</td><td>控制聊天记录可见性开关，与访问密码各自保存、各自修改，默认值相同；每次更改可见性都要求输入，不存在免输入有效期；错误次数上限与锁定时长取同一组阈值而计数各自独立，一处锁定不影响另一处</td></tr>
<tr><td>聊天记录可见性</td><td>设为不可见时日详情取 D9 呈现：隐藏消息气泡、亮点、有趣内容与一句话总结，保留日期、天气、情绪、总分、亲密度、沟通比与 12 项互动统计；日卡片总结态显示「内容已隐藏」，封面态照常；回忆页高光条目隐藏总结与亮点；趋势页与月视图不受影响</td></tr>
<tr><td>可见性生效范围</td><td>仅本机生效，不随用户偏好回写后端，一台设备设为不可见不影响其他设备；重启应用保持当前设置；只影响展示，聊天记录照常同步与保存，AI 评估照常执行</td></tr>
<tr><td>不可见时的操作</td><td>长按面板只保留收藏与取消，编辑总结与添加备注入口隐藏，避免经编辑框读到原文；重新评估入口保留，评估结果写入后仍按隐藏规则呈现</td></tr>
<tr><td>每日定时导入</td><td>后端每日 01:00 处理前一天的聊天记录：取导出文件 → 按权威时区归入日期 → 写日文件 → 更新 manifest → 入队评估；导出文件不存在记为「无待处理数据」而非失败；日文件内容未变则跳过评估</td></tr>
<tr><td>定时导入补偿</td><td>失败日期由次日执行补偿，范围为最近 7 天内日文件缺失或评估为 FAILED 的日期，已成功的日期不重复处理；定时任务只在后端产生数据，客户端仍按启动或手动触发拉取</td></tr>
<tr><td>配置录入</td><td>配置由代码或配置文件维护，待配置页为只读提示页</td></tr>
<tr><td>Token 更新</td><td>Token 由配置文件维护，鉴权失败页操作限于重试同步与离线查看</td></tr>
<tr><td>取消同步</td><td>提供「取消同步」。停止新请求、中断传输中请求，已落盘日文件保留；取消后可「继续同步」断点续传</td></tr>
<tr><td>同步失败形态</td><td>整页失败态，展示失败原因分类与最近成功同步时间</td></tr>
<tr><td>失败日期</td><td>向用户暴露失败日期列表，重试粒度支持单日 + 批量；设置页 H7 与 A10 同组件</td></tr>
<tr><td>手动同步按钮</td><td>时间墙空状态手动同步入口位于设置页「立即同步」</td></tr>
<tr><td>数据归属</td><td>后端持有权威数据，客户端缓存用于展示与离线查看；各端拉取同一份数据，同步时远端版本覆盖本地缓存</td></tr>
<tr><td>编辑回写</td><td>用户编辑总结、备注、收藏、高光、喜好、礼物、偏好后立即写本地缓存并入回写队列，界面即时反映结果；联网时队列按入队顺序自动提交，无需手动触发</td></tr>
<tr><td>离线编辑标识</td><td>离线编辑在界面显示「待同步」标识，提交成功后标识消失</td></tr>
<tr><td>回写重试</td><td>回写失败按退避重试上限 5 次，耗尽后设置页展示「待同步 N 条」与「立即重试」；队列为空时该行展示「全部已同步」</td></tr>
<tr><td>多端编辑冲突</td><td>同一条记录的多次本地编辑在队列中合并为最后一次结果提交一次；多端编辑时后端按 updatedAt 保留较新者，本地编辑被覆盖时提示「该条内容已在其他设备上更新，已显示最新版本」</td></tr>
<tr><td>年度天气</td><td>年视图不展示年度关系天气</td></tr>
<tr><td>年→月导航</td><td>点击年份进入 12 个月宫格选择页（3 列 × 4 行，无记录置灰），再点月份进入月视图</td></tr>
<tr><td>卡片手势分工</td><td>点击卡片主体在封面态与一句话总结态之间切换该张卡片；卡片右下角独立箭头进入日详情</td></tr>
<tr><td>月份切换</td><td>顶部切换器 ◀ 年月 ▶，点击年月文字返回月份选择页</td></tr>
<tr><td>封面态信息条</td><td>左下角一条信息条，内容为日期、天气图标、天气分数，置于半透明暗色底衬之上以保证封面图上的可读性</td></tr>
<tr><td>总结态信息行</td><td>顶部一行展示日期、天气图标、情绪图标，右上角展示来源标识「已编辑」或「AI」</td></tr>
<tr><td>卡片墙列数</td><td>2 列，卡片面积加大以容纳总结态的 120 字</td></tr>
<tr><td>未同步日呈现</td><td>月视图置灰 + 「未同步」占位；点箭头进 D7b，提供「同步这一天」</td></tr>
<tr><td>卡片两态作用域</td><td>封面态 ⇄ 一句话总结态。每张卡片独立切换，点击一张只改变这张，同屏可同时存在两种状态，界面不提供全部切换入口。进入月视图时按显示偏好的默认卡片状态初始化，切换结果随月视图生命周期存在</td></tr>
<tr><td>总结来源标识</td><td>用户编辑过显示「已编辑」，未编辑显示「AI」</td></tr>
<tr><td>总结为空文案</td><td>评估未完成「今天还没有总结」／评估失败「总结生成失败」／未同步「这天还没有同步」</td></tr>
<tr><td>长按菜单形态</td><td>底部动作面板，含收藏、编辑总结、添加备注；重新评估入口位于日详情</td></tr>
<tr><td>用户总结字数</td><td>上限 120 字，与 AI 输出同限制。卡片宽 179pt、可用高 193pt，13pt 字号下可排 10 行每行约 12 字</td></tr>
<tr><td>恢复为 AI 总结</td><td>提供。保存后清空 userSummary，来源标识回「AI」；AI 原始总结为空时按钮置灰</td></tr>
<tr><td>未保存退出</td><td>总结与备注均需二次确认</td></tr>
<tr><td>备注标记与字数</td><td>备注非空时日卡片显示 📝 标记；字数上限 200 字</td></tr>
<tr><td>亮点与有趣内容</td><td>日详情只读展示，不可编辑</td></tr>
<tr><td>互动统计图形化</td><td>12 项固定顺序：占比用双色水平堆叠条，时间用时间轴，其余用数值卡片</td></tr>
<tr><td>连续对话段阈值</td><td>相邻消息间隔超过 30 分钟视为新段</td></tr>
<tr><td>沟通比</td><td>= 投入对等×0.30 + 发起对等×0.25 + 响应对等×0.25 + 接续对等×0.20。单项对等度 = 2×min(甲,乙)÷(甲+乙)×100，分项不可用时剔除并按剩余权重归一化；消息总条数 &lt; 4 时缺失。由客户端从互动统计计算，不由 AI 输出</td></tr>
<tr><td>天气综合分</td><td>= 总分 × 0.4 + 情绪分 × 0.25 + 沟通比 × 0.2 + 亲密度 × 0.15（四舍五入）。沟通比缺失时剔除该项并按剩余权重 0.8 归一化。与封面综合关系分（亲密度×0.6+情绪分×0.4）独立计算，DayWeather.score 存储天气综合分</td></tr>
<tr><td>天气判定</td><td>优先级：待评估 → 雾（沟通比&lt;40）→ 雪（消息总条数 &lt; 10 且情绪分 ≥ 50）→ 天气综合分九档区间。前一条命中即停止</td></tr>
<tr><td>周期天气</td><td>周/月按有评估日期的天气综合分平均值映射，不应用雾与雪</td></tr>
<tr><td>无消息 vs 未同步</td><td>两种独立空状态。无消息可编辑总结、无同步入口；未同步提供「同步这一天」</td></tr>
<tr><td>无消息日卡片样式</td><td>只显示日期，不展示封面、天气、情绪、分数与总结；底色取主题最浅中性色、整卡不透明度 40%、无边框无投影，与有消息卡片的层次差异来自投影的有无。右下角箭头保留，写入总结或备注后恢复全不透明</td></tr>
<tr><td>无评估日编辑总结</td><td>允许</td></tr>
<tr><td>曲线点跳转</td><td>点对应什么就跳什么：周粒度→日详情、月粒度→该周日卡片列表、年粒度→该月月视图</td></tr>
<tr><td>曲线粒度与范围</td><td>仅周/月/年，无日粒度。选择后默认当前周期，可左右切换</td></tr>
<tr><td>曲线断点</td><td>缺评估日期断开，不连线不补零</td></tr>
<tr><td>曲线与热力图</td><td>同页 Tab 切换</td></tr>
<tr><td>情绪色系</td><td>30 种情绪归 6 色系：暖黄（愉悦）粉红（亲密）浅绿（平和）浅蓝（低落）橙红（激动）灰褐（疲惫）</td></tr>
<tr><td>情绪格子视觉</td><td>色相表情绪类型，明度与饱和度表情绪分。76-100 最鲜艳、51-75 中高、26-50 中低、0-25 最灰暗；待评估中性灰</td></tr>
<tr><td>喜好与礼物结构</td><td>同页双 Tab</td></tr>
<tr><td>喜好默认排序</td><td>星级降序，星级相同按更新时间降序</td></tr>
<tr><td>礼物默认排序</td><td>计划日期升序，无计划日期排最后并按更新时间降序</td></tr>
<tr><td>删除触发</td><td>统一长按触发，均需二次确认</td></tr>
<tr><td>必填校验</td><td>必填为空时保存按钮置灰；点击后字段下方红色提示 + 输入框边框变红，开始输入后消失</td></tr>
<tr><td>条目图片选择</td><td>相册或拍照，每条目一张，重选即替换。支持 JPEG、PNG、HEIC、WebP，选择后进入 1:1 裁剪</td></tr>
<tr><td>图片客户端压缩</td><td>长边上限 1600 像素，统一转 JPEG 质量 80；超过 2 MB 按质量 70、60 递降重压，三次仍超过提示「图片过大，请换一张」。剥离地理位置、设备型号与时间戳，保留朝向并旋转为正向图。单张压缩耗时上限 3 秒</td></tr>
<tr><td>图片上传与展示</td><td>图片与条目分两步提交，幂等键为条目标识 + 图片内容哈希。上传失败时条目其他字段照常保存，图片位显示「图片待上传」与重试入口。列表位展示后端生成的 320 像素缩略图，本地缓存上限 200 MB 按最近最少使用淘汰</td></tr>
<tr><td>喜好必填项</td><td>名称、类型、分类（后两项有默认值）</td></tr>
<tr><td>礼物必填项</td><td>名称、分类、等级、场合、状态、优先级（除名称外均有默认值）</td></tr>
<tr><td>自定义分类</td><td>支持新增。内置 26 项不可编辑删除；自定义可编辑删除，删除后相关喜好重置为「其他」</td></tr>
<tr><td>删除喜好的连带</td><td>关联礼物保留并断开关联（preferenceId 置空），礼物显示「来源喜好已删除」</td></tr>
<tr><td>共同喜好</td><td>喜好条目上的标记字段，手动标记后在喜好列表筛选查看。取值：共同喜欢 / 共同不喜欢 / TA 喜欢我不喜欢 / 待确认 / 独立喜好</td></tr>
<tr><td>加入礼物表单</td><td>包含优先级字段；保存后跳转礼物 Tab 并定位新建条目</td></tr>
<tr><td>筛选形态</td><td>底部浮层。常用 2-3 项默认展开，其余收进「更多筛选」折叠区</td></tr>
<tr><td>喜好筛选维度</td><td>展开：类型/分类/星级；更多：共同喜好状态/是否已加礼物/是否有图片</td></tr>
<tr><td>礼物筛选维度</td><td>展开：状态/分类/优先级；更多：等级/场合/预算档/是否有关联喜好</td></tr>
<tr><td>筛选多选与持久化</td><td>全维度支持多选，条件跨会话保留（FilterState）</td></tr>
<tr><td>礼物归档</td><td>已取消与已归档在主列表隐藏，另设独立归档视图，支持恢复状态</td></tr>
<tr><td>礼物来源追溯</td><td>详情可跳转来源喜好并定位；无关联显示「无关联喜好」，已删除显示「来源喜好已删除」</td></tr>
<tr><td>关联喜好修改</td><td>通过下拉选择变更或解除关联</td></tr>
<tr><td>礼物状态流转</td><td>全状态可任意跳转与回退</td></tr>
<tr><td>已送出 vs 已收到</td><td>已送出＝已寄出或交付但未确认收到；已收到＝已确认对方收到</td></tr>
<tr><td>送出日期</td><td>状态变更为已送出时自动写入当天；变更为已收到且送出日期为空时自动写入当天；列表与详情展示</td></tr>
<tr><td>高光类型判定</td><td>优先级：综合高光（总分≥90 且情绪≥85 且亲密≥85）→ 高亲密（亲密≥90）→ 高情绪（情绪≥90）→ 有趣对话（有趣内容≥2）→ 高总分</td></tr>
<tr><td>高光类型筛选</td><td>支持。顶部横向筛选条，含「全部」+ 5 种类型</td></tr>
<tr><td>手动标记高光</td><td>日详情提供入口，类型固定为综合高光；已有高光时显示为「取消高光标记」</td></tr>
<tr><td>高光删除</td><td>长按触发 + 确认，标记 deleted；该日期重新评估并仍达标时重新生成</td></tr>
<tr><td>高光空状态</td><td>向用户暴露阈值数字，数字从配置读取</td></tr>
<tr><td>设置同步入口</td><td>设置页展示同步状态、上次同步时间、已同步/失败天数，提供「立即同步」与「查看失败日期」</td></tr>
<tr><td>显示偏好项</td><td>5 项：默认卡片状态、趋势默认指标、趋势默认粒度、曲线叠加显示、互动统计默认展开</td></tr>
<tr><td>主题</td><td>4 套单选：纸月历 PAPER_CALENDAR（默认）、星图 STAR_MAP、色域 COLOR_FIELD、磨砂玻璃 FROSTED_GLASS。点击即应用并写入 UserPreference.theme</td></tr>
<tr><td>主题作用范围</td><td>全局底色、卡片容器样式、字体族、分隔线、按钮与标签样式。封面等级、天气图标、情绪色系的映射规则在 4 套主题下一致</td></tr>
<tr><td>配置与偏好分离</td><td>AppConfig 只读（sync/ai/thresholds）；UserPreference 可写（theme、cardDefaultState、趋势默认项等），同步与配置重载保留</td></tr>
<tr><td>STALE 表现</td><td>沿用上次成功评估的分数、天气、情绪着色与封面蒙层；卡片角标加「待重评」标识；曲线正常连线</td></tr>
<tr><td>评估版本</td><td>evalVersion 首次为 1，每次重新评估 +1；同时刷新 fileHash、promptVersion、evaluatedAt</td></tr>
<tr><td>提示词版本策略</td><td>新版本对其生效后新同步的日期生效；历史日期保留原结果与原 promptVersion，手动「重新评估」时使用当前版本</td></tr>
<tr><td>评估调度</td><td>同步完成后本次新增或变更的全部日期立即入队；按日期倒序从最近开始；并发 3（ai.concurrency 可配，1-5）；单次同步上限 300 个日期</td></tr>
<tr><td>超上限日期</td><td>超过 300 个时取最近 300 个入队，更早日期保持 PENDING，用户进入其日详情时触发单日评估并优先于队列剩余任务</td></tr>
<tr><td>脱敏对象</td><td>手机号、身份证号、银行卡号、邮箱、详细地址、验证码替换为占位标识；姓名与昵称保留原文；本地存储与对话流展示保留原文</td></tr>
<tr><td>时区基准</td><td>日期归属以后端切分日文件的时区为权威，日文件 date 即唯一标识；设备时区变化不改变日期归属与统计结果</td></tr>
<tr><td>当天数据</td><td>当天为进行中日期，保持 PENDING、天气显示待评估、封面照常展示服务端分配的图且不叠蒙层，可查看对话流与编辑总结备注；跨入次日后入队评估</td></tr>
<tr><td>封面图分配</td><td>后端按日期分配，本期每个有消息的日期都取 default.png，0 消息日期不分配；客户端不选图、不内置封面图。封面等级 L1-L5 只用于规则说明页与高光快照，不参与选图</td></tr>
<tr><td>封面缓存</td><td>同步时下载缺失或内容哈希变化的封面图，同一张图只存一份；不计入 200 MB 条目图片上限、不参与淘汰；下载失败不计入失败日期，下次同步补拉；清除缓存一并清除</td></tr>
<tr><td>封面缺图占位</td><td>未下载、下载失败或文件损坏时图片位展示当前主题的浅色占位块，不带文字；日期、天气、情绪图标与角标照常展示。封面图透明区域露出当前主题的卡片底色</td></tr>
<tr><td>封面情绪蒙层</td><td>4 套主题均展示封面图，情绪色块作蒙层叠加：纸月历 15% · 星图 15% · 色域 45% · 磨砂玻璃 30%（叠在模糊后的封面图上）。评估状态为 PENDING、RUNNING、FAILED 的日期不叠蒙层，STALE 按上次成功评估叠加</td></tr>
<tr><td>共同喜好语义</td><td>喜好「类型」代表 TA 的态度，commonStatus 代表双方态度组合。类型 = 喜欢且 commonStatus = CONFLICT 表示 TA 喜欢而我不喜欢</td></tr>
<tr><td>0 消息日</td><td>不调用 AI，状态保持 PENDING，不写入 DailyEvaluation，不计入均分、周期天气与曲线；12 项统计显示「--」</td></tr>
<tr><td>字数口径</td><td>仅统计 TEXT 类型 content 的 Unicode 码点数；其余类型字数计 0、条数照常计入；系统消息不计入统计与对话段判定</td></tr>
<tr><td>周期零评估降级</td><td>周期内已评估日期数为 0 时，周期天气取 PENDING、均分为空，界面显示「--」，月份格保持可点击</td></tr>
<tr><td>曲线聚合口径</td><td>周粒度每点为单日值；月/年粒度每点为周期内 SUCCESS 与 STALE 日期的算术平均并四舍五入。周以周一起始</td></tr>
<tr><td>periodKey 格式</td><td>周 2026-W46、月 2026-11、年 2026，跨年周按 ISO 8601 归属</td></tr>
<tr><td>周定位态</td><td>趋势月粒度数据点跳转该周起始日所属月份的月视图，该周 7 张卡片描边高亮 + 周摘要行 +「显示全月」</td></tr>
<tr><td>高光唯一性</td><td>同一日期最多一条有效高光（deleted=false），以日期为唯一键。重评后不再达标则置 deleted，类型变化则更新不新增</td></tr>
<tr><td>删除级联</td><td>删除礼物后重算来源喜好 giftAdded；删除自定义分类同步清理 FilterState 中该分类条件；跳转定位前清除目标列表筛选</td></tr>
<tr><td>未同步日卡片</td><td>卡片主体为占位区，两态切换不适用；长按面板的收藏、编辑总结、添加备注均可用；已有用户总结时占位区展示该总结</td></tr>
<tr><td>规则说明页</td><td>封面规则与天气规则合并展示，并链到情绪色系全表</td></tr>
<tr><td>关于页内容</td><td>版本号、AI 提示词版本、封面资源版本（从未同步显示「--」）、数据来源、本地存储位置</td></tr>
</table>
</div>
</div>
''')

# ═══════════════════════════════════════════════ 封面图分配与缓存
w('''
<div class="grp" id="coverimg">
<h2>封面图分配与缓存</h2>
<div class="gnote">封面图由服务端按日期分配，客户端在同步时预取、按内容哈希缓存并展示，客户端不选图也不内置封面图。对应需求文档 5.2，影响屏幕 A7 · C1 · C3 · D8 · H5 · H6。</div>
<table class="tb">
<tr><th style="width:150px">环节</th><th>规则</th></tr>
<tr><td>分配</td><td>后端按日期分配 coverId。本期每个有消息的日期都取 backend/images/default.png，包括进行中、待评估、评估失败与待重评的日期；0 消息日期不分配，卡片按 C8 弱化样式展示。按日期选图的规则后续补充，只改后端</td></tr>
<tr><td>图片规格</td><td>后端从原图派生长边 1080 像素的 WebP，保留透明通道，原图不下发客户端。卡片 3:4，封面图居中裁切铺满，原图主体须落在中央 3:4 区域</td></tr>
<tr><td>同步预取</td><td>拉完日文件与评估结果后拉取同步区间的封面分配，与本地记录的内容哈希比对，下载缺失或哈希变化的图；多个日期共用一张图时只下载一次</td></tr>
<tr><td>本地缓存</td><td>按内容哈希持久保存，与条目图片分开存放，不计入 200 MB 上限、不按最近最少使用淘汰；不再被任何日期引用的旧图在同步结束时删除；清除缓存一并清空，清空后立即重新拉取分配并下载，不等待下一次同步；离线时联网后执行</td></tr>
<tr><td>失败处理</td><td>封面下载失败不计入失败日期，不改变本次同步的结果状态；取消同步时已下载的保留，未下载的下次同步补拉</td></tr>
<tr><td>缺图占位</td><td>未下载、下载失败或本地文件损坏时图片位展示当前主题的浅色占位块，不带文字与错误提示；日期、天气图标、天气分数、情绪图标与角标照常展示；补拉成功后替换为封面图</td></tr>
<tr><td>透明区域与蒙层</td><td>透明区域露出当前主题的卡片底色。有成功评估结果的日期叠加情绪色蒙层，纸月历 15% · 星图 15% · 色域 45% · 磨砂玻璃 30%；PENDING、RUNNING、FAILED 不叠加，STALE 按上次成功评估叠加</td></tr>
<tr><td>封面等级</td><td>L1-L5 由客户端按综合关系分（亲密度×0.6 + 情绪分×0.4）计算，只用于规则说明页与高光快照，不参与选图</td></tr>
<tr><td>封面资源版本</td><td>由服务端随分配下发，原图或分配规则变化时随之变化，展示于关于页，从未同步时显示「--」。封面图由后端替换，客户端不需要发版</td></tr>
</table>
</div>
''')
print("封面图分配与缓存完成")

# ═══════════════════════════════════════════════ 页脚
w('''<footer>
<p><b>屏幕统计</b>：A 启动与同步 10 屏 · B 时间墙 7 屏 · C 日卡片 10 屏 · D 日详情 12 屏 ·
E 趋势 4 屏 · F 喜好与礼物 14 屏 · G 回忆 10 屏 · H 设置 12 屏 ——<b>共 79 屏</b>。</p>
<p><b>手机壳内外的分工</b>：手机壳内＝最终界面呈现内容；手机壳外的「关键元素 / 用户可执行操作 / 操作后去向 / 规则」＝给开发看的实现说明，不绘制到界面上。</p>
<p>配套文档：《LingLing 需求描述文档》。两份交付物中的阈值、文案、字段、优先级规则一一对应，需求文档全 16 章无未定项。</p>
</footer>
</div>
</body>
</html>''')
print("规则速查 + 页脚完成")

with open(OUT, "w", encoding="utf-8") as f:
    f.write("".join(P))
print(f"\n输出: {OUT}")
print(f"大小: {os.path.getsize(OUT)/1024:.0f} KB")
