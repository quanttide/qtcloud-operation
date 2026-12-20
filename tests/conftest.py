"""跨 scope 端到端测试的公共夹具。

起本地 provider（Go 二进制），备好 cli（Rust 二进制），规格示例与属性直接从
docs/specification 现取——测试不另存一份规格，避免第二处事实源。
"""

from __future__ import annotations

import json
import os
import re
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path

import pytest

# 本文件位于 apps/qtcloud-operation/tests/，仓库根里挂着 docs/specification 子模块。
OPT_ROOT = Path(__file__).resolve().parent.parent
REPO_ROOT = OPT_ROOT.parent.parent
SPEC_DIR = REPO_ROOT / "docs" / "specification"
PROVIDER_DIR = OPT_ROOT / "src" / "provider"
CLI_DIR = OPT_ROOT / "src" / "cli"
# tests/build/ 落在 .gitignore 的 build/ 规则里，构建产物不进版本库。
BUILD_DIR = OPT_ROOT / "tests" / "build"


def _read_spec(relative: str) -> str:
    """读规格文档；子模块没检出时跳过测试而不是报失败。"""
    path = SPEC_DIR / relative
    if not path.is_file():
        pytest.skip(f"规格文档缺失（docs/specification 子模块未检出？）：{path}")
    return path.read_text(encoding="utf-8")


def _read_spec_first(*candidates: str) -> str:
    """按候选路径读规格。规格重构期间文件位置会变，新路径优先、旧路径兜底。"""
    for relative in candidates:
        path = SPEC_DIR / relative
        if path.is_file():
            return path.read_text(encoding="utf-8")
    pytest.skip(f"规格文档缺失（候选：{', '.join(candidates)}）")


def _json_example(text: str) -> dict:
    """取文档里第一个 ```json 代码块。"""
    match = re.search(r"```json\n(.*?)\n```", text, re.DOTALL)
    if match is None:
        raise AssertionError("规格文档里没有 json 示例块")
    return json.loads(match.group(1))


def _attribute_keys(text: str) -> set[str]:
    """取「## 属性」一节列出的键名。"""
    section = re.search(r"^## 属性\s*\n(.*?)(?:\n## |\Z)", text, re.DOTALL | re.MULTILINE)
    if section is None:
        raise AssertionError("规格文档里没有「## 属性」一节")
    return set(re.findall(r"^- `([^`]+)` —", section.group(1), re.MULTILINE))


@pytest.fixture(scope="session")
def spec_feedback() -> dict:
    """规格里的反馈示例（重构中可能落在 users/ 或 feedbacks/）。"""
    return _json_example(_read_spec_first("users/feedback.md", "feedbacks/index.md"))


@pytest.fixture(scope="session")
def spec_feedback_keys() -> set[str]:
    """规格为反馈列出的属性键。"""
    return _attribute_keys(_read_spec_first("users/feedback.md", "feedbacks/index.md"))


@pytest.fixture(scope="session")
def spec_story() -> dict:
    """规格里的用户故事示例（重构中可能落在 users/ 或 stories/）。"""
    return _json_example(_read_spec_first("users/story.md", "stories/index.md"))


@pytest.fixture(scope="session")
def provider_binary() -> Path:
    """构建 provider 服务端二进制。"""
    if shutil.which("go") is None:
        pytest.skip("找不到 go，跳过端到端测试")
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    out = BUILD_DIR / "provider-server"
    subprocess.run(
        ["go", "build", "-o", str(out), "./cmd/server"],
        cwd=PROVIDER_DIR,
        check=True,
        timeout=600,
    )
    return out


@pytest.fixture(scope="session")
def cli_binary() -> Path:
    """构建 cli 二进制。"""
    if shutil.which("cargo") is None:
        pytest.skip("找不到 cargo，跳过端到端测试")
    subprocess.run(["cargo", "build", "--quiet"], cwd=CLI_DIR, check=True, timeout=600)
    binary = CLI_DIR / "target" / "debug" / "qtcloud-operation"
    if not binary.is_file():
        raise AssertionError(f"cli 构建产物不存在：{binary}")
    return binary


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def _wait_healthz(base_url: str, proc: subprocess.Popen, log_path: Path) -> None:
    """等 provider 起来；进程提前退出就把日志尾部带进失败信息。"""
    for _ in range(100):
        if proc.poll() is not None:
            pytest.fail(f"provider 启动即退出：\n{log_path.read_text(encoding='utf-8')}")
        try:
            with urllib.request.urlopen(f"{base_url}/healthz", timeout=1) as resp:
                if resp.status == 200:
                    return
        except urllib.error.URLError:
            pass
        time.sleep(0.1)
    proc.terminate()
    pytest.fail(f"provider 5 秒内没起来：\n{log_path.read_text(encoding='utf-8')}")


@pytest.fixture
def provider(provider_binary: Path, tmp_path: Path) -> dict:
    """起一个关闭账号系统、数据落临时目录的 provider。每个用例一条独立的。"""
    data_dir = tmp_path / "data"
    log_path = tmp_path / "server.log"
    port = _free_port()
    base_url = f"http://127.0.0.1:{port}"
    env = {
        **os.environ,
        "QTCLOUD_OPERATION_AUTH": "off",
        "QTCLOUD_OPERATION_DATA_DIR": str(data_dir),
        "LISTEN_ADDR": f"127.0.0.1:{port}",
    }
    with log_path.open("w", encoding="utf-8") as log:
        proc = subprocess.Popen(
            [str(provider_binary)],
            env=env,
            stdout=log,
            stderr=subprocess.STDOUT,
            text=True,
        )
        try:
            _wait_healthz(base_url, proc, log_path)
        except BaseException:
            proc.terminate()
            proc.wait(timeout=10)
            raise
        yield {"base_url": base_url, "data_dir": data_dir}
        proc.terminate()
        try:
            proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proc.kill()


@pytest.fixture
def cli(cli_binary: Path, provider: dict):
    """跑一条 cli 命令，默认要求成功；失败信息带上 stderr。"""

    def run(*args: str, expect_ok: bool = True) -> subprocess.CompletedProcess:
        cp = subprocess.run(
            [str(cli_binary), "--base-url", provider["base_url"], *args],
            capture_output=True,
            text=True,
            timeout=30,
        )
        if expect_ok and cp.returncode != 0:
            pytest.fail(f"cli 执行失败：{' '.join(args)}\nstdout: {cp.stdout}\nstderr: {cp.stderr}")
        return cp

    return run
