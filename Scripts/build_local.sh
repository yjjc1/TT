#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="MacWake-Local"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/macwake-local-build.XXXXXX")"
APP_DIR="$STAGING_DIR/${APP_NAME}.app"
INSTALL_DIR="/Applications/${APP_NAME}.app"
CONTENTS="$APP_DIR/Contents"
APP_ID="com.yjjc1.macwake"
SERVICE_ID="com.yjjc1.macwake.directhelper"
CLI_ID="com.yjjc1.macwake.cli"
HELPER_ID="com.yjjc1.macwake.helper.executable"

identity_record="$(Scripts/create_local_signing_identity.sh)"
CERT_SHA1="${identity_record%%|*}"
IDENTITY="${identity_record#*|}"
if [[ ! "$CERT_SHA1" =~ ^[0-9A-Fa-f]{40}$ ]]; then
    echo "Could not determine the local signing certificate fingerprint." >&2
    exit 1
fi

cat > Shared/LocalSigningConfiguration.generated.swift <<EOF
let kMacWakeLocalMachServiceName = "$SERVICE_ID"
let kMacWakeLocalHelperPlistName = "$SERVICE_ID.plist"
let kMacWakeLocalSigningRequirement =
    "certificate leaf = H\"$CERT_SHA1\" and " +
    "(identifier \"$APP_ID\" or identifier \"$CLI_ID\" or " +
    "identifier \"$HELPER_ID\")"
EOF

cleanup() {
    rm -f "$ROOT/.local-signing-entitlements.plist"
    rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

swift build -c release -Xswiftc -DMACWAKE_LOCAL_BUILD

mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Helpers" "$CONTENTS/Resources"
cp .build/release/MacWake "$CONTENTS/MacOS/MacWake"
cp .build/release/MacWakeHelper "$CONTENTS/MacOS/MacWakeHelper"
cp .build/release/MacWakeCLI "$CONTENTS/Helpers/macwake"
for lproj in Resources/*.lproj; do cp -R "$lproj" "$CONTENTS/Resources/"; done
if [[ -f AppIcon.icns ]]; then cp AppIcon.icns "$CONTENTS/Resources/AppIcon.icns"; fi

cat > "$CONTENTS/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MacWake</string>
<key>CFBundleIdentifier</key><string>$APP_ID</string>
<key>CFBundleName</key><string>MacWake</string>
<key>CFBundleDisplayName</key><string>MacWake 本机版</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>tr</string><string>zh-Hans</string></array>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.39-local</string>
<key>CFBundleVersion</key><string>40</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
<key>LSUIElement</key><true/>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSUserNotificationAlertStyle</key><string>alert</string>
<key>NSAppleEventsUsageDescription</key><string>MacWake reads and controls media playback for its Now Playing panel.</string>
<key>SUEnableAutomaticChecks</key><false/>
</dict></plist>
EOF

mkdir -p "$CONTENTS/Library/LaunchDaemons"
cat > "$CONTENTS/Library/LaunchDaemons/$SERVICE_ID.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$SERVICE_ID</string>
<key>BundleProgram</key><string>Contents/MacOS/MacWakeHelper</string>
<key>MachServices</key><dict><key>$SERVICE_ID</key><true/></dict>
<key>AssociatedBundleIdentifiers</key><array><string>$APP_ID</string></array>
</dict></plist>
EOF

FRAMEWORK_SOURCE=".build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
if [[ -d "$FRAMEWORK_SOURCE" ]]; then
    mkdir -p "$CONTENTS/Frameworks"
    ditto --norsrc --noqtn "$FRAMEWORK_SOURCE" "$CONTENTS/Frameworks/Sparkle.framework"
    install_name_tool -add_rpath "@executable_path/../Frameworks" "$CONTENTS/MacOS/MacWake" 2>/dev/null || true
    xattr -cr "$APP_DIR"
    while IFS= read -r item; do
        codesign --force --options runtime --sign "$IDENTITY" "$item"
    done < <(find "$CONTENTS/Frameworks/Sparkle.framework" \( -name '*.xpc' -o -name '*.app' \) -type d | sort -r)
    while IFS= read -r item; do
        file "$item" | grep -q 'Mach-O' && codesign --force --options runtime --sign "$IDENTITY" "$item"
    done < <(find "$CONTENTS/Frameworks/Sparkle.framework/Versions/B" -maxdepth 1 -type f)
    codesign --force --options runtime --sign "$IDENTITY" "$CONTENTS/Frameworks/Sparkle.framework"
fi

cat > "$ROOT/.local-signing-entitlements.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.automation.apple-events</key><true/>
<key>com.apple.security.cs.disable-library-validation</key><true/>
</dict></plist>
EOF
codesign --force --options runtime --sign "$IDENTITY" --identifier "$CLI_ID" "$CONTENTS/Helpers/macwake"
codesign --force --options runtime --sign "$IDENTITY" --identifier "$HELPER_ID" "$CONTENTS/MacOS/MacWakeHelper"
codesign --force --options runtime --entitlements "$ROOT/.local-signing-entitlements.plist" \
    --sign "$IDENTITY" --identifier "$APP_ID" "$CONTENTS/MacOS/MacWake"
codesign --force --options runtime --entitlements "$ROOT/.local-signing-entitlements.plist" \
    --sign "$IDENTITY" --identifier "$APP_ID" "$APP_DIR"

codesign --verify --deep --strict "$APP_DIR"
python3 Scripts/validate_local_build.py "$APP_DIR"
rm -rf "$INSTALL_DIR"
ditto --norsrc --noqtn "$APP_DIR" "$INSTALL_DIR"
xattr -cr "$INSTALL_DIR"
codesign --verify --deep --strict "$INSTALL_DIR"
python3 Scripts/validate_local_build.py "$INSTALL_DIR"
Scripts/install_local_helper.sh "$INSTALL_DIR"
echo "Built, installed, and verified: $INSTALL_DIR"
