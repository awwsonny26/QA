"""Launch iperf3 and retain the full client output before asserting conditions."""
from pathlib import Path
import subprocess

SERVER = "127.0.0.1"
PORT = 5267
DURATION = 3


def run_client(rate, stem):
    path = Path(stem)
    path.parent.mkdir(parents=True, exist_ok=True)
    command = ["iperf3", "-c", SERVER, "-p", str(PORT), "-t", str(DURATION), "-i", "1", "-J", "-b", rate]
    process = subprocess.run(command, capture_output=True, text=True, timeout=DURATION + 5)
    path.with_suffix(".json").write_text(process.stdout)
    path.with_suffix(".stderr").write_text(process.stderr)
    path.with_suffix(".status").write_text(f"{process.returncode}\n")
    path.with_suffix(".cmd").write_text(" ".join(command) + "\n")
    return process
