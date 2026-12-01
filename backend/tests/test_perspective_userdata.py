from conftest import AUTH, runtime_of

import pytest

from app.gate import upsert, validate_password


def test_ta_gate_accepts_new_code_and_rejects_old_code():
    validate_password("960928", scope="gate_ta")
    with pytest.raises(ValueError):
        validate_password("920928", scope="gate_ta")


def test_gate_sessions_isolate_preferences_but_share_day_edits(client):
    runtime = runtime_of(client)
    upsert(runtime.store, "gate", "920921")
    upsert(runtime.store, "gate_ta", "960928")

    def session(password):
        response = client.post("/v1/gate/session", headers=AUTH, json={"password": password})
        assert response.status_code == 200
        return response.json()

    mine = session("920921")
    theirs = session("960928")
    assert mine["perspective"] == "me"
    assert theirs["perspective"] == "ta"
    assert client.post("/v1/gate/session", headers=AUTH, json={"password": "920928"}).status_code == 401
    assert client.post("/v1/gate/session", headers=AUTH, json={"password": "invalid"}).status_code == 401

    def headers(value):
        return {**AUTH, "X-Gate-Session": value["sessionToken"]}

    def write(entity, key, name, who):
        return client.post("/v1/userdata", headers=headers(who), json=[{
            "entity": entity, "entityKey": key, "payload": {"name": name}, "updatedAt": 1,
        }])

    assert write("PREFERENCE_ITEM", "one", "我的喜好", mine).status_code == 200
    assert write("PREFERENCE_ITEM", "one", "TA的喜好", theirs).status_code == 200
    assert write("GIFT_ITEM", "gift", "我的礼物", mine).status_code == 200
    assert write("GIFT_ITEM", "gift", "TA的礼物", theirs).status_code == 200
    assert write("DAY_CARD_USER_DATA", "2026-11-02", "共享记录", mine).status_code == 200

    me_records = client.get("/v1/userdata", headers=headers(mine)).json()["records"]
    ta_records = client.get("/v1/userdata", headers=headers(theirs)).json()["records"]
    assert {r["payload"]["name"] for r in me_records} == {"我的喜好", "我的礼物", "共享记录"}
    assert {r["payload"]["name"] for r in ta_records} == {"TA的喜好", "TA的礼物", "共享记录"}
    assert client.get("/v1/userdata", headers={**AUTH, "X-Gate-Session": "bad"}).status_code == 401
