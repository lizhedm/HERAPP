"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import hashlib
import io
from PIL import Image
from conftest import AUTH, runtime_of


def test_sys_f_015(client):
    """引用解除与无引用清理"""
    # SYS-F-015 [P1] 删除条目图片后解除引用，无引用图片由后端清理
    # 需求 REQ-16-51 / 章节 3.12
    # 屏幕 F2, F9
    # given: 某张图片被一个喜好条目引用
    # when: 用户删除该条目图片或重新选择另一张图片
    # then: 后端解除该条目与原图片的引用关系
    # then: 重新选择即替换，替换后旧图片解除引用
    # then: 图片不再被任何条目引用时由后端清理
    stream = io.BytesIO()
    Image.new("RGB", (20, 20), "red").save(stream, format="JPEG")
    response = client.post("/v1/images", files={"file": ("a.jpg", stream.getvalue(), "image/jpeg")}, data={"itemId": "item"}, headers=AUTH)
    assert response.status_code == 200
    image_id = response.json()["imageId"]
    runtime = runtime_of(client)
    assert runtime.store.image(image_id)["ref_count"] == 1
    assert client.delete(f"/v1/images/{image_id}/refs/item", headers=AUTH).json()["removed"]
    assert runtime.store.image(image_id)["ref_count"] == 0


def test_upload_key_and_browser_reference_removal(client):
    stream = io.BytesIO()
    Image.new("RGB", (20, 20), "red").save(stream, format="JPEG")
    jpeg = stream.getvalue()
    content_hash = hashlib.sha256(jpeg).hexdigest()
    data = {"idempotencyKey": f"item:{content_hash}"}
    first, second = [
        client.post("/v1/images", files={"file": ("a.jpg", jpeg, "image/jpeg")}, data=data, headers=AUTH)
        for _ in range(2)
    ]
    assert first.status_code == second.status_code == 200
    assert first.json() == second.json()
    image_id = first.json()["imageId"]
    assert runtime_of(client).store.image(image_id)["ref_count"] == 1
    ref = f"/v1/images/{image_id}/refs/item"
    assert client.options(ref, headers={
        "Origin": "http://localhost:8080",
        "Access-Control-Request-Method": "DELETE",
        "Access-Control-Request-Headers": "Authorization",
    }).status_code == 200
    assert client.delete(ref, headers=AUTH).json()["removed"]
    oversized = b"x" * (runtime_of(client).settings.image_max_bytes + 1)
    response = client.post("/v1/images", files={"file": ("a.jpg", oversized, "image/jpeg")}, headers=AUTH)
    assert response.status_code == 413
