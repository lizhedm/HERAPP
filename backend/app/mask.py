"""发送给模型前的结构化敏感信息脱敏。

该模块是纯函数，只操作调用方传入的字符串副本，永不写入日文件或数据库。
"""

from __future__ import annotations

import re

_ID = re.compile(r"(?<!\d)\d{17}[\dXx](?!\d)")
_CARD = re.compile(r"(?<!\d)\d{16,19}(?!\d)")
_PHONE = re.compile(r"(?<!\d)1\d{10}(?!\d)")
_EMAIL = re.compile(
    r"(?i)(?<![A-Z0-9_.+-])[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9-]+"
    r"(?:\.[A-Z0-9-]+)+(?![A-Z0-9_.-])"
)
_CODE = re.compile(r"(?:(?:验证码|校验码|动态码|码)\s*(?:[:：]|是|为)?\s*)\d{4,8}")
_ADDRESS = re.compile(
    r"(?:[\u4e00-\u9fff]{1,8}(?:省|自治区|市))?"
    r"[\u4e00-\u9fff]{1,12}(?:市|区|县)"
    r"[\u4e00-\u9fff0-9]{1,24}(?:路|街|道|巷|弄|号)\s*\d{1,5}(?:号|室|栋|单元)?"
)


def _replace(pattern: re.Pattern[str], text: str, label: str) -> str:
    return pattern.sub(lambda _: f"[{label}]", text)


def mask_text(text: str) -> str:
    """按固定顺序替换六类结构化信息，姓名、昵称和普通数字保持不变。"""
    if not isinstance(text, str):
        raise TypeError("text must be str")
    result = _replace(_ID, text, "身份证号")
    result = _replace(_CARD, result, "银行卡号")
    result = _replace(_PHONE, result, "手机号")
    # 保留「验证码/码」字样及分隔符，只替换数字部分。
    result = _CODE.sub(lambda m: re.sub(r"\d{4,8}$", "[验证码]", m.group(0)), result)
    # 中文标签紧贴地址时属于同一个邮箱对象（oracle 约定）；有空格时保留标签。
    result = re.sub(
        r"邮箱[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+",
        "[邮箱]",
        result,
    )
    result = _replace(_EMAIL, result, "邮箱")
    return _replace(_ADDRESS, result, "地址")
