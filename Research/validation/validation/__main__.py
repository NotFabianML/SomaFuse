import json
import sys

from validation.deidentify import deidentify
from validation.pairing import load_fixture
from validation.report import build_report


def main(arguments):
    commands = {"report": build_report, "deidentify": deidentify}
    if len(arguments) != 2 or arguments[0] not in commands:
        print("usage: python3 -m validation report|deidentify <fixture.json>", file=sys.stderr)
        return 2
    print(json.dumps(commands[arguments[0]](load_fixture(arguments[1])), indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
