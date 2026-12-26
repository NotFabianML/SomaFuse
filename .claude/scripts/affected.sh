#!/bin/bash
set -euo pipefail

if [[ $# -gt 1 || ( $# -eq 1 && ${1:-} != --run ) ]]; then
  printf 'Usage: %s [--run]\n' "$0" >&2
  exit 2
fi

cd "$(dirname "$0")/../.."
changes=$(mktemp)
trap 'rm -f "$changes"' EXIT

git diff --name-only --no-renames -z "${BASE:-origin/develop}...HEAD" -- > "$changes"
git diff --cached --name-only --no-renames -z -- >> "$changes"
git diff --name-only --no-renames -z -- >> "$changes"
git ls-files --others --exclude-standard -z >> "$changes"

packages=$(python3 .claude/scripts/affected_packages.py < "$changes")
capture=0
lab=0
trends=0
profile=0
docs_only=1

while IFS= read -r -d '' path; do
  case "$path" in
    docs/*|Research/*|README.md|CONTRIBUTING.md|LICENSE.md|AGENTS.md|.specify/*|.agents/*|.claude/*)
      continue ;;
  esac
  docs_only=0
  case "$path" in
    App/Today/*|Tests/SomaFuseUITests/CaptureUITests.swift) capture=1 ;;
    App/Lab/*|Tests/SomaFuseUITests/LabUITests.swift) lab=1 ;;
    App/Trends/*|Tests/SomaFuseUITests/TrendsUITests.swift) trends=1 ;;
    App/Profile/*|App/Reminders/*|App/Health/*|Tests/SomaFuseUITests/ProfileUITests.swift)
      profile=1 ;;
    App/Shared/*|SomaFuse.xcodeproj/*|App/Localizable.xcstrings|Tests/SomaFuseUITests/SomaFuseUITestCase.swift)
      capture=1 lab=1 trends=1 profile=1 ;;
  esac
done < "$changes"

print_command() {
  printf '%q' "$1"
  shift
  printf ' %q' "$@"
  printf '\n'
}

while IFS= read -r package; do
  [[ -n "$package" ]] || continue
  print_command swift test --package-path "$package"
  if [[ ${1:-} == --run ]]; then
    swift test --package-path "$package"
  fi
done <<< "$packages"

if (( capture || lab || trends || profile )); then
  ui=(.claude/scripts/uitest.sh "${SLOT:-1}")
  if (( capture )); then ui+=(-only-testing:SomaFuseUITests/CaptureUITests); fi
  if (( lab )); then ui+=(-only-testing:SomaFuseUITests/LabUITests); fi
  if (( trends )); then ui+=(-only-testing:SomaFuseUITests/TrendsUITests); fi
  if (( profile )); then ui+=(-only-testing:SomaFuseUITests/ProfileUITests); fi
  print_command "${ui[@]}"
  if [[ ${1:-} == --run ]]; then
    "${ui[@]}"
  fi
fi

if (( docs_only )); then
  printf 'Docs only: nothing to test.\n'
fi
