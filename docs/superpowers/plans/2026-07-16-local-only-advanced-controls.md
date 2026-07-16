# Local-Only Advanced Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build and verify a Simplified Chinese MacWake installation whose privileged charging, fan, and energy controls work securely on this Mac using a locally trusted signing certificate.

**Architecture:** A local build script creates or reuses one Keychain-backed code-signing identity, generates a git-ignored Swift signing requirement pinned to that certificate, builds all MacWake executables with independent local identifiers, embeds the LaunchDaemon, and signs the bundle inside-out. `ChargeLimitManager` exposes registration and XPC failures to the existing settings card instead of printing and discarding them.

**Tech Stack:** Swift 5.9, SwiftUI, Swift Package Manager, ServiceManagement `SMAppService`, NSXPCConnection, macOS Keychain, `codesign`, shell, Python 3 validation scripts.

---

## File map

- Create `Scripts/validate_local_build.py`: static and packaged-app validation for identifiers, helper plist, signatures, and certificate pinning.
- Create `Scripts/create_local_signing_identity.sh`: idempotently create or locate the local Keychain signing identity without exporting its private key.
- Create `Scripts/build_local.sh`: generate local-only configuration, build, package, sign, verify, and install the app.
- Create `Scripts/templates/LocalSigningConfiguration.generated.swift.example`: documents the generated constants without containing a real fingerprint.
- Modify `.gitignore`: exclude the real generated configuration and local signing metadata.
- Modify `Shared/MacWakeHelperProtocol.swift`: select original production identifiers normally and generated pinned identifiers in `MACWAKE_LOCAL_BUILD` builds.
- Modify `Sources/ChargeLimitManager.swift`: represent registration and XPC errors as observable state.
- Modify `Sources/MacWakeMenuView.swift`: display localized failure text and retry action.
- Modify `Resources/en.lproj/Localizable.strings`, `Resources/tr.lproj/Localizable.strings`, and `Resources/zh-Hans.lproj/Localizable.strings`: add the new status and failure messages.
- Modify `Scripts/validate_localizations.py`: require parity for the new messages and local build metadata.
- Modify `README.md`: document that the local build is machine-bound and how to rebuild it.

### Task 1: Add failing local-build contract tests

**Files:**
- Create: `Scripts/validate_local_build.py`

- [ ] **Step 1: Write the packaged-app validator**

Create a Python validator that accepts an optional app path and checks source contracts unconditionally:

```python
#!/usr/bin/env python3
from pathlib import Path
import plistlib
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
required = {
    "Scripts/build_local.sh": ["com.yjjc1.macwake", "MACWAKE_LOCAL_BUILD"],
    "Shared/MacWakeHelperProtocol.swift": ["kMacWakeMachServiceName", "kMacWakeCodeSigningRequirement"],
    ".gitignore": ["LocalSigningConfiguration.generated.swift"],
}

errors = []
for relative, needles in required.items():
    path = ROOT / relative
    if not path.exists():
        errors.append(f"missing {relative}")
        continue
    text = path.read_text()
    for needle in needles:
        if needle not in text:
            errors.append(f"{relative}: missing {needle}")

if len(sys.argv) == 2:
    app = Path(sys.argv[1])
    info = plistlib.loads((app / "Contents/Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != "com.yjjc1.macwake":
        errors.append("wrong local bundle identifier")
    daemon = app / "Contents/Library/LaunchDaemons/com.yjjc1.macwake.helper.plist"
    helper = app / "Contents/MacOS/MacWakeHelper"
    if not daemon.exists(): errors.append("missing LaunchDaemon plist")
    if not helper.exists(): errors.append("missing MacWakeHelper")
    verify = subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], capture_output=True)
    if verify.returncode: errors.append(verify.stderr.decode().strip())

if errors:
    print("\n".join(errors), file=sys.stderr)
    raise SystemExit(1)
print("local build validation passed")
```

- [ ] **Step 2: Run the validator and confirm it fails**

Run: `python3 Scripts/validate_local_build.py`

Expected: FAIL reporting missing `Scripts/build_local.sh` and missing generated-config ignore rule.

- [ ] **Step 3: Commit**

```bash
git add Scripts/validate_local_build.py
git commit -m "test: define local advanced-controls build contract"
```

### Task 2: Add certificate-pinned local identities

