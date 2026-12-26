#!/bin/bash
set -euo pipefail
slot=${1:?slot 1-4}
shift
root=$(git rev-parse --show-toplevel)
common=$(cd "$(git rev-parse --git-common-dir)/.." && pwd)
name="SomaFuse W$slot"
udid=$(xcrun simctl list devices -j | python3 -c "import json,sys; d=json.load(sys.stdin)['devices']; print(next((x['udid'] for v in d.values() for x in v if x['name']=='$name'), ''))")
if [ -z "$udid" ]; then
  echo "missing simulator '$name'; run .claude/scripts/sims.sh" >&2
  exit 1
fi
cd "$root"
parallel=(-parallel-testing-enabled NO)
[ "${PARALLEL:-0}" = 1 ] && parallel=(-parallel-testing-enabled YES -parallel-testing-worker-count 2)
exec xcodebuild test -project SomaFuse.xcodeproj -scheme SomaFuse \
  -destination "platform=iOS Simulator,id=$udid" "${parallel[@]}" \
  -derivedDataPath "$common/.claude/worktrees/derived-w$slot" \
  -clonedSourcePackagesDirPath "$common/.claude/worktrees/source-packages" \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO COMPILER_INDEX_STORE_ENABLE=NO "$@"
