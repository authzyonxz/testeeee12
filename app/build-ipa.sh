#!/bin/bash
# Build manual do app External iOS no Linux (sem o alvo "app" do Theos).
# Uso: ./build-ipa.sh <dir-com-SDK-iPhoneOS>
set -euo pipefail
shopt -s nullglob

SDK_DIR="${1:-$HOME/theos/sdks}"
SDK=$(ls -d "$SDK_DIR"/iPhoneOS*.sdk 2>/dev/null | head -1 || true)
if [ -z "$SDK" ]; then
  echo "SDK nao encontrado em $SDK_DIR"
  exit 1
fi
echo "SDK: $SDK"

APP=ExternaliOS
BUILD=build-ipa
TARGET="arm64-apple-ios17.0"
CFLAGS="-target $TARGET -isysroot $SDK -fobjc-arc -fblocks -Wno-deprecated-declarations -Wno-unused-parameter -I. -ISources -ISources/access"

rm -rf "$BUILD"
mkdir -p "$BUILD/obj"

for f in Sources/*.mm Sources/*.m Sources/*.c Sources/access/*.c Sources/access/*.m; do
  out="$BUILD/obj/$(basename "${f%.*}").o"
  echo "CC $f"
  clang $CFLAGS -c "$f" -o "$out"
done

echo "LINK"
clang -target "$TARGET" -isysroot "$SDK" -fuse-ld=lld -o "$BUILD/$APP" "$BUILD"/obj/*.o \
  -F"$SDK/System/Library/Frameworks" \
  -framework UIKit -framework Foundation -framework CFNetwork \
  -framework Security -framework IOSurface -framework QuartzCore \
  -L"$SDK/usr/lib" -lz -lobjc -lc++ -lSystem

echo "BUNDLE"
mkdir -p "$BUILD/$APP.app"
cp "$BUILD/$APP" "$BUILD/$APP.app/$APP"
cp ExternaliOS-Info.plist "$BUILD/$APP.app/Info.plist"
for lproj in Resources/*.lproj; do
  cp -r "$lproj" "$BUILD/$APP.app/"
done

echo "SIGN (ldid + entitlements)"
if command -v ldid >/dev/null 2>&1; then
  ldid -Sentitlements.plist "$BUILD/$APP.app/$APP"
else
  echo "AVISO: ldid ausente; IPA ficara sem pseudo-assinatura"
fi

echo "IPA"
mkdir -p "$BUILD/Payload"
cp -r "$BUILD/$APP.app" "$BUILD/Payload/"
(cd "$BUILD" && zip -qr "$APP.ipa" Payload)
ls -la "$BUILD/$APP.ipa"
