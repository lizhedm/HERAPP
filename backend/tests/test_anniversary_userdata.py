from conftest import AUTH, runtime_of

from app.gate import upsert


def test_anniversary_is_one_shared_record_across_gate_sessions(client):
    runtime = runtime_of(client)
    upsert(runtime.store, "gate", "920921")
    upsert(runtime.store, "gate_ta", "960928")

    def headers(password):
        response = client.post("/v1/gate/session", headers=AUTH, json={"password": password})
        assert response.status_code == 200
        return {**AUTH, "X-Gate-Session": response.json()["sessionToken"]}

    mine = headers("920921")
    theirs = headers("960928")

    def write(header, name, stamp, deleted=False):
        response = client.post("/v1/userdata", headers=header, json=[{
            "entity": "ANNIVERSARY",
            "entityKey": "shared-id",
            "payload": {"name": name, "targetDate": "2026-12-25", "deleted": deleted},
            "updatedAt": stamp,
        }])
        assert response.status_code == 200
        assert response.json()["results"][0]["verdict"] == "ACCEPTED"

    write(mine, "第一次见面", 1)
    assert client.get("/v1/userdata", headers=theirs).json()["records"][0]["payload"]["name"] == "第一次见面"

    write(theirs, "相识纪念日", 2)
    records = client.get("/v1/userdata", headers=mine).json()["records"]
    assert [(record["entity"], record["entityKey"], record["payload"]["name"])
            for record in records] == [("ANNIVERSARY", "shared-id", "相识纪念日")]

    write(mine, "相识纪念日", 3, deleted=True)
    assert client.get("/v1/userdata", headers=theirs).json()["records"][0]["payload"]["deleted"] is True
    assert [(record.entity, record.entity_key) for record in runtime.store.user_records_since(0)] == [
        ("ANNIVERSARY", "shared-id")
    ]
