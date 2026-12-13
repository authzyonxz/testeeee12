#!/bin/bash
# Build manual do app External iOS (design + camada de acesso 3106) no Linux.
# Uso: ./build-ipa.sh <dir-com-SDK-iPhoneOS>
set -euo pipefail
shopt -s nullglob

SDK_DIR="${1:-$HOME/sdks}"
SDK=$(ls -d "$SDK_DIR"/iPhoneOS*.sdk 2>/dev/null | head -1 || true)
if [ -z "$SDK" ]; then
  echo "SDK nao encontrado em $SDK_DIR"
  exit 1
fi
echo "SDK: $SDK"

APP=ExternalIOS
BUILD=build-ipa
TARGET="arm64-apple-ios14.0"
CFLAGS="-target $TARGET -isysroot $SDK -fobjc-arc -fblocks -Wno-unused-parameter -Wno-deprecated-declarations -I. -Iapp -Iapp/access"

rm -rf "$BUILD"
mkdir -p "$BUILD/obj"

for f in app/*.m app/*.mm app/access/*.c app/access/*.m; do
  out="$BUILD/obj/$(basename "${f%.*}").o"
  echo "CC $f"
  extra=""
  case "$f" in *.mm) extra="-std=gnu++20" ;; esac
  clang $CFLAGS $extra -c "$f" -o "$out"
done

echo "LINK"
clang -target "$TARGET" -isysroot "$SDK" -fuse-ld=lld -o "$BUILD/$APP" "$BUILD"/obj/*.o \
  -F"$SDK/System/Library/Frameworks" \
  -framework UIKit -framework Foundation -framework UniformTypeIdentifiers \
  -framework IOSurface -framework Security \
  -L"$SDK/usr/lib" -lz -lcommonCrypto -lobjc -lc++ -lSystem

echo "BUNDLE"
mkdir -p "$BUILD/$APP.app"
cp "$BUILD/$APP" "$BUILD/$APP.app/$APP"
cp Resources/Info.plist "$BUILD/$APP.app/Info.plist"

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
