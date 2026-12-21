"""端到端：cli 的 rule 子命令对齐 provider `/rules`。

provider 启动时播种 feedback／story／relation／map 四类默认规则；这里验证列表与过滤、详情、
增改删、默认 severity 与重复 key 被拒。
"""

from __future__ import annotations

import json
import re

RULE_KEYS = {
    "id",
    "target",
    "key",
    "title",
    "question",
    "severity",
    "created_by",
    "updated_by",
    "created_at",
    "updated_at",
}


def _created_id(stdout: str) -> str:
    """从 create 输出里取规则 ID。"""
    match = re.search(r"^已创建规则 ([0-9a-f-]+)$", stdout.strip())
    assert match, f"rule create 输出不认识：{stdout!r}"
    return match.group(1)


def _record(provider: dict, rid: str) -> dict:
    """读 provider 落盘的规则记录。"""
    path = provider["data_dir"] / "rules" / f"{rid}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def test_default_rules_list_get_and_filter(cli, provider) -> None:
    """默认规则可按 target 过滤，详情能读到问题与力度。"""
    listing = cli("rule", "list").stdout
    assert listing.splitlines()[0] == "ID\ttarget\tkey\tseverity\ttitle"
    assert "feedback.judgement" in listing
    assert "story.three-parts" in listing
    assert "relation.support" in listing
    assert "map.journey-axis" in listing
    assert "map.label-shape" in listing

    filtered = cli("rule", "list", "--target", "feedback").stdout
    assert "feedback.judgement" in filtered
    assert "story.three-parts" not in filtered
    row = next(line for line in filtered.splitlines() if "\tfeedback.judgement\t" in line)
    first_id = row.split("\t")[0]

    detail = cli("rule", "get", first_id).stdout
    assert first_id in detail
    assert "target：feedback" in detail
    assert "key：feedback.judgement" in detail
    assert "title：只收判断" in detail
    assert "question：" in detail
    assert "severity：hard" in detail

    bad = cli("rule", "list", "--target", "unknown", expect_ok=False)
    assert bad.returncode != 0
    assert "invalid_request" in bad.stderr

    map_rules = cli("rule", "list", "--target", "map").stdout
    assert "map.journey-axis" in map_rules
    assert "feedback.judgement" not in map_rules


def test_rule_create_update_delete(cli, provider) -> None:
    """新建缺省 hard，更新整条替换，删除后取不到。"""
    rid = _created_id(
        cli(
            "rule",
            "create",
            "--target",
            "feedback",
            "--key",
            "feedback.test",
            "--title",
            "测试规则",
            "--question",
            "这条规则成立吗？",
        ).stdout
    )

    record = _record(provider, rid)
    assert set(record) == RULE_KEYS
    assert record["target"] == "feedback"
    assert record["key"] == "feedback.test"
    assert record["title"] == "测试规则"
    assert record["question"] == "这条规则成立吗？"
    assert record["severity"] == "hard"

    cli(
        "rule",
        "update",
        rid,
        "--target",
        "feedback",
        "--key",
        "feedback.test",
        "--title",
        "改过的规则",
        "--question",
        "改过的问题",
        "--severity",
        "soft",
    )
    after = _record(provider, rid)
    assert after["title"] == "改过的规则"
    assert after["question"] == "改过的问题"
    assert after["severity"] == "soft"
    assert after["created_at"] == record["created_at"]
    assert after["updated_at"] >= record["updated_at"]

    detail = cli("rule", "get", rid).stdout
    assert "改过的规则" in detail
    assert "severity：soft" in detail

    cli("rule", "delete", rid)
    gone = cli("rule", "get", rid, expect_ok=False)
    assert gone.returncode != 0
    assert "not_found" in gone.stderr


def test_duplicate_key_rejected(cli) -> None:
    """已有 key 不允许重复建档。"""
    dup = cli(
        "rule",
        "create",
        "--target",
        "feedback",
        "--key",
        "feedback.judgement",
        "--title",
        "重复规则",
        "--question",
        "重复的问题",
        expect_ok=False,
    )
    assert dup.returncode != 0
    assert "duplicate_rule" in dup.stderr
