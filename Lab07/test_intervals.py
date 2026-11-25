import json
import pytest

from intervals import Interval, decode, print_rows


@pytest.mark.parametrize("transferred,bitrate,rejects", [
    (2 * 1024**2, 25_000_000, ["transfer <= 2 MiB"]),
    (2 * 1024**2 + 1, 20_000_000, ["bitrate <= 20 Mbit/s"]),
    (2 * 1024**2 + 1, 20_000_001, []),
])
def test_strict_limits(transferred, bitrate, rejects):
    assert Interval(0, 1, transferred, bitrate).rejects() == rejects


def test_connection_and_every_interval(iperf_client):
    assert iperf_client.returncode == 0, json.loads(iperf_client.stdout).get("error", iperf_client.stderr)
    assert iperf_client.stderr == ""
    rows = decode(iperf_client.stdout)
    print_rows(rows)
    misses = [(row.start, row.rejects()) for row in rows if row.rejects()]
    assert not misses, f"intervals outside limits: {misses}"
