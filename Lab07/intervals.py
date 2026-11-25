"""Parse full one-second sender intervals from a single-stream iperf3 JSON run."""
from dataclasses import dataclass
import json


@dataclass(frozen=True)
class Interval:
    start: float
    end: float
    transferred: int
    bitrate: float

    def rejects(self):
        return [
            label
            for actual, floor, label in (
                (self.transferred, 2 * 1024**2, "transfer <= 2 MiB"),
                (self.bitrate, 20_000_000, "bitrate <= 20 Mbit/s"),
            )
            if actual <= floor
        ]


def decode(stdout, expected=3):
    data = json.loads(stdout)
    if data.get("error"):
        raise ValueError(data["error"])
    rows = []
    for sample in data["intervals"]:
        value = sample["sum"]
        if value["omitted"] or not 0.85 <= value["seconds"] <= 1.15:
            continue
        rows.append(Interval(value["start"], value["end"], value["bytes"], value["bits_per_second"]))
    if len(rows) != expected:
        raise ValueError(f"expected {expected} complete intervals, found {len(rows)}")
    return rows


def print_rows(rows):
    for row in rows:
        outcome = ", ".join(row.rejects()) or "PASS"
        print(f"{row.start:.2f}–{row.end:.2f} s | {row.transferred / 1024**2:.3f} MiB | "
              f"{row.bitrate/1e6:.3f} Mbit/s | {outcome}")