**Files:**
- Modify: `.gitignore`
- Create: `Scripts/templates/LocalSigningConfiguration.generated.swift.example`
- Modify: `Shared/MacWakeHelperProtocol.swift`
- Modify: `Helper/main.swift`
- Modify: `CLI/main.swift`

- [ ] **Step 1: Ignore generated secrets and metadata**

Add:

```gitignore
# Machine-local signing configuration; generated by Scripts/build_local.sh
Shared/LocalSigningConfiguration.generated.swift
.local-signing/
```

- [ ] **Step 2: Add a safe example configuration**

Create `Scripts/templates/LocalSigningConfiguration.generated.swift.example`:

```swift
// The real file is generated locally and must not be committed.
let kMacWakeLocalMachServiceName = "com.yjjc1.macwake.helper"
let kMacWakeLocalSigningRequirement =
    "certificate leaf = H\"LOCAL_CERTIFICATE_SHA1\" and " +
    "(identifier \"com.yjjc1.macwake\" or " +
    "identifier \"com.yjjc1.macwake.cli\" or " +
    "identifier \"com.yjjc1.macwake.helper.executable\")"
```

- [ ] **Step 3: Select production or local requirements at compile time**

Refactor `Shared/MacWakeHelperProtocol.swift` so the public constants remain the single interface:

```swift
#if MACWAKE_LOCAL_BUILD
public let kMacWakeHelperMachServiceName = kMacWakeLocalMachServiceName
public let kMacWakeCodeSigningRequirement = kMacWakeLocalSigningRequirement
#else
public let kMacWakeHelperMachServiceName = "com.jarvisit.macwake.helper"
public let kMacWakeCodeSigningRequirement =
    "anchor apple generic and certificate leaf[subject.OU] = \"6NK6D7LL79\" and " +
    "(identifier \"com.jarvisit.macwake\" or identifier \"macwake\" or identifier \"MacWakeHelper\")"
#endif
```

- [ ] **Step 4: Keep both XPC endpoints on the shared requirement**

Confirm `Helper/HelperService.swift`, `Sources/ChargeLimitManager.swift`, and `CLI/main.swift` all call `setCodeSigningRequirement(kMacWakeCodeSigningRequirement)` and all connections use `kMacWakeHelperMachServiceName`. Replace any remaining literal service names.

- [ ] **Step 5: Run the source contract test**

Run: `python3 Scripts/validate_local_build.py`

Expected: still FAIL only because `Scripts/build_local.sh` does not exist yet.

- [ ] **Step 6: Commit**

```bash
git add .gitignore Scripts/templates/LocalSigningConfiguration.generated.swift.example Shared/MacWakeHelperProtocol.swift Helper/main.swift CLI/main.swift
git commit -m "feat: support certificate-pinned local identities"
```

### Task 3: Create the local identity and signed build pipeline

**Files:**
- Create: `Scripts/create_local_signing_identity.sh`
- Create: `Scripts/build_local.sh`
- Test: `Scripts/validate_local_build.py`

- [ ] **Step 1: Implement idempotent identity creation**

`Scripts/create_local_signing_identity.sh` must:

1. Search the login Keychain for `MacWake Local Code Signing`.
2. Reuse it if it has a private key and Code Signing usage.
3. Otherwise generate a private key and self-signed certificate with Code Signing extended key usage, import it into the login Keychain, and ask macOS to trust it for code signing.
4. Print only the certificate SHA-1 and codesign identity; never print or export the private key or password.
5. Fail with an actionable message if Keychain access is denied.

- [ ] **Step 2: Generate the local Swift requirement**

In `Scripts/build_local.sh`, obtain the identity and write the ignored file atomically:

```bash
cat > Shared/LocalSigningConfiguration.generated.swift <<EOF
let kMacWakeLocalMachServiceName = "com.yjjc1.macwake.helper"
let kMacWakeLocalSigningRequirement =
    "certificate leaf = H\"${CERT_SHA1}\" and " +
    "(identifier \"com.yjjc1.macwake\" or identifier \"com.yjjc1.macwake.cli\" or " +
    "identifier \"com.yjjc1.macwake.helper.executable\")"
EOF
```

- [ ] **Step 3: Build all targets with the local compile flag**

Run SwiftPM with the generated file present:

```bash
swift build -c release -Xswiftc -DMACWAKE_LOCAL_BUILD
```

Expected: `MacWake`, `MacWakeHelper`, `MacWakeCLI`, and `MacWakeWidget` release products exist.

- [ ] **Step 4: Package the independent local app**

Create `MacWake-Local.app` with:

