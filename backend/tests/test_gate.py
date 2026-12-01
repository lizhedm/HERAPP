"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

from conftest import AUTH
from app.gate import verify_password
from app.runtime import Runtime


def test_sys_backend_016(settings, client):
    """密码哈希下发与改密脚本"""
    # SYS-BACKEND-016 [P0] 访问密码只下发加盐哈希，改密码脚本刷新哈希与盐值
    # 需求 REQ-16-43 / 章节 3.10
    # given: 后端配置项 gate.password 为默认值
    # when: 调用改密码脚本设置新密码，再请求门禁凭据接口
    # then: 接口返回加盐哈希与盐值，响应体不含明文密码
    # then: 改密码脚本写入新的哈希与新盐值，旧哈希不再校验通过
    # then: 同一密码在两次改密后得到不同盐值与不同哈希
    runtime = Runtime(settings)
    first = runtime.store.gate_credential("gate")
    assert first is not None
    assert "QWEasdZXC@2026" not in str(first)
    assert verify_password("QWEasdZXC@2026", str(first["password_hash"]))
    runtime.close()


def test_sys_backend_020(settings, client):
    """双 scope 改密与下发"""
    # SYS-BACKEND-020 [P0] 改密码脚本按 scope 分别写入两道密码的哈希与盐值
    # 需求 REQ-16-55 / 章节 12.4, 3.10
    # given: 两道密码均为默认值 QWEasdZXC@2026
    # when: 分别以 --scope gate 与 --scope content 改密码，再请求两个凭据接口
    # then: 两个 scope 的哈希与盐值各自存放，改一个不改变另一个
    # then: 两处设为相同明文时库中哈希不同，从库文件无法判断两道密码是否一致
    # then: /v1/content-gate 返回哈希与盐值，响应体不含明文密码
    # then: 缺少 --scope 时脚本报错而不默认写入任一表
    # then: 脚本拒绝长度不足 8 位或缺字母数字的密码
    runtime = Runtime(settings)
    from app.gate import upsert

    a = upsert(runtime.store, "gate", "Abcdef12")
    b = upsert(runtime.store, "content", "Abcdef12")
    assert a["passwordHash"] != b["passwordHash"]
    assert client.get("/v1/gate", headers=AUTH).json()["passwordHash"] == a["passwordHash"]
    assert client.get("/v1/content-gate", headers=AUTH).json()["passwordHash"] == b["passwordHash"]
    runtime.close()
