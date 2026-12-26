#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc Sources/{Display,News,NightMode,Settings}.swift Tests/Checks.swift -o build/checks
build/checks "$@"
if [[ " $* " == *" --layout "* ]]; then
    swiftc -parse-as-library Tests/Layout.swift -o build/layout
    build/layout
fi
