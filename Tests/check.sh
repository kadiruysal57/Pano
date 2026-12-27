#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

tmp=$(mktemp -d)
trap 'rm "$tmp"/*; rmdir "$tmp"' EXIT

# Yalnızca veri tiplerini ve ayrıştırıcıyı al. Sistem servisleri Tests/ içinde taklit edilir.
cp Sources/Language.swift Sources/Model.swift "$tmp/"
awk '/^import / || /^(struct (Step|Clip|HotKey):|enum (QuickKey |Parser |HotKeySlot:))/ { emit=1 }
     emit { print }
     /^import / || /^}/ { emit=0 }' Sources/System.swift > "$tmp/Types.swift"
xcrun swiftc -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos13.0" \
    "$tmp/Language.swift" "$tmp/Model.swift" "$tmp/Types.swift" Sources/Release.swift Sources/QueuePanel.swift Tests/*.swift -o "$tmp/check"
"$tmp/check"
