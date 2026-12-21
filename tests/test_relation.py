"""端到端：cli 的 relation 子命令。

先建一条反馈与一条用户故事，再把两者连起来；校验落盘形状、重复连接被拒、断了不删两头。
"""

from __future__ import annotations

import json
import re

RELATION_KEYS = {"id", "feedback_id", "story_id", "created_by", "updated_by", "created_at", "updated_at"}


def _created_id(stdout: str, pattern: str) -> str:
    """从 create 输出里取 ID。"""
    match = re.search(pattern, stdout.strip())
    assert match, f"create 输出不认识：{stdout!r}"
    return match.group(1)


def test_relation_create_get_list_delete(cli, provider, feedback_example, story_example) -> None:
    """连起来、查得到、重复被拒、断开后两头还在。"""
    fid = _created_id(
        cli("feedback", "create", "--content", feedback_example["content"]).stdout,
        r"^已创建反馈 ([0-9a-f-]+)$",
    )
    raw = json.dumps(story_example, ensure_ascii=False)
    sid = _created_id(
        cli("story", "create", "--json", raw).stdout,
        r"^已创建用户故事 ([0-9a-f-]+)$",
    )

    rid = _created_id(
        cli("relation", "create", "--feedback", fid, "--story", sid).stdout,
        r"^已建立关联 ([0-9a-f-]+)$",
    )

    record = json.loads((provider["data_dir"] / "relations" / f"{rid}.json").read_text(encoding="utf-8"))
    assert set(record) == RELATION_KEYS
    assert record["feedback_id"] == fid
    assert record["story_id"] == sid

    detail = cli("relation", "get", rid).stdout
    assert fid in detail
    assert sid in detail
    listing = cli("relation", "list").stdout
    assert rid in listing

    # 同一对只连一次。
    dup = cli("relation", "create", "--feedback", fid, "--story", sid, expect_ok=False)
    assert dup.returncode != 0
    assert "duplicate_relation" in dup.stderr

    # 两头都必须已建档。
    dangling = cli("relation", "create", "--feedback", "00000000000000000000000000000000", "--story", sid, expect_ok=False)
    assert dangling.returncode != 0
    assert "invalid_request" in dangling.stderr

    # 断开关联：关联没了，反馈与故事还在。
    cli("relation", "delete", rid)
    gone = cli("relation", "get", rid, expect_ok=False)
    assert "not_found" in gone.stderr
    assert fid in cli("feedback", "get", fid).stdout
    assert sid in cli("story", "get", sid).stdout