- `CFBundleIdentifier` = `com.yjjc1.macwake`
- `CFBundleLocalizations` containing `en`, `tr`, and `zh-Hans`
- helper at `Contents/MacOS/MacWakeHelper`
- CLI at `Contents/Helpers/macwake`
- LaunchDaemon at `Contents/Library/LaunchDaemons/com.yjjc1.macwake.helper.plist`
- LaunchDaemon `Label` and `MachServices` = `com.yjjc1.macwake.helper`
- `AssociatedBundleIdentifiers` = `com.yjjc1.macwake`

- [ ] **Step 5: Sign inside-out with explicit identifiers**

Use the same local identity for all components:

```bash
codesign --force --sign "$IDENTITY" --identifier com.yjjc1.macwake.cli Contents/Helpers/macwake
codesign --force --sign "$IDENTITY" --identifier com.yjjc1.macwake.helper.executable Contents/MacOS/MacWakeHelper
codesign --force --sign "$IDENTITY" --identifier com.yjjc1.macwake Contents/MacOS/MacWake
codesign --force --sign "$IDENTITY" --identifier com.yjjc1.macwake MacWake-Local.app
```

Sign the widget and Sparkle nested code before the main app, preserving their existing entitlements where applicable.

- [ ] **Step 6: Verify the package before installation**

Run:

```bash
codesign --verify --deep --strict MacWake-Local.app
python3 Scripts/validate_local_build.py MacWake-Local.app
```

Expected: both commands PASS; `codesign -dr -` shows the local certificate-pinned designated requirement.

- [ ] **Step 7: Commit**

```bash
git add Scripts/create_local_signing_identity.sh Scripts/build_local.sh Scripts/validate_local_build.py
git commit -m "build: add secure machine-local signing pipeline"
```

### Task 4: Surface helper registration failures in the UI

**Files:**
- Modify: `Sources/ChargeLimitManager.swift`
- Modify: `Sources/MacWakeMenuView.swift`
- Modify: `Resources/en.lproj/Localizable.strings`
- Modify: `Resources/tr.lproj/Localizable.strings`
- Modify: `Resources/zh-Hans.lproj/Localizable.strings`
- Modify: `Scripts/validate_localizations.py`

- [ ] **Step 1: Add a failing static assertion for visible errors**

Require these source strings in `Scripts/validate_localizations.py`:

```python
"Advanced Controls Setup Failed"
"Could not register the privileged helper."
"Try Again"
```

Run: `python3 Scripts/validate_localizations.py`

Expected: FAIL because the keys do not exist yet.

- [ ] **Step 2: Model failure explicitly**

Extend `HelperStatus` and store a safe message:

```swift
enum HelperStatus {
    case notInstalled
    case requiresApproval
    case ready
    case failed
}

@Published private(set) var helperErrorMessage: String?
```

In `install()`, clear the prior error, catch registration errors, set `.failed`, and return without overwriting it through `refreshStatus()`.

- [ ] **Step 3: Detect XPC failures without exposing sensitive details**

In the remote proxy error handler, set `.failed` and a localized generic message on the main actor while retaining the detailed error only in `Logger` output.

- [ ] **Step 4: Render a failure card and retry button**

Add a `.failed` case to the existing advanced-controls switch in `MacWakeMenuView.swift` with:

```swift
Text("Advanced Controls Setup Failed")
Text(chargeLimit.helperErrorMessage ?? String(localized: "Could not register the privileged helper."))
Button("Try Again") { chargeLimit.install() }
```

- [ ] **Step 5: Add exact translations**

Add the same keys to all localization tables. Simplified Chinese values:

```text
"Advanced Controls Setup Failed" = "高级控制设置失败";
"Could not register the privileged helper." = "无法注册高级控制后台助手。";
"Try Again" = "重试";
```

Provide natural English and Turkish values while preserving identical key sets.

- [ ] **Step 6: Run tests**

Run:

