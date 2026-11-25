"""Bring up a one-shot server over SSH without exposing it beyond loopback."""
from pathlib import Path
import shlex
import subprocess
import time

import pytest

from traffic import run_client


def pytest_addoption(parser):
    parser.addoption("--rate", default="36M")
    parser.addoption("--run-id", default="normal")
    parser.addoption("--no-server", action="store_true")


@pytest.fixture
def iperf_server(request):
    if request.config.getoption("--no-server"):
        yield
        return
    tag = request.config.getoption("--run-id")
    evidence = Path("evidence")
    evidence.mkdir(exist_ok=True)
    command = [
        "ssh", "-F", "/dev/null", "-p", "22757", "-i", "keys/client",
        "-o", "IdentitiesOnly=yes", "-o", "BatchMode=yes", "-o", "ConnectTimeout=4",
        "-o", "StrictHostKeyChecking=yes", "-o", "UserKnownHostsFile=keys/known_hosts",
        "127.0.0.1", "run-iperf",
    ]
    (evidence / f"{tag}-server.cmd").write_text(shlex.join(command) + "\n")
    with (evidence / f"{tag}-server.log").open("w") as log:
        channel = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
        try:
            deadline = time.monotonic() + 5
            while "Server listening on 5267" not in Path(log.name).read_text():
                if channel.poll() is not None or time.monotonic() >= deadline:
                    pytest.fail(f"SSH fixture did not start iperf3; see {log.name}")
                time.sleep(0.05)
            yield
        finally:
            try:
                channel.wait(timeout=2)
            except subprocess.TimeoutExpired:
                channel.terminate()
                channel.wait(timeout=3)


@pytest.fixture
def iperf_client(iperf_server, request):
    settings = request.config
    return run_client(settings.getoption("--rate"), f"evidence/{settings.getoption('--run-id')}-client")
