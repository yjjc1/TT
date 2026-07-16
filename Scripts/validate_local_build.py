#!/usr/bin/env python3
"""Validate source and packaged-app contracts for the machine-local build."""

from pathlib import Path
import plistlib
import subprocess
import sys


ROOT = Path(__file__).resolve().parents[1]
LOCAL_APP_ID = "com.yjjc1.macwake"
LOCAL_SERVICE_ID = "com.yjjc1.macwake.directhelper"


def command(*args: str) -> subprocess.CompletedProcess[bytes]:
    return subprocess.run(args, capture_output=True, check=False)


def validate_sources() -> list[str]:
    required = {
        "Scripts/build_local.sh": [LOCAL_APP_ID, "MACWAKE_LOCAL_BUILD", "install_local_helper.sh"],
        "Scripts/install_local_helper.sh": [
            "com.yjjc1.macwake.directhelper",
            "/Library/PrivilegedHelperTools",
            "/Library/LaunchDaemons",
            "launchctl bootstrap system",
        ],
        "Shared/MacWakeHelperProtocol.swift": [
            "kMacWakeHelperMachServiceName",
            "kMacWakeCodeSigningRequirement",
            "MACWAKE_LOCAL_BUILD",
        ],
        ".gitignore": ["LocalSigningConfiguration.generated.swift"],
    }
    errors: list[str] = []
    for relative, needles in required.items():
        path = ROOT / relative
        if not path.exists():
            errors.append(f"missing {relative}")
            continue
        text = path.read_text(encoding="utf-8")
        for needle in needles:
            if needle not in text:
                errors.append(f"{relative}: missing {needle}")
    return errors


def validate_app(app: Path) -> list[str]:
    errors: list[str] = []
    info_path = app / "Contents/Info.plist"
    daemon_path = app / f"Contents/Library/LaunchDaemons/{LOCAL_SERVICE_ID}.plist"
    helper_path = app / "Contents/MacOS/MacWakeHelper"

    if not info_path.exists():
        return [f"missing {info_path}"]
    info = plistlib.loads(info_path.read_bytes())
    if info.get("CFBundleIdentifier") != LOCAL_APP_ID:
        errors.append("wrong local bundle identifier")
    if not daemon_path.exists():
        errors.append("missing LaunchDaemon plist")
    else:
        daemon = plistlib.loads(daemon_path.read_bytes())
        if daemon.get("Label") != LOCAL_SERVICE_ID:
            errors.append("wrong LaunchDaemon label")
        if daemon.get("AssociatedBundleIdentifiers") != [LOCAL_APP_ID]:
            errors.append("wrong AssociatedBundleIdentifiers")
        if daemon.get("MachServices") != {LOCAL_SERVICE_ID: True}:
            errors.append("wrong LaunchDaemon MachServices")
    if not helper_path.exists():
        errors.append("missing MacWakeHelper")

    verify = command("codesign", "--verify", "--deep", "--strict", str(app))
    if verify.returncode:
        errors.append(verify.stderr.decode(errors="replace").strip())
    return errors


def main() -> int:
    errors = validate_sources()
    if len(sys.argv) > 2:
        print(f"usage: {Path(sys.argv[0]).name} [MacWake-Local.app]", file=sys.stderr)
        return 2
    if len(sys.argv) == 2:
        errors.extend(validate_app(Path(sys.argv[1]).resolve()))
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("Local build validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
