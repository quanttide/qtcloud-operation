"""端到端：cli 访问 provider。

链路是 provider 起在临时目录（关闭账号系统）→ cli 走 create / get / update / list / delete。
示例与契约字段由 conftest 在本仓库内定义，不跨仓读规格。
"""

from __future__ import annotations

import json
import re

# 审计时间用带时区偏移的 ISO 8601；provider 固定东八区。
STAMP = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\+08:00")

# 规格里的记录 id 一律 UUID：core 的 NewID 生成 v4，存量 hex 只在老数据里。
UUID_PATTERN = re.compile(r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$")


def _created_id(stdout: str) -> str:
    """从 create 输出里取反馈 ID。"""
    match = re.search(r"^已创建反馈 ([0-9a-f-]+)$", stdout.strip())
    assert match, f"create 输出不认识：{stdout!r}"
    return match.group(1)


def _record(provider: dict, fid: str) -> dict:
    """读 provider 落盘的记录。"""
    path = provider["data_dir"] / "feedbacks" / f"{fid}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def _story_record(provider: dict, sid: str) -> dict:
    """读 provider 落盘的用户故事。"""
    path = provider["data_dir"] / "stories" / f"{sid}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def test_list_is_empty_before_writing(cli) -> None:
    """新起的 provider 里没有反馈。"""
    assert cli("feedback", "list").stdout.strip() == "暂无反馈"


def test_create_get_list_with_example(cli, provider, feedback_example, feedback_keys) -> None:
    """拿示例写一条反馈，校验落盘形状与 cli 展示。"""
    content = feedback_example["content"]

    fid = _created_id(cli("feedback", "create", "--content", content).stdout)
    assert UUID_PATTERN.match(fid), f"反馈 id 不是 UUID：{fid}"

    record = _record(provider, fid)
    # 记录形状与契约字段一一对应。
    assert set(record) == feedback_keys
    assert record["content"] == content
    assert STAMP.fullmatch(record["created_at"]), record["created_at"]
    assert record["created_at"] == record["updated_at"]
    # 关闭账号系统时不伪造建档人。
    assert record["created_by"] == ""
    assert record["updated_by"] == ""

    detail = cli("feedback", "get", fid).stdout
    assert fid in detail
    assert content in detail
    assert "建档 " in detail
    assert "更新 " in detail

    listing = cli("feedback", "list").stdout
    assert fid in listing


def test_update_keeps_created_and_delete(cli, provider, feedback_example) -> None:
    """更新只刷更新面；删除后取不到。"""
    fid = _created_id(cli("feedback", "create", "--content", feedback_example["content"]).stdout)
    before = _record(provider, fid)

    cli("feedback", "update", fid, "--content", "改过的原话")
    after = _record(provider, fid)

    assert after["content"] == "改过的原话"
    assert after["created_at"] == before["created_at"]
    # 同一格式下 ISO 8601 字符串可直接比较先后。
    assert after["updated_at"] >= before["updated_at"]

    detail = cli("feedback", "get", fid).stdout
    assert "改过的原话" in detail

    cli("feedback", "delete", fid)
    gone = cli("feedback", "get", fid, expect_ok=False)
    assert gone.returncode != 0
    # provider 的错误口径是一层扁平码，不是自然语言文案。
    assert "not_found" in gone.stderr


def test_story_create_get_list_with_example(cli, provider, story_example) -> None:
    """拿示例故事 JSON 建一条，校验落盘形状与 cli 展示。"""
    raw = json.dumps(story_example, ensure_ascii=False)
    out = cli("story", "create", "--json", raw).stdout
    match = re.search(r"^已创建用户故事 ([0-9a-f-]+)$", out.strip())
    assert match, f"story create 输出不认识：{out!r}"
    sid = match.group(1)
    assert UUID_PATTERN.match(sid), f"故事 id 不是 UUID：{sid}"

    record = _story_record(provider, sid)
    assert record["name"] == story_example["name"]
    assert record["label"] == story_example["label"]
    assert record["story"] == story_example["story"]
    assert record["criteria"] == story_example["criteria"]
    assert STAMP.fullmatch(record["created_at"]), record["created_at"]
    # 关闭账号系统时不伪造建档人；id 由服务端生成，不沿用示例里的。
    assert record["created_by"] == ""
    assert sid != story_example["id"]

    detail = cli("story", "get", sid).stdout
    assert sid in detail
    assert story_example["label"] in detail

    listing = cli("story", "list").stdout
    assert sid in listing
