#!/bin/bash
# XcodeGen 을 쓸 수 있게 한다. 이미 깔려 있으면 그것을 쓰고, 없으면 정해 둔 버전을 받아 파일 지문(SHA-256)을 맞춰 본 뒤 쓴다.
# 쓰는 법: eval "$(tools/xcodegen.sh)" — 받은 자리를 PATH 에 더하는 한 줄을 내보낸다.
set -e
VERSION=2.49.1
SHA256=85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b
if command -v xcodegen >/dev/null; then exit 0; fi
DIR="$(cd "$(dirname "$0")/.." && pwd)/build/xcodegen-$VERSION"
if [ ! -x "$DIR/xcodegen/bin/xcodegen" ]; then
  rm -rf "$DIR"
  mkdir -p "$DIR"
  curl -sSfL --retry 3 -o "$DIR/xcodegen.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/$VERSION/xcodegen.zip"
  if ! echo "$SHA256  $DIR/xcodegen.zip" | shasum -a 256 -c - >/dev/null; then
    rm -rf "$DIR"
    echo "받은 XcodeGen 파일이 정해 둔 지문과 달라 쓰지 않습니다" >&2
    exit 1
  fi
  unzip -qo "$DIR/xcodegen.zip" -d "$DIR"
fi
printf 'export PATH=%q:"$PATH"\n' "$DIR/xcodegen/bin"
