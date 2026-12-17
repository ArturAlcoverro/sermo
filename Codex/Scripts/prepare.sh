#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p build/codex-asr
(
    cd build/codex-asr
    package=codex-asr-aarch64-apple-darwin
    checksum=22e7b6243ded5d6394d72a2b397422cfefb874430b5933462df6c765782adf03
    verify() { echo "$checksum  release.tar.xz" | shasum -a 256 -c -; }
    if ! test -f release.tar.xz || ! verify >/dev/null; then
        curl --proto '=https' --proto-redir '=https' -fLsS --retry 2 -o release.tar.xz \
          "https://github.com/Wangnov/codex-asr/releases/download/v0.1.2/$package.tar.xz"
    fi
    verify
    tar -xf release.tar.xz --strip-components=1 "$package/codex-asr" "$package/LICENSE-MIT"
)
xcodegen generate --spec project.yml --quiet
