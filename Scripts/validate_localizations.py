#!/usr/bin/env python3
import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RESOURCES = ROOT / "Resources"
FORMAT = re.compile(
    r"%(?:(?P<position>\d+)\$)?"
    r"[-+#0']*(?:\d+|\*)?(?:\.(?:\d+|\*))?"
    r"(?:hh|h|ll|l|q|L|z|t|j)?(?P<type>[@diuoxXfFeEgGaAcCsSp])"
)
KEY = re.compile(r'^\s*"((?:\\.|[^"\\])*)"\s*=', re.MULTILINE)
REQUIRED_KEYS = {
    "Active",
    "Advanced Controls Setup Failed",
    "Battery Status",
    "DURATION_HM_FMT",
    "DURATION_M_FMT",
    "Duration (seconds)",
    "Could not register the privileged helper.",
    "Get Battery Status",
    "Limit (%)",
    "Locks the keyboard and trackpad briefly so you can wipe the screen.",
    "MacWake Battery",
    "Overrides the charge limit for a single full charge, then re-applies it automatically.",
    "Returns the battery level, power source, health, and temperature.",
    "SCREEN_TIME_HM_FMT",
    "SCREEN_TIME_M_FMT",
    "Set Charge Limit",
    "Turns on charge limiting and sets the maximum battery percentage.",
    "Try Again",
}
REQUIRED_SOURCE_SNIPPETS = {
    ROOT / "build.sh": {
        "<string>zh-Hans</string>",
    },
    ROOT / "Sources/MacWakeMenuView.swift": {
        'Button("Try Again") { chargeLimit.repair() }',
        'title: String(localized: "High Battery Temperature")',
        'title: String(localized: "Plugged In All Day")',
        'String(localized: "DURATION_HM_FMT")',
        'String(localized: "DURATION_M_FMT")',
        'String(localized: "Sampling…")',
    },
    ROOT / "Sources/ChargeLimitManager.swift": {
        "didAttemptAutomaticRepair",
        "fanControlEnabled = false",
        "if !ok, fanControlEnabled",
        "func repair()",
        "if helperErrorMessage != nil",
        "try await service.unregister()",
    },
    ROOT / "Sources/DynamicIslandWindow.swift": {
        'String(localized: "SCREEN_TIME_HM_FMT")',
        'String(localized: "SCREEN_TIME_M_FMT")',
    },
    ROOT / "Sources/WidgetWindow.swift": {
        'String(localized: "Active")',
    },
}


def load_table(path: Path) -> dict[str, str]:
    result = subprocess.run(
        ["plutil", "-convert", "json", "-o", "-", str(path)],
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(result.stdout)


def signature(value: str) -> list[tuple[int, str]]:
    sequential = 0
    found: list[tuple[int, str]] = []
    for match in FORMAT.finditer(value.replace("%%", "")):
        sequential += 1
        position = int(match.group("position") or sequential)
        found.append((position, match.group("type").lower()))
    return sorted(found)


def duplicate_keys(path: Path) -> list[str]:
    counts = Counter(KEY.findall(path.read_text()))
    return sorted(key for key, count in counts.items() if count > 1)


def main() -> int:
    paths = sorted(RESOURCES.glob("*.lproj/Localizable.strings"))
    tables = {path.parent.stem: load_table(path) for path in paths}
    errors: list[str] = []
    if "zh-Hans" not in tables:
        errors.append("missing Resources/zh-Hans.lproj/Localizable.strings")
    for path in paths:
        duplicates = duplicate_keys(path)
        if duplicates:
            errors.append(f"{path.parent.stem}: duplicate keys: {duplicates}")
    for language, table in tables.items():
        missing_required = sorted(REQUIRED_KEYS - table.keys())
        if missing_required:
            errors.append(f"{language}: missing required keys: {missing_required}")
    reference = tables["tr"]
    for language, table in tables.items():
        if language == "en":
            continue  # English intentionally stores only custom/fallback keys.
        missing = sorted(reference.keys() - table.keys())
        extra = sorted(table.keys() - reference.keys())
        if missing:
            errors.append(f"{language}: missing keys: {missing}")
        if extra:
            errors.append(f"{language}: extra keys: {extra}")
        for key in sorted(reference.keys() & table.keys()):
            expected = signature(tables["en"].get(key, reference[key]))
            actual = signature(table[key])
            if expected != actual:
                errors.append(
                    f"{language}: placeholder mismatch for {key!r}: "
                    f"expected {expected}, got {actual}"
                )
    for path, snippets in REQUIRED_SOURCE_SNIPPETS.items():
        source = path.read_text()
        for snippet in sorted(snippets):
            if snippet not in source:
                errors.append(f"{path.relative_to(ROOT)}: missing {snippet}")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"Localization validation passed for {', '.join(sorted(tables))}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
