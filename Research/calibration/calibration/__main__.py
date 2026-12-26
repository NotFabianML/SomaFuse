import json
import sys

from calibration.report import build_report
from validation.pairing import load_fixture


def main(arguments):
    if len(arguments) != 2 or arguments[0] != "report":
        print("usage: python3 -m calibration report <fixture.json>", file=sys.stderr)
        return 2
    print(json.dumps(build_report(load_fixture(arguments[1])), indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
