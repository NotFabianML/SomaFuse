import argparse
import os
from pathlib import Path
import re
import sys


def main():
    parser = argparse.ArgumentParser()
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--ci", action="store_true")
    mode.add_argument("--all", action="store_true")
    args = parser.parse_args()

    changed = [] if args.all else os.fsdecode(sys.stdin.buffer.read()).split("\0")
    docs = re.compile(
        r"^(docs/|Research/|README\.md$|CONTRIBUTING\.md$|LICENSE\.md$|"
        r"AGENTS\.md$|\.specify/|\.agents/|\.claude/)"
    )
    packages = {}
    for directory, subdirectories, files in os.walk("Packages"):
        subdirectories[:] = [name for name in subdirectories if not name.startswith(".")]
        if directory != "Packages" and "Package.swift" in files:
            packages[directory] = Path(directory) / "Package.swift"
    selected = set()
    reason = "manual run" if args.all else None
    for path in changed:
        if not path or docs.match(path):
            continue
        owners = [package for package in packages if path.startswith(package + "/")]
        if owners:
            selected.add(max(owners, key=len))
        elif args.ci:
            reason = reason or "non-package change: " + path

    if reason:
        selected = set(packages)
        print(f"Testing all packages ({reason})", file=sys.stderr)
    elif selected:
        dependencies = {}
        for package, manifest in packages.items():
            paths = re.findall(r'\.package\([^)]*?path:\s*"([^"]+)"', manifest.read_text())
            dependencies[package] = {
                os.path.normpath(os.path.join(package, path)) for path in paths
            } & packages.keys()
        if args.ci:
            print("Changed packages: " + " ".join(sorted(selected)), file=sys.stderr)
        while True:
            dependents = {
                package for package, deps in dependencies.items() if deps & selected
            } - selected
            if not dependents:
                break
            selected.update(dependents)

    if args.ci or args.all:
        print("Selected packages: " + (" ".join(sorted(selected)) or "none"), file=sys.stderr)
    for package in sorted(selected):
        print(package)


if __name__ == "__main__":
    main()
