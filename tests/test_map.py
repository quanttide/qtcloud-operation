"""端到端：cli 的 map 子命令对齐 provider `/maps` 用户故事地图。

先建一条故事，再用 CLI 建地图（旅程与落点）、列表/详情、更新、删除；校验落盘与非法形状被拒。
"""

from __future__ import annotations

import json
import re

MAP_KEYS = {
    "id",
    "journeys",
    "placements",
    "business",
    "product",
    "created_by",
    "updated_by",
    "created_at",
    "updated_at",
}

JOURNEY_1 = "b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e"
JOURNEY_2 = "c4d2e3f5-6a7b-4c8d-9e0f-1a2b3c4d5e6f"
JOURNEY_3 = "d5e3f4a6-7b8c-4d9e-8f0a-2b3c4d5e6f70"
UUID_RE = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


def _created_id(stdout: str, pattern: str) -> str:
    """从 create 输出里取 ID。"""
    match = re.search(pattern, stdout.strip())
    assert match, f"create 输出不认识：{stdout!r}"
    return match.group(1)


def _story_id(cli) -> str:
    """建一条故事作为地图落点。"""
    story = {
        "name": "sample-story",
        "label": "示例故事",
        "story": {
            "who": "课程负责人",
            "what": "在衔接关系未定时诊断新课的衔接断层",
            "why": "不必先想清衔接蓝图就能判断新课该补什么",
        },
        "criteria": [{"given": "课程云里已有两门课", "then": "报出至少一处衔接断层"}],
    }
    out = cli("story", "create", "--json", json.dumps(story, ensure_ascii=False)).stdout
    return _created_id(out, r"^已创建用户故事 ([0-9a-f-]+)$")


def _map_payload(story_id: str) -> dict:
    return {
        "journeys": [
            {"id": JOURNEY_1, "label": "收录反馈", "parent": None},
            {"id": JOURNEY_2, "label": "整理故事", "parent": None},
            {"id": JOURNEY_3, "label": "配对反馈", "parent": JOURNEY_2},
        ],
        "placements": [
            {"story_id": story_id, "journey_id": JOURNEY_1},
        ],
    }


def test_map_create_get_list_update_delete(cli, provider) -> None:
    """建地图、回读顺序、更新与删除，非法形状被拒。"""
    assert cli("map", "list").stdout.strip() == "暂无用户故事地图"
    sid = _story_id(cli)

    payload = _map_payload(sid)
    out = cli(
        "map",
        "create",
        "--json",
        json.dumps(payload, ensure_ascii=False),
        "--business",
        "qtcloud",
        "--product",
        "qtcloud-course",
    ).stdout
    rid = _created_id(out, r"^已创建用户故事地图 ([0-9a-f-]+)$")
    assert UUID_RE.match(rid), f"地图 id 不是 UUID：{rid}"

    record = json.loads((provider["data_dir"] / "maps" / f"{rid}.json").read_text(encoding="utf-8"))
    assert set(record) == MAP_KEYS
    assert record["journeys"] == payload["journeys"]
    assert record["placements"] == payload["placements"]
    assert record["business"] == "qtcloud"
    assert record["product"] == "qtcloud-course"

    listing = cli("map", "list").stdout
    assert listing.splitlines()[0] == "ID\tbusiness\tproduct\tjourneys\tplacements"
    assert rid in listing
    assert "qtcloud\tqtcloud-course\t3\t1" in listing

    detail = json.loads(cli("map", "get", rid).stdout)
    assert detail["id"] == rid
    assert detail["journeys"] == payload["journeys"]
    assert detail["placements"] == payload["placements"]

    # 更新：替换 journeys/placements 与范围标记，id 与建档时间保留。
    updated_payload = {
        "journeys": payload["journeys"],
        "placements": [
            {"story_id": sid, "journey_id": JOURNEY_3},
        ],
    }
    updated_out = cli(
        "map",
        "update",
        rid,
        "--json",
        json.dumps(updated_payload, ensure_ascii=False),
        "--business",
        "qtcloud",
        "--product",
        "qtcloud-course",
    ).stdout
    assert updated_out.strip() == f"已更新用户故事地图 {rid}"
    after = json.loads((provider["data_dir"] / "maps" / f"{rid}.json").read_text(encoding="utf-8"))
    assert after["placements"] == updated_payload["placements"]
    assert after["id"] == rid
    assert after["created_at"] == record["created_at"]

    # 非法形状：同一旅程位置 id 重复被拒。
    bad = _map_payload(sid)
    bad["journeys"][1]["id"] = bad["journeys"][0]["id"]
    rejected = cli(
        "map",
        "create",
        "--json",
        json.dumps(bad, ensure_ascii=False),
        "--business",
        "qtcloud",
        "--product",
        "qtcloud-operation",
        expect_ok=False,
    )
    assert rejected.returncode != 0
    assert "invalid_request" in rejected.stderr

    # 删除后取不到。
    assert cli("map", "delete", rid).stdout.strip() == f"已删除用户故事地图 {rid}"
    gone = cli("map", "get", rid, expect_ok=False)
    assert gone.returncode != 0
    assert "not_found" in gone.stderr


def test_map_scope_required_and_unique(cli, provider) -> None:
    """一范围一图：缺业务或产品就地拒收，同范围第二张由 provider 拒收。"""
    sid = _story_id(cli)
    payload = json.dumps(_map_payload(sid), ensure_ascii=False)

    # 缺范围：cli 先拦，请求不出门，也不落盘。
    for flags in ([], ["--business", "qtcloud"], ["--product", "qtcloud-operation"]):
        missing = cli("map", "create", "--json", payload, *flags, expect_ok=False)
        assert missing.returncode != 0
        assert "一范围一图" in missing.stderr
    maps_dir = provider["data_dir"] / "maps"
    assert not maps_dir.exists() or not any(maps_dir.iterdir())

    first = cli(
        "map",
        "create",
        "--json",
        payload,
        "--business",
        "qtcloud",
        "--product",
        "qtcloud-operation",
    ).stdout
    rid = _created_id(first, r"^已创建用户故事地图 ([0-9a-f-]+)$")

    # 同范围第二张：provider 409 duplicate_map。
    again = cli(
        "map",
        "create",
        "--json",
        payload,
        "--business",
        "qtcloud",
        "--product",
        "qtcloud-operation",
        expect_ok=False,
    )
    assert again.returncode != 0
    assert "duplicate_map" in again.stderr

    # 换产品、换业务各能建一张。
    for business, product in (("qtcloud", "qtcloud-course"), ("qtclass", "qtcloud-operation")):
        other = cli(
            "map",
            "create",
            "--json",
            payload,
            "--business",
            business,
            "--product",
            product,
        ).stdout
        assert _created_id(other, r"^已创建用户故事地图 ([0-9a-f-]+)$") != rid
