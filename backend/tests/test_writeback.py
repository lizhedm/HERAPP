"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

from pathlib import Path
from typing import Any

from conftest import AUTH, make_settings
from fastapi.testclient import TestClient

from app.main import create_app
from app.userdata.arbiter import Stored, Verdict, decide

KEY = "2026-11-13"
OLDER = {
    "entity": "DAY_CARD_USER_DATA",
    "entityKey": KEY,
    "payload": {"summary": "手机上写的总结", "favorite": False},
    "updatedAt": 1_763_000_000_000,
}
NEWER = {
    "entity": "DAY_CARD_USER_DATA",
    "entityKey": KEY,
    "payload": {"summary": "电脑上改过的总结", "favorite": True},
    "updatedAt": 1_763_000_060_000,
}


def _write(client: TestClient, change: dict[str, Any]) -> dict[str, Any]:
    response = client.post("/v1/userdata", json=[change], headers=AUTH)
    assert response.status_code == 200
    result: dict[str, Any] = response.json()["results"][0]
    return result


def _pull(client: TestClient, since: int) -> dict[str, Any]:
    response = client.get("/v1/userdata", params={"since": since}, headers=AUTH)
    assert response.status_code == 200
    page: dict[str, Any] = response.json()
    return page


def test_sys_backend_015(tmp_path: Path) -> None:
    """多端编辑按更新时刻取较新"""
    # SYS-BACKEND-015 [P0] 同一条记录被多端编辑时后端按更新时刻保留较新者
    # 需求 REQ-16-50 / 章节 3.11
    # given: 两个客户端对同一条记录分别提交编辑，更新时刻一前一后
    # when: 后端按到达顺序与逆序各处理一遍
    # then: 两种到达顺序下后端均保留更新时刻较新的版本
    # then: 较旧的提交被判定为过期，不覆盖较新版本
    # then: 任一端的编辑在其他端下一次同步后可见
    for order, arrivals in (("forward", (OLDER, NEWER)), ("reverse", (NEWER, OLDER))):
        settings = make_settings(tmp_path / order)
        with TestClient(create_app(settings)) as client:
            # 另一端此前已同步到的水位。
            other_watermark = _pull(client, 0)["watermark"]
            first, second = (_write(client, change) for change in arrivals)

            if order == "forward":
                assert first["verdict"] == "ACCEPTED"
                assert second["verdict"] == "ACCEPTED"
            else:
                assert first["verdict"] == "ACCEPTED"
                assert second["verdict"] == "STALE"
                # 过期判定附带后端保存的较新版本，客户端据此覆盖本地。
                assert second["record"]["payload"] == NEWER["payload"]
                assert second["record"]["updatedAt"] == NEWER["updatedAt"]

            page = _pull(client, 0)
            assert len(page["records"]) == 1
            kept = page["records"][0]
            assert kept["payload"] == NEWER["payload"]
            assert kept["updatedAt"] == NEWER["updatedAt"]

            # 另一端按上次水位增量拉取即可看到较新版本，之后再拉没有新内容。
            delta = _pull(client, other_watermark)
            assert [r["payload"] for r in delta["records"]] == [NEWER["payload"]]
            assert _pull(client, delta["watermark"])["records"] == []

            # 回写队列重试同一提交是幂等的：判为 ACCEPTED，不改写、不推进水位。
            retry = _write(client, NEWER)
            assert retry["verdict"] == "ACCEPTED"
            assert retry["record"]["seq"] == kept["seq"]
            assert _pull(client, delta["watermark"])["records"] == []

    # 裁决规则本身与到达顺序无关：穷举两条提交的先后与时刻关系。
    a, b = ('{"v":"a"}', 1), ('{"v":"b"}', 2)
    for first_write, second_write in ((a, b), (b, a)):
        verdict, written = decide(None, *first_write)
        assert (verdict, written) == (Verdict.ACCEPTED, True)
        stored = Stored(*first_write)
        verdict, written = decide(stored, *second_write)
        winner = max(first_write, second_write, key=lambda w: w[1])
        assert written == (second_write is winner)
        assert verdict == (Verdict.ACCEPTED if written else Verdict.STALE)
    # 同一时刻不同内容：保留已写入的一份，后到者判为过期，结果确定。
    assert decide(Stored('{"v":"a"}', 5), '{"v":"b"}', 5) == (Verdict.STALE, False)
