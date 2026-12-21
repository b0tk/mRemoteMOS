#!/bin/bash
# Compila mremoteMOS en release y arma build/mremoteMOS.app (firmada ad-hoc, solo uso local).
# Uso: scripts/bundle_app.sh [--install]   (--install copia a /Applications)
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$(pwd)
FINAL="$ROOT/build/mremoteMOS.app"
# Se arma y firma fuera de iCloud/File Provider (el Escritorio añade xattrs que rompen codesign).
STAGE="$(mktemp -d /tmp/mremotemos-bundle.XXXXXX)"
APP="$STAGE/mremoteMOS.app"
mkdir -p "$ROOT/build"
VERSION="1.0.0"

echo "▶ swift build -c release"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/mremoteMOS"

echo "▶ Armando $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/mremoteMOS"

# Icono
ICONSET="$ROOT/build/mremoteMOS.iconset"
if [ ! -f "$ROOT/build/AppIcon.icns" ]; then
  rm -rf "$ICONSET"; mkdir -p "$ICONSET"
  swift "$ROOT/scripts/make_icon.swift" "$ROOT/build/icon_1024.png"
  for s in 16 32 128 256 512; do
    sips -z $s $s "$ROOT/build/icon_1024.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) "$ROOT/build/icon_1024.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$ROOT/build/AppIcon.icns"
  rm -rf "$ICONSET"
fi
cp "$ROOT/build/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>mremoteMOS</string>
  <key>CFBundleDisplayName</key><string>mremoteMOS</string>
  <key>CFBundleIdentifier</key><string>local.mremotemos.app</string>
  <key>CFBundleExecutable</key><string>mremoteMOS</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${VERSION}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSLocalNetworkUsageDescription</key><string>mremoteMOS necesita acceder a la red local para conectarse a tus equipos (SSH, Telnet, HTTP/HTTPS, RDP, VNC).</string>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><true/><key>NSAllowsLocalNetworking</key><true/></dict>
  <key>CFBundleDocumentTypes</key>
  <array><dict>
    <key>CFBundleTypeName</key><string>mRemoteNG Connections</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>LSHandlerRank</key><string>Alternate</string>
    <key>LSItemContentTypes</key><array><string>public.xml</string></array>
  </dict></array>
</dict>
</plist>
PLIST

echo "▶ Firma ad-hoc"
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP" && echo "✔ Firma OK"

rm -rf "$FINAL"
ditto "$APP" "$FINAL"

if [ "${1:-}" = "--install" ]; then
  echo "▶ Instalando en /Applications"
  rm -rf /Applications/mremoteMOS.app
  # La versión anterior (NMRemote) se mueve a la Papelera: sus datos se migran en el primer arranque.
  if [ -d /Applications/NMRemote.app ]; then
    osascript -e 'tell application "Finder" to delete POSIX file "/Applications/NMRemote.app"' >/dev/null 2>&1 \
      || mv /Applications/NMRemote.app ~/.Trash/NMRemote-$(date +%s).app
    echo "▶ NMRemote.app movida a la Papelera"
  fi
  ditto "$APP" /Applications/mremoteMOS.app
  codesign --verify --deep --strict /Applications/mremoteMOS.app && echo "✔ Firma OK en /Applications"
  echo "✔ /Applications/mremoteMOS.app"
fi
rm -rf "$STAGE"
echo "✔ Listo: $FINAL"