```bash
python3 Scripts/validate_localizations.py
swift build
```

Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add Sources/ChargeLimitManager.swift Sources/MacWakeMenuView.swift Resources/*.lproj/Localizable.strings Scripts/validate_localizations.py
git commit -m "fix: show advanced-controls setup failures"
```

### Task 5: Build, install, approve, and safely verify real control

**Files:**
- Modify: `README.md`
- Output: `MacWake-Local.app` (git-ignored build artifact)

- [ ] **Step 1: Build the signed local app**

Run: `./Scripts/build_local.sh`

Expected: Keychain may request user approval once; the script ends with signature and local-build validation passing.

- [ ] **Step 2: Install without overwriting unrelated apps**

Quit running MacWake test copies, remove only the prior `/Applications/MacWake-Local.app`, then copy the verified bundle to `/Applications/MacWake-Local.app`.

- [ ] **Step 3: Launch in Simplified Chinese**

Run:

```bash
open -a /Applications/MacWake-Local.app --args -AppleLanguages '(zh-Hans)'
```

Expected: settings show Simplified Chinese and “启用高级控制”.

- [ ] **Step 4: User approves the background service**

Click “启用高级控制”. Expected: macOS opens Login Items & Extensions or shows MacWake as requiring approval. Pause for the user to approve it; do not automate the approval.

- [ ] **Step 5: Verify the helper boundary**

After approval, confirm:

```bash
sudo launchctl print system/com.yjjc1.macwake.helper
log show --last 5m --predicate 'process == "MacWakeHelper" OR process == "MacWake"' --style compact
```

Expected: the service is registered, the helper answers version `4`, and no code-signing-requirement rejection appears.

- [ ] **Step 6: Perform a reversible charging-control test**

Read the current adapter state, request one short state change through the helper, confirm the reply is `true`, and immediately call `setAdapterEnabled(true)` in a `defer`/cleanup path. Do not test sustained force discharge or manual fan control.

Expected: both the test operation and restoration return success; final state is charging allowed.

- [ ] **Step 7: Verify persistence and localization**

Quit and relaunch the app. Confirm helper status remains ready, the advanced controls render, and the localization validator still passes.

- [ ] **Step 8: Document the local-only workflow**

Add README instructions covering:

```text
./Scripts/build_local.sh
open /Applications/MacWake-Local.app
```

State that the identity is machine-local, the private key is never committed, and another Mac must generate its own build.

- [ ] **Step 9: Final verification**

Run:

```bash
python3 Scripts/validate_localizations.py
python3 Scripts/validate_local_build.py /Applications/MacWake-Local.app
swift build
git status --short
```

Expected: all three verification commands PASS; Git shows only intentional README changes before commit and no generated signing configuration.

- [ ] **Step 10: Commit documentation**

```bash
git add README.md
git commit -m "docs: explain machine-local advanced-controls build"
```

### Task 6: User acceptance before GitHub publication

**Files:**
- Deliverable: verified `/Applications/MacWake-Local.app`
- Deliverable: clean local `main` history

- [ ] **Step 1: Hand the verified app to the user for normal use testing**

Ask the user to check charging limit controls, energy mode availability, menu behavior, and Chinese wording. Do not push yet.

- [ ] **Step 2: Resolve only acceptance-blocking defects**

For each reported defect, reproduce it, add a focused failing test where possible, apply the smallest fix, rerun Task 5 final verification, and commit separately.

- [ ] **Step 3: Confirm repository safety**

Run:

```bash
git status --short
git ls-files | rg 'LocalSigningConfiguration.generated|\.p12|MacWake-Secrets' && exit 1 || true
gh api repos/yjjc1/TT --jq '{full_name, visibility, size, default_branch}'
```

Expected: clean worktree, no private signing material tracked, and the destination repository state is known.

- [ ] **Step 4: Request explicit publication approval**

Only after the user confirms the installed app works, ask for final permission to push source commits to `yjjc1/TT`. Do not upload the local certificate, private key, or signed application bundle.

### Task 7: Migrate the local build to a direct LaunchDaemon

**Files:**
- Create: `Scripts/install_local_helper.sh`
- Modify: `Scripts/build_local.sh`
- Modify: `Shared/LocalSigningConfiguration.generated.swift.example`
- Modify: `Shared/MacWakeHelperProtocol.swift`
- Modify: `Sources/ChargeLimitManager.swift`
- Modify: `Scripts/validate_local_build.py`

- [ ] Add failing contracts for the direct service name, absolute helper path, root ownership, and XPC-based readiness.
- [ ] Generate `com.yjjc1.macwake.directhelper` as the local Mach service name.
- [ ] Install the signed helper and LaunchDaemon through one macOS administrator prompt.
- [ ] In local builds, stop using `SMAppService.status` as the readiness source.
- [ ] Bootstrap the direct daemon, verify XPC, briefly test fan control, and always restore automatic fan mode.
- [ ] Keep the original `SMAppService` implementation unchanged for non-local builds.
