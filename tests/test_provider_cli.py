"""端到端：cli 访问 provider。

链路是 provider 起在临时目录（关闭账号系统）→ cli 走 create / get / update / list / delete。
规格示例与属性列表由 conftest 从 docs/specification 现取，测试里不复制一份。
"""

from __future__ import annotations

import json
import re

# 规格要求带时区偏移的 ISO 8601；provider 固定东八区。
STAMP = re.compile(r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\+08:00")


def _created_id(stdout: str) -> str:
    """从 create 输出里取反馈 ID。"""
    match = re.search(r"^已创建反馈 ([0-9a-f]+)$", stdout.strip())
    assert match, f"create 输出不认识：{stdout!r}"
    return match.group(1)


def _record(provider: dict, fid: str) -> dict:
    """读 provider 落盘的记录。"""
    path = provider["data_dir"] / "feedbacks" / f"{fid}.json"
    return json.loads(path.read_text(encoding="utf-8"))


def test_list_is_empty_before_writing(cli) -> None:
    """新起的 provider 里没有反馈。"""
    assert cli("feedback", "list").stdout.strip() == "暂无反馈"


def test_create_get_list_with_spec_example(cli, provider, spec_feedback, spec_feedback_keys) -> None:
    """拿规格示例写一条反馈，校验落盘形状与 cli 展示。"""
    content = spec_feedback["content"]

    fid = _created_id(cli("feedback", "create", "--content", content).stdout)

    record = _record(provider, fid)
    # 记录形状与规格属性一一对应。
    assert set(record) == spec_feedback_keys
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


def test_update_keeps_created_and_delete(cli, provider, spec_feedback) -> None:
    """更新只刷更新面；删除后取不到。"""
    fid = _created_id(cli("feedback", "create", "--content", spec_feedback["content"]).stdout)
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
