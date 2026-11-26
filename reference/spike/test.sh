#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
F=/Library/Developer/CommandLineTools/Library/Developer/Frameworks
EXTRA=()
if [ -d "$F/Testing.framework" ] && ! xcode-select -p | grep -q Xcode.app; then
  EXTRA=(-Xswiftc -F -Xswiftc "$F" -Xswiftc -Xfrontend -Xswiftc -disable-cross-import-overlays
         -Xlinker -rpath -Xlinker "$F")
fi
swift test ${EXTRA[@]+"${EXTRA[@]}"} "$@"
