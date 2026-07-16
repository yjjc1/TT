#!/bin/bash
set -euo pipefail

APP_PATH="${1:-/Applications/MacWake-Local.app}"
SERVICE_ID="com.yjjc1.macwake.directhelper"
SOURCE_HELPER="$APP_PATH/Contents/MacOS/MacWakeHelper"
HELPER_PATH="/Library/PrivilegedHelperTools/$SERVICE_ID"
PLIST_PATH="/Library/LaunchDaemons/$SERVICE_ID.plist"

if [[ ! -f "$SOURCE_HELPER" ]]; then
    echo "Missing signed helper: $SOURCE_HELPER" >&2
    exit 1
fi
codesign --verify --strict "$SOURCE_HELPER"

tmp_plist="$(mktemp "${TMPDIR:-/tmp}/macwake-directhelper.XXXXXX.plist")"
cleanup() { rm -f "$tmp_plist"; }
trap cleanup EXIT
cat > "$tmp_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>Label</key><string>$SERVICE_ID</string>
<key>ProgramArguments</key><array><string>$HELPER_PATH</string></array>
<key>MachServices</key><dict><key>$SERVICE_ID</key><true/></dict>
<key>ProcessType</key><string>Interactive</string>
</dict></plist>
EOF
plutil -lint "$tmp_plist" >/dev/null

/usr/bin/osascript - "$SOURCE_HELPER" "$tmp_plist" "$HELPER_PATH" "$PLIST_PATH" "$SERVICE_ID" <<'APPLESCRIPT'
on run argv
    set sourceHelper to item 1 of argv
    set sourcePlist to item 2 of argv
    set helperPath to item 3 of argv
    set plistPath to item 4 of argv
    set serviceID to item 5 of argv
    set commandText to "/bin/launchctl bootout system/" & quoted form of serviceID & " >/dev/null 2>&1 || true; " & ¬
        "/bin/mkdir -p /Library/PrivilegedHelperTools /Library/LaunchDaemons; " & ¬
        "/usr/bin/ditto --norsrc --noqtn " & quoted form of sourceHelper & " " & quoted form of helperPath & "; " & ¬
        "/bin/cp " & quoted form of sourcePlist & " " & quoted form of plistPath & "; " & ¬
        "/usr/sbin/chown root:wheel " & quoted form of helperPath & " " & quoted form of plistPath & "; " & ¬
        "/bin/chmod 755 " & quoted form of helperPath & "; /bin/chmod 644 " & quoted form of plistPath & "; " & ¬
        "/bin/launchctl bootstrap system " & quoted form of plistPath & "; " & ¬
        "/bin/launchctl kickstart -k system/" & quoted form of serviceID
    do shell script commandText with administrator privileges
end run
APPLESCRIPT

codesign --verify --strict "$HELPER_PATH"
launchctl print "system/$SERVICE_ID" >/dev/null
echo "Installed and started $SERVICE_ID"
