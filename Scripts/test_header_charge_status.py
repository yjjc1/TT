#!/usr/bin/env python3
"""Regression checks for the menu header's charge state and limit source."""

from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    view = (ROOT / "Sources" / "MacWakeMenuView.swift").read_text()
    tracker = (ROOT / "Sources" / "BatteryTracker.swift").read_text()
    missing: list[str] = []

    checks = {
        "let displayedLimit = chargeLimit.limit": (view, "MacWake charge-limit value in the header"),
        "tracker.isBatteryCharging": (view, "real battery charging state in the header"),
        'dict["IsCharging"]': (tracker, "AppleSmartBattery charging-state read"),
        "@Published var isBatteryCharging": (tracker, "published battery charging state"),
        'String(localized: "POWER_CONNECTED_DYN_FMT")': (view, "not-charging header text"),
    }
    for marker, (source, description) in checks.items():
        if marker not in source:
            missing.append(description)

    for locale in ("en", "tr", "zh-Hans"):
        strings = (ROOT / "Resources" / f"{locale}.lproj" / "Localizable.strings").read_text()
        if '"POWER_CONNECTED_DYN_FMT"' not in strings:
            missing.append(f"{locale} not-charging translation")

    if missing:
        raise AssertionError("missing header charge-status behavior: " + ", ".join(missing))
    print("header charge-status regression checks passed")


if __name__ == "__main__":
    main()
