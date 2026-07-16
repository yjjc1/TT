# Simplified Chinese Localization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add complete Simplified Chinese application localization that follows the macOS preferred language while preserving English and Turkish.

**Architecture:** Extend the existing `Localizable.strings` system with a `zh-Hans` table, keep English source strings as keys, and route the small number of dynamic user-facing strings through `String(localized:)`. Add a standard-library validation script so localization key parity, syntax, and format placeholders can be checked independently of the UI.

**Tech Stack:** Swift 5.9, SwiftUI, WidgetKit, Foundation localization bundles, legacy `.strings` files, Python 3 standard library, Swift Package Manager

---

## File Map

- Create `Scripts/validate_localizations.py`: validates `.strings` syntax, key parity, and printf placeholder compatibility.
- Create `Resources/zh-Hans.lproj/Localizable.strings`: complete Mainland Chinese application translation.
- Modify `Resources/en.lproj/Localizable.strings`: add English fallback values for any new dynamic format keys.
- Modify `Resources/tr.lproj/Localizable.strings`: add Turkish fallback values for any new dynamic format keys so existing localization remains complete.
- Modify `build.sh`: declare `zh-Hans` in the hand-built application bundle metadata.
- Modify `Sources/MacWakeMenuView.swift`: localize alert titles and human-readable durations that currently pass through runtime `String` values.
- Modify `Sources/DynamicIslandWindow.swift`: localize screen-on duration text built through interpolation.

### Task 1: Add a localization validation harness

**Files:**
- Create: `Scripts/validate_localizations.py`

- [ ] **Step 1: Create the validation script**

The script must use `plutil -convert json -o -` to parse each `Resources/*.lproj/Localizable.strings`, use `tr` as the current complete reference table, and compare placeholder signatures by argument index and conversion type. Its core behavior is:

```python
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
```

- [ ] **Step 2: Run the validator and confirm the missing-language failure**

Run: `python3 Scripts/validate_localizations.py`

Expected: exit status 1 containing `missing Resources/zh-Hans.lproj/Localizable.strings`.

- [ ] **Step 3: Commit the harness**

```bash
git add Scripts/validate_localizations.py
git commit -m "test: add localization validation"
```

### Task 2: Add the complete Simplified Chinese table

**Files:**
- Create: `Resources/zh-Hans.lproj/Localizable.strings`

- [ ] **Step 1: Create the Chinese table from the complete key set**

Use every key in `Resources/tr.lproj/Localizable.strings`, in the same section order, with concise Mainland Chinese values. The file header and representative formatting must be:

```text
/* MacWake — Simplified Chinese localization. Keys are the English source strings. */

/* Tabs */
"Session" = "会话";
"History" = "历史";
"Hardware" = "硬件";
"Monitor" = "监控";
"Settings" = "设置";

/* Formatted strings: preserve argument indexes and conversion types. */
"DRAIN_BODY_FMT" = "电量在 %2$d 分钟内下降了 %1$d%%。当前电量：%3$d%%。";
"TEMP_REACHED_FMT" = "电池温度已达到 %.1f°C。";
```

Translate all remaining keys rather than copying Turkish or leaving English values. Preserve product names, technical abbreviations, printf placeholders, `%%`, and units according to the approved design.

- [ ] **Step 2: Parse the new strings file**

Run: `plutil -lint Resources/zh-Hans.lproj/Localizable.strings`

Expected: `Resources/zh-Hans.lproj/Localizable.strings: OK`.

- [ ] **Step 3: Run the validator**

Run: `python3 Scripts/validate_localizations.py`

Expected: exit status 0 and `Localization validation passed for en, tr, zh-Hans.`

- [ ] **Step 4: Commit the translation table**

```bash
git add Resources/zh-Hans.lproj/Localizable.strings
git commit -m "feat: add Simplified Chinese translations"
```

### Task 3: Localize dynamic strings that bypass the table

**Files:**
- Modify: `Sources/MacWakeMenuView.swift`
- Modify: `Sources/DynamicIslandWindow.swift`
- Modify: `Resources/en.lproj/Localizable.strings`
- Modify: `Resources/tr.lproj/Localizable.strings`
- Modify: `Resources/zh-Hans.lproj/Localizable.strings`

- [ ] **Step 1: Add localized format keys for runtime durations**

Add these keys to all three localization tables, with matching placeholders:

```text
/* English */
"DURATION_HM_FMT" = "%1$dh %2$dm";
"DURATION_M_FMT" = "%dm";
"SCREEN_TIME_HM_FMT" = "%1$dh %2$dm on screen";
"SCREEN_TIME_M_FMT" = "%dm on screen";

/* Turkish */
"DURATION_HM_FMT" = "%1$dsa %2$ddk";
"DURATION_M_FMT" = "%ddk";
"SCREEN_TIME_HM_FMT" = "Ekran açık: %1$dsa %2$ddk";
"SCREEN_TIME_M_FMT" = "Ekran açık: %ddk";

/* Simplified Chinese */
"DURATION_HM_FMT" = "%1$d 小时 %2$d 分钟";
"DURATION_M_FMT" = "%d 分钟";
"SCREEN_TIME_HM_FMT" = "亮屏 %1$d 小时 %2$d 分钟";
"SCREEN_TIME_M_FMT" = "亮屏 %d 分钟";
```

