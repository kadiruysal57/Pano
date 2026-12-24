#!/bin/bash
# İmzalı GitHub Release dosyalarını yerel olarak hazırlar. Yayımlamaz.
set -euo pipefail
cd "$(dirname "$0")"
source scripts/sparkle.sh
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
bash kur.sh --build "$tmp/image"
app="$tmp/image/Pano.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
sparkle_hazirla "$tmp/tools"
tools="$tmp/tools/bin"
account=com.pano.app.updates
if [ "$("$tools/generate_keys" --account "$account" -p)" != "$(plutil -extract SUPublicEDKey raw "$app/Contents/Info.plist")" ]; then
  echo "Anahtar Zinciri’nde bu Pano sürümünün güncelleme anahtarı bulunamadı." >&2
  exit 1
fi
codesign --verify --deep --strict "$app"
ln -s /Applications "$tmp/image/Applications"
mkdir "$tmp/release"
dmg="Pano-$version.dmg"
hdiutil create -volname Pano -srcfolder "$tmp/image" -format UDZO "$tmp/release/$dmg"
hdiutil verify "$tmp/release/$dmg" >/dev/null
"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
  --download-url-prefix "https://github.com/kadiruysal57/Pano/releases/download/v$version/" "$tmp/release"
"$tools/sign_update" --account "$account" --verify "$tmp/release/appcast.xml"
mkdir -p build
cp "$tmp/release/$dmg" "$tmp/release/appcast.xml" build/
shasum -a 256 "build/$dmg"
echo "v$version için build/$dmg ve build/appcast.xml hazır."
