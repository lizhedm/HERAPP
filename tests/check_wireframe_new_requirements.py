#!/usr/bin/env python3
"""Check the V1.1 wireframe examples against the latest detail and trend requirements."""

from pathlib import Path
import re


html = (Path(__file__).resolve().parents[1] / "低保真线框图-LingLing-V1.1.html").read_text()


def screen(sid):
    match = re.search(
        rf'<span class="sid">{sid}</span>(.*?)(?=<div class="screen">|<div class="group"|\Z)',
        html,
        re.S,
    )
    assert match, f"missing {sid}"
    return match.group(1)


assert '对话流' in screen('D1') and '折叠' in screen('D1')
assert '备注' in screen('D1') and '备注' in screen('D7a')
assert '你的朋友圈很有趣，大家都在认真记录生活' in screen('D1a')
assert '也想和你一起去走走' in screen('D1a')
assert '超过 40 个码点' not in screen('D1a')
assert '备注正文' in screen('D9')
assert '年／月快速选择' in screen('G9')
assert '读数区' in screen('E1')
assert '天气图标' in screen('E2')
assert '天气图标' in screen('H2')
for sid, title in [('B1', '时间墙'), ('E1', '趋势'), ('E2', '趋势'), ('F1', '喜好与礼物'), ('G1', '回忆'), ('G6', '回忆'), ('H1', '设置')]:
    assert f'<div class="ttl"><span>{title}</span>' in screen(sid), sid
sort_phone = screen('B6').split('<div class="meta">', 1)[0]
assert 'aria-label="切换为正序"' in sort_phone
assert '正序</span>' not in sort_phone and '倒序</span>' not in sort_phone
print('新增需求线框检查通过')
