"""跨 scope 端到端测试的公共夹具。

起本地 provider（Go 二进制），备好 cli（Rust 二进制）。
示例数据与契约字段都在本仓库内定义，不跨仓读规格——单一事实源只在仓库内成立。
"""

from __future__ import annotations

import os
import shutil
import socket
import subprocess
import time
import urllib.error
import urllib.request
from pathlib import Path

import pytest

OPT_ROOT = Path(__file__).resolve().parent.parent
PROVIDER_DIR = OPT_ROOT / "src" / "provider"
CLI_DIR = OPT_ROOT / "src" / "cli"
# tests/build/ 落在 .gitignore 的 build/ 规则里，构建产物不进版本库。
BUILD_DIR = OPT_ROOT / "tests" / "build"

# 本仓库内的事实源：反馈契约字段与两个示例，测试自带，不引用外部规格。
FEEDBACK_KEYS = {"id", "content", "created_by", "updated_by", "created_at", "updated_at"}

FEEDBACK_EXAMPLE = {
    "content": "在没有这个平台之前，我改动课程比较慢，也不知道要改成什么结构。",
}

# id 仅用于断言服务端会另生成；story 三次段与一条验收都齐，满足校验。
STORY_EXAMPLE = {
    "id": "00000000-0000-0000-0000-000000000001",
    "name": "sample-story",
    "label": "示例故事",
    "story": {
        "who": "课程负责人",
        "what": "在衔接关系未定时诊断新课的衔接断层",
        "why": "不必先想清衔接蓝图就能判断新课该补什么",
    },
    "criteria": [
        {"given": "课程云里已有两门课", "then": "报出至少一处衔接断层"},
    ],
}


@pytest.fixture(scope="session")
def feedback_example() -> dict:
    """反馈示例。"""
    return dict(FEEDBACK_EXAMPLE)


@pytest.fixture(scope="session")
def feedback_keys() -> set[str]:
    """反馈契约字段。"""
    return set(FEEDBACK_KEYS)


@pytest.fixture(scope="session")
def story_example() -> dict:
    """用户故事示例。"""
    return dict(STORY_EXAMPLE)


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
