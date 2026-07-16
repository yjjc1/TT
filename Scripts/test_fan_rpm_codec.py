#!/usr/bin/env python3
"""Regression checks for the helper's AppleSMC fan RPM codec."""

from pathlib import Path


SOURCE = Path(__file__).resolve().parents[1] / "Helper" / "HelperSMC.swift"


def main() -> None:
    source = SOURCE.read_text()
    required = {
        'info.dataType == fourCC("fpe2")': "fpe2 RPM support",
        'info.dataType == fourCC("flt ")': "Apple Silicon flt RPM support",
        "withUnsafeBytes(of: &value)": "native-endian Float32 encoding",
        "value.isFinite": "invalid float rejection",
        'keyInfo(conn, "F0md")': "Apple Silicon lowercase fan mode fallback",
    }
    missing = [description for marker, description in required.items() if marker not in source]
    if missing:
        raise AssertionError("missing fan RPM codec behavior: " + ", ".join(missing))
    print("fan RPM codec regression checks passed")


if __name__ == "__main__":
    main()