- [ ] **Step 2: Route runtime strings through localization**

Apply these exact patterns:

```swift
title: String(localized: "High Battery Temperature")
title: String(localized: "Plugged In All Day")
```

```swift
return String(
    format: String(localized: "DURATION_HM_FMT"),
    hours,
    minutes
)
```

```swift
return String(format: String(localized: "DURATION_M_FMT"), minutes)
```

```swift
Text(h > 0
    ? String(format: String(localized: "SCREEN_TIME_HM_FMT"), h, m)
    : String(format: String(localized: "SCREEN_TIME_M_FMT"), m))
```

Do not change existing model strings or WidgetKit calls that already use `String(localized:)` or a typed localized initializer. Do not localize internal state names, SF Symbol identifiers, app-group identifiers, device port names, units-only values, or analytics keys.

- [ ] **Step 3: Audit remaining user-visible literals**

Run:

```bash
rg -n 'Text\([^"].*\?.*"[A-Za-z]|title: "[A-Za-z]|return "[0-9$({A-Za-z].*(h|m|on screen)' Sources Widget --glob '*.swift'
```

Expected: every remaining match is either an internal value, a typed SwiftUI localization key, or explicitly converted to `String(localized:)`; document any intentional exceptions in the commit message body.

- [ ] **Step 4: Run localization checks and compile**

Run:

```bash
plutil -lint Resources/*.lproj/Localizable.strings
python3 Scripts/validate_localizations.py
swift build
```

Expected: every `.strings` file reports `OK`, validator exits 0, and Swift build exits 0.

- [ ] **Step 5: Commit dynamic localization fixes**

```bash
git add Sources/MacWakeMenuView.swift Sources/DynamicIslandWindow.swift Resources
git commit -m "fix: localize dynamic MacWake interface text"
```

### Task 4: Register Simplified Chinese in app bundle metadata

**Files:**
- Modify: `build.sh`

- [ ] **Step 1: Add the supported localization**

Update `CFBundleLocalizations` to contain:

```xml
<array>
    <string>en</string>
    <string>tr</string>
    <string>zh-Hans</string>
</array>
```

Keep `CFBundleDevelopmentRegion` set to `en`. Do not add a custom language preference.

- [ ] **Step 2: Verify metadata and generic resource-copy behavior**

Run:

```bash
rg -n -A8 'CFBundleLocalizations' build.sh
rg -n 'for lproj in Resources/\*.lproj' build.sh
```

Expected: metadata lists `en`, `tr`, and `zh-Hans`, and both existing generic loops remain present for the application and widget resource bundles.

- [ ] **Step 3: Commit bundle metadata**

```bash
git add build.sh
git commit -m "build: register Simplified Chinese localization"
```

### Task 5: Final verification

**Files:**
- Verify only; no planned source changes

- [ ] **Step 1: Run repository checks from a clean state**

Run:

```bash
git diff --check
plutil -lint Resources/*.lproj/Localizable.strings
python3 Scripts/validate_localizations.py
swift build
git status --short
```

Expected: no whitespace errors; every localization reports `OK`; validator and build succeed; status is clean.

- [ ] **Step 2: Verify resource staging without signing or installing**

Run:

```bash
rm -rf /tmp/MacWake-localization-check
mkdir -p /tmp/MacWake-localization-check/main /tmp/MacWake-localization-check/widget
for lproj in Resources/*.lproj; do cp -R "$lproj" /tmp/MacWake-localization-check/main/; done
for lproj in Resources/*.lproj; do cp -R "$lproj" /tmp/MacWake-localization-check/widget/; done
find /tmp/MacWake-localization-check -path '*zh-Hans.lproj/Localizable.strings' -print
```

Expected: one Chinese strings path under `main` and one under `widget`.

- [ ] **Step 3: Inspect the final commit range**

Run:

```bash
git log --oneline 00827cb..HEAD
git diff --stat 00827cb..HEAD
```

Expected: focused commits for validation, translation, dynamic strings, and bundle metadata, with no unrelated files.

- [ ] **Step 4: Record runtime QA limitation or evidence**

If an unsigned local app bundle can be launched safely, run it with Simplified Chinese preferences and inspect onboarding, tabs, settings, Dynamic Island, widget metadata, and representative alerts. Otherwise report that compile/resource verification passed and that signed runtime UI QA remains for the publisher; do not run `build.sh`, overwrite `/Applications/MacWake.app`, or use the repository owner's signing identity.
