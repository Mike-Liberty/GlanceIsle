#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
swiftc Sources/{News,NightMode,Settings}.swift Tests/Checks.swift -o build/checks
build/checks "$@"
