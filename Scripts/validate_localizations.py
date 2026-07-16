#!/usr/bin/env python3
import json
import re
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
RESOURCES = ROOT / "Resources"
FORMAT = re.compile(
    r"%(?:(?P<position>\d+)\$)?"
    r"[-+ #0']*(?:\d+|\*)?(?:\.(?:\d+|\*))?"
    r"(?:hh|h|ll|l|q|L|z|t|j)?(?P<type>[@diuoxXfFeEgGaAcCsSp])"
)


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


def main() -> int:
    paths = sorted(RESOURCES.glob("*.lproj/Localizable.strings"))
    tables = {path.parent.stem: load_table(path) for path in paths}
    errors: list[str] = []
    if "zh-Hans" not in tables:
        errors.append("missing Resources/zh-Hans.lproj/Localizable.strings")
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
            expected = signature(reference[key])
            actual = signature(table[key])
            if expected != actual:
                errors.append(
                    f"{language}: placeholder mismatch for {key!r}: "
                    f"expected {expected}, got {actual}"
                )
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"Localization validation passed for {', '.join(sorted(tables))}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
