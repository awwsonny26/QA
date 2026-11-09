"""Export interval Mbps and verify that measured traffic matches the planned modes."""
import csv
import json
from pathlib import Path

evidence = Path("evidence")
with (evidence / "rates.tsv").open("w") as stream:
    rows = csv.writer(stream, delimiter="\t")
    rows.writerow(["Mode", "Receiver_Mbps", "Retransmits", "Jitter_ms", "Lost", "Datagrams"])
    for mode in ("steady", "large", "small"):
        result = json.loads((evidence / f"{mode}-client.json").read_text())
        assert "error" not in result, result.get("error")
        end = result["end"]
        received = end["sum_received"]
        sent = end["sum_sent"]
        stats = [mode, f"{received['bits_per_second'] / 1e6:.3f}"]
        if mode == "steady":
            assert len(result["intervals"]) >= 30
            stats += [sent["retransmits"], "", "", ""]
            with (evidence / "tcp-intervals.tsv").open("w") as points:
                for interval in result["intervals"]:
                    sample = interval["sum"]
                    points.write(f"{sample['end']:.3f}\t{sample['bits_per_second'] / 1e6:.4f}\n")
        else:
            assert result["start"]["test_start"]["protocol"] == "UDP"
            assert result["start"]["test_start"]["blksize"] == {"small": 1000, "large": 65000}[mode]
            assert received["packets"] > 0
            stats += ["", f"{received['jitter_ms']:.5f}", received["lost_packets"], received["packets"]]
        assert received["bits_per_second"] > 0
        rows.writerow(stats)
handshake = [line.split("\t")[1] for line in (evidence / "handshake.tsv").read_text().splitlines()]
assert [int(flag, 16) for flag in handshake] == [2, 18, 16], handshake
assert (evidence / "fragments.tsv").stat().st_size
for mode in ("large", "small"):
    assert (evidence / f"{mode}-udp.tsv").stat().st_size
print((evidence / "rates.tsv").read_text(), end="")
