#!/bin/bash
# Pano'yu bu Mac'te derler, Uygulamalar klasörüne kurar ve açar.
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(uname)" != "Darwin" ]; then
  echo "Bu betik yalnızca macOS'ta çalışır."
  exit 1
fi
if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 13 ]; then
  echo "macOS 13 (Ventura) veya üstü gerekiyor."
  exit 1
fi
if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple'ın derleyicisi eksik, kurulum penceresi açılıyor."
  echo "Kurulum bitince bu komutu tekrar çalıştır."
  xcode-select --install || true
  exit 1
fi

KIMLIK="com.pano.app"
GECICI="$(mktemp -d)"
trap 'rm -rf "$GECICI"' EXIT
APP="$GECICI/Pano.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp LICENSE "$APP/Contents/Resources/"
source scripts/sparkle.sh
sparkle_hazirla "$GECICI/sparkle"
mkdir -p "$APP/Contents/Frameworks"
ditto "$GECICI/sparkle/Sparkle.framework" "$APP/Contents/Frameworks/Sparkle.framework"
cp "$GECICI/sparkle/LICENSE" "$APP/Contents/Resources/Sparkle-LICENSE"
ICONSET="$GECICI/Pano.iconset"
mkdir "$ICONSET"
for size in 16 32 128 256 512; do
  for scale in 1 2; do
    pixels=$((size * scale))
    suffix=""
    if [ "$scale" = 2 ]; then suffix="@2x"; fi
    sips -z "$pixels" "$pixels" Resources/Pano.png \
      --out "$ICONSET/icon_${size}x${size}${suffix}.png" >/dev/null
  done
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/Pano.icns"

echo "Derleniyor..."
derle() {
  xcrun swiftc -O -swift-version 5 -parse-as-library \
    -target "$1-apple-macos13.0" \
    -F "$APP/Contents/Frameworks" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
    Sources/*.swift -o "$2"
}
if [ "${1:-}" = "--build" ]; then
  derle arm64 "$GECICI/arm64"
  derle x86_64 "$GECICI/x86_64"
  lipo -create "$GECICI/arm64" "$GECICI/x86_64" -output "$APP/Contents/MacOS/Pano"
else
  derle "$(uname -m)" "$APP/Contents/MacOS/Pano"
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$KIMLIK</string>
  <key>CFBundleName</key><string>Pano</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>tr</string><string>en</string></array>
  <key>CFBundleExecutable</key><string>Pano</string>
  <key>CFBundleIconFile</key><string>Pano.icns</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.3.1</string>
  <key>CFBundleVersion</key><string>10</string>
  <key>SUFeedURL</key><string>https://github.com/kadiruysal57/Pano/releases/latest/download/appcast.xml</string>
  <key>SUPublicEDKey</key><string>5w79lJowWMC3wvV0jPG7bL3wDKds0ZG+fs+svAnF3JQ=</string>
  <key>SURequireSignedFeed</key><true/>
  <key>SUVerifyUpdateBeforeExtraction</key><true/>
  <key>SUEnableAutomaticChecks</key><false/>
  <key>SUAllowsAutomaticUpdates</key><false/>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Dağıtımda aynı Developer ID Application kimliğini kullanarak sürümler arası kimliği koru.
codesign --force --sign "${PANO_SIGN_IDENTITY:--}" "$APP"

codesign --verify --strict "$APP"
if [ "${1:-}" = "--build" ]; then
  output="${2:-build}"
  mkdir -p "$output"
  if [ -e "$output/Pano.app" ]; then
    if pgrep -fx "$PWD/$output/Pano.app/Contents/MacOS/Pano" >/dev/null; then
      echo "Önce çalışan derlemeden çık veya başka bir çıktı klasörü seç."
      exit 1
    fi
    mv "$output/Pano.app" "$GECICI/previous.app"
  fi
  cp -R "$APP" "$output/"
  exit 0
fi

HEDEF="/Applications"
[ -w "$HEDEF" ] || { HEDEF="$HOME/Applications"; mkdir -p "$HEDEF"; }

if pgrep -x Pano >/dev/null; then
  pkill -x Pano || true
  sleep 1
fi
rm -rf "$HEDEF/Pano.app"
cp -R "$APP" "$HEDEF/Pano.app"
open "$HEDEF/Pano.app"
echo "Tamam. Pano kuruldu: $HEDEF/Pano.app"
echo "Açma kısayolu: Option + V"
