#!/bin/bash
set -euo pipefail
source=A644E403-08EB-4982-BA0C-0C088387F10A
xcrun simctl shutdown "$source" 2>/dev/null || true
for slot in 1 2 3 4; do
  name="SomaFuse W$slot"
  if xcrun simctl list devices | grep -q "$name ("; then
    echo "exists: $name"
  else
    xcrun simctl clone "$source" "$name" >/dev/null
    echo "created: $name"
  fi
done
