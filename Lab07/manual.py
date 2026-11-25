"""Exercise the first part of the assignment with a manually started server."""
import argparse
from intervals import decode, print_rows
from traffic import run_client


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("rate")
    cli.add_argument("stem")
    args = cli.parse_args()
    result = run_client(args.rate, args.stem)
    if result.returncode or result.stderr:
        print(f"ERROR: iperf3 returned {result.returncode}: {result.stderr or result.stdout}")
        return 2
    try:
        rows = decode(result.stdout)
    except (KeyError, ValueError) as exc:
        print(f"ERROR: {exc}")
        return 2
    print_rows(rows)
    failed = any(row.rejects() for row in rows)
    print("FAIL" if failed else "PASS")
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
