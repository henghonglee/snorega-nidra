#!/bin/bash
# Runs the SnoregaNidraKit test suite.
#
# With full Xcode installed, plain `swift test` works. With only Command Line
# Tools, the Testing framework exists but isn't on the default search paths,
# so we pass them explicitly.
set -euo pipefail
cd "$(dirname "$0")/.."

if xcode-select -p 2>/dev/null | grep -q "Xcode.app"; then
    exec swift test "$@"
fi

DEV=/Library/Developer/CommandLineTools/Library/Developer
exec swift test \
    -Xswiftc -F -Xswiftc "$DEV/Frameworks" \
    -Xlinker -F -Xlinker "$DEV/Frameworks" \
    -Xlinker -L -Xlinker "$DEV/usr/lib" \
    -Xlinker -rpath -Xlinker "$DEV/Frameworks" \
    -Xlinker -rpath -Xlinker "$DEV/usr/lib" \
    "$@"
