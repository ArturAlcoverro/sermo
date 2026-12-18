#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/Codex
cp -R Codex/Resources/{en,es}.lproj build/Codex/
swiftc -parse-as-library -module-cache-path build/Codex/Cache -warnings-as-errors \
    Codex/Core/*.swift Sermo/Engines/ModelCatalog.swift Sermo/Core/PersonalDictionary.swift Sermo/System/Permissions.swift \
    Codex/Tests/Checks.swift -o build/Codex/checks
build/Codex/checks
