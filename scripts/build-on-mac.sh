#!/bin/bash
# Build LiteTube-unsigned.ipa directly with swiftc on macOS Big Sur+ (Xcode 12.5 / 13.2.1+).
# No Homebrew or XcodeGen required.
#
#   bash scripts/build-on-mac.sh    -> build/LiteTube-unsigned.ipa
#

set -euo pipefail
cd "$(dirname "$0")/.."

renice -n 15 $$ >/dev/null 2>&1 || true

APP_NAME="LiteTube"
BUNDLE_ID="com.hhnios.litetube"
VERSION="1.1.0"
BUILD_NUM="2"
MIN_IOS="${MIN_IOS:-12.2}"

step() { printf '\n==> %s\n' "$1"; }

step "Checking Xcode"
if ! SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path 2>/dev/null)"; then
    echo "The iPhoneOS SDK was not found. Open Xcode once to accept its license, then run:" >&2
    echo "  sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" >&2
    exit 1
fi
xcodebuild -version | head -1
echo "SDK: $SDK_PATH"
if [ -d .git ]; then
    echo "Commit: $(git rev-parse --short HEAD)"
fi

BUILD_DIR="build"
APP_DIR="$BUILD_DIR/Payload/${APP_NAME}.app"
rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR"

step "Compiling Swift sources (arm64, iOS ${MIN_IOS}+)"
SWIFT_FILES=(LiteTube/*.swift)
xcrun --sdk iphoneos swiftc \
    -O \
    -module-name "$APP_NAME" \
    -target "arm64-apple-ios${MIN_IOS}" \
    -sdk "$SDK_PATH" \
    -swift-version 5 \
    -framework UIKit \
    -framework Foundation \
    -framework AVFoundation \
    -framework AVKit \
    -framework MediaPlayer \
    -framework WebKit \
    -Xlinker -rpath -Xlinker @executable_path/Frameworks \
    -o "$APP_DIR/$APP_NAME" \
    "${SWIFT_FILES[@]}"

step "Copying Info.plist and PkgInfo"
sed \
    -e "s/\$(EXECUTABLE_NAME)/${APP_NAME}/g" \
    -e "s/\$(PRODUCT_BUNDLE_IDENTIFIER)/${BUNDLE_ID}/g" \
    -e "s/\$(PRODUCT_NAME)/${APP_NAME}/g" \
    -e "s/\$(MARKETING_VERSION)/${VERSION}/g" \
    -e "s/\$(CURRENT_PROJECT_VERSION)/${BUILD_NUM}/g" \
    LiteTube/Info.plist > "$APP_DIR/Info.plist"
printf 'APPL????' > "$APP_DIR/PkgInfo"
cp LiteTube/AppIcon*.png LiteTube/author*.png "$APP_DIR/" 2>/dev/null || true
plutil -lint "$APP_DIR/Info.plist"

# Bundle Swift 5 runtime dylibs only when explicitly building for iOS < 12.2.
# On iOS 12.2+ Apple ships Swift 5 in /usr/lib/swift, shrinking IPA from ~65 MB to ~200 KB.
if [ "$MIN_IOS" = "12.0" ] || [ "$MIN_IOS" = "12.1" ]; then
    if xcrun swift-stdlib-tool --help >/dev/null 2>&1; then
        step "Bundling Swift runtime libraries (iOS ${MIN_IOS} compat)"
        mkdir -p "$APP_DIR/Frameworks"
        xcrun swift-stdlib-tool \
            --copy \
            --platform iphoneos \
            --scan-executable "$APP_DIR/$APP_NAME" \
            --destination "$APP_DIR/Frameworks" \
            --unsigned \
            >/dev/null 2>&1 || true
        rmdir "$APP_DIR/Frameworks" 2>/dev/null || true
    fi
fi

step "Packaging IPA and TIPA"
(
    cd "$BUILD_DIR"
    zip -r -9 -q "${APP_NAME}-unsigned.ipa" Payload
    cp "${APP_NAME}-unsigned.ipa" "${APP_NAME}.tipa"
    rm -rf Payload
)

ls -lh "$BUILD_DIR/${APP_NAME}-unsigned.ipa" "$BUILD_DIR/${APP_NAME}.tipa"
echo "Done: $BUILD_DIR/${APP_NAME}-unsigned.ipa"
echo "Done: $BUILD_DIR/${APP_NAME}.tipa"
