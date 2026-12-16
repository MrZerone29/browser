#!/usr/bin/env bash
# Verifies the Swift sources with a Linux Swift toolchain, without Xcode.
#
#   ./tools/linux-test/run.sh          run the unit tests for the platform-independent core
#   ./tools/linux-test/run.sh typecheck type-check the whole app against UIKit/WebKit stubs
#
# Apple frameworks are not available on Linux, so the UI code is checked
# against the minimal stubs in tools/linux-test/stubs. Those stubs are a
# compile-time aid only and are never shipped to iOS.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORK="$ROOT/.build-linux"
SWIFT_BIN="${SWIFT_BIN:-swift}"
MODE="${1:-test}"

CORE_SOURCES=(
  prisma/settings/AppConfig.swift
  prisma/browser/Blocklist.swift
  prisma/browser/AddressBar.swift
  prisma/blocklist/BlocklistSource.swift
  prisma/userscripts/UserScript.swift
  prisma/userscripts/GMValueStore.swift
  prisma/dns/DNSCodec.swift
  prisma/dns/DNSResolver.swift
  prisma/tabs/TabHistory.swift
  prisma/tabs/TabStore.swift
  prisma/tabs/TabManager.swift
)

CORE_TESTS=(
  tests/AddressBarTests.swift
  tests/BlocklistTests.swift
  tests/DNSCodecTests.swift
  tests/DNSResolverTests.swift
  tests/UserScriptTests.swift
  tests/TabTests.swift
  tests/AppConfigTests.swift
)

rm -rf "$WORK"
mkdir -p "$WORK/Sources/Prisma" "$WORK/Tests/PrismaTests"

# Apple frameworks do not exist on Linux, so their imports are dropped and
# the stub types (declared in this same module) stand in for them.
strip_apple_imports() {
  sed -E '/^import (UIKit|WebKit|NetworkExtension)$/d'
}

# The ObjC runtime (#selector, #keyPath, @objc) does not exist on Linux, so
# the directives are replaced by plain string literals of the same shape.
strip_objc_syntax() {
  # Parentheses are balanced inside selectors (#selector(foo(_:))), so this
  # needs a recursive matcher, which sed does not have.
  perl -pe '
    s/#(keyPath|selector)\(((?:[^()]++|\((?2)\))*)\)/"stub$1"/g;
    s/\@objc(\([^)]*\))? ?//g;
  '
}

{
  printf '#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\n'
  strip_apple_imports < "$ROOT/tools/linux-test/stubs/UIKit.swift"
} > "$WORK/Sources/Prisma/StubUIKit.swift"
strip_apple_imports < "$ROOT/tools/linux-test/stubs/WebKit.swift" > "$WORK/Sources/Prisma/StubWebKit.swift"
strip_apple_imports < "$ROOT/tools/linux-test/stubs/NetworkExtension.swift" > "$WORK/Sources/Prisma/StubNetworkExtension.swift"

if [ "$MODE" = "typecheck" ]; then
  # Every Swift file in the app and the extension, exactly as Xcode would compile them.
  while IFS= read -r file; do
    rel="${file#"$ROOT"/}"
    dest="$WORK/Sources/Prisma/$(echo "$rel" | tr '/' '_')"
    {
      printf 'import Foundation\n#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\n'
      strip_apple_imports < "$file" | strip_objc_syntax
    } > "$dest"
  done < <(find "$ROOT/prisma" -name '*.swift' | sort)
else
  for file in "${CORE_SOURCES[@]}"; do
    dest="$WORK/Sources/Prisma/$(basename "$file")"
    {
      printf '#if canImport(FoundationNetworking)\nimport FoundationNetworking\n#endif\n'
      cat "$ROOT/$file"
    } > "$dest"
  done
  for file in "${CORE_TESTS[@]}"; do
    cp "$ROOT/$file" "$WORK/Tests/PrismaTests/$(basename "$file")"
  done
fi

cat > "$WORK/Package.swift" <<'PKG'
// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Prisma",
    targets: [
        .target(name: "Prisma"),
        .testTarget(name: "PrismaTests", dependencies: ["Prisma"])
    ]
)
PKG

cd "$WORK"
if [ "$MODE" = "typecheck" ]; then
  "$SWIFT_BIN" build --target Prisma 2>&1
else
  "$SWIFT_BIN" test 2>&1
fi
