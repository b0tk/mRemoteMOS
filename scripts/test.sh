#!/bin/bash
# Ejecuta swift test con Command Line Tools (sin Xcode): expone Testing.framework.
set -euo pipefail
cd "$(dirname "$0")/.."
DEV=$(xcode-select -p)
F="$DEV/Library/Developer/Frameworks"
L="$DEV/Library/Developer/usr/lib"
if [ -d "$F/Testing.framework" ] && [[ "$DEV" == *CommandLineTools* ]]; then
  exec swift test -Xswiftc -F"$F" -Xlinker -F"$F" -Xlinker -rpath -Xlinker "$F" -Xlinker -rpath -Xlinker "$L" "$@"
else
  exec swift test "$@"
fi
