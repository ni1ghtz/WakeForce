# WakeForce

Native SwiftUI iPhone alarm application. iOS 18+; built with Xcode 26+ and the iOS 26+ SDK. No dependencies, ads, accounts, subscriptions, analytics or backend. English and Arabic, including RTL; dark, light and system appearance. All sources and procedural artwork/audio are included.

**Verified build:** [Actions run 47532218341](https://github.com/ni1ghtz/WakeForce/actions/runs/47532218341), Xcode 26.3 / SDK 26.2, 15 tests passed. The real unsigned device IPA is saved locally at `dist/WakeForce.ipa`; [download the actual GitHub artifact](https://github.com/ni1ghtz/WakeForce/actions/runs/47532218341/artifacts/15937697965). See the [test report](docs/TEST_REPORT.md) for hashes, provenance and remaining physical-device acceptance checks. Successful compilation and simulator tests do not certify every hardware alarm behavior.

**Do not treat an unsigned IPA as directly installable.** Re-sign it using your sideloading tool and an Apple-issued identity/profile valid for your device. WakeForce does not bypass signing, security or system dismissal.

## Use

Version 1.1 adds **Siren** (the default for new alarms), **Reveille**, and an offline imported-audio library. Existing alarms keep their selected sounds. Open an alarm → **Sound & haptics → Sound → My audio → Import audio from Files**. Select an unprotected audio file, give it a name and choose the clip start. WakeForce decodes up to 29 seconds into mono 16-bit PCM WAV at 22,050 Hz in `Library/Sounds`, then selects the clip for that alarm. Return to the editor, use the reduced-gain preview if desired, and **Save** the alarm to schedule the new sound. Imported clips are also used by snooze, backup and wake-up checks.

MP3, M4A, WAV and other AVAudioFile-decodable inputs are supported; a supported file extension alone does not guarantee its codec is decodable. Streaming services and DRM-protected subscription downloads are not supported. Obtain an ordinary audio file through Files first. No upload or server is involved. Up to 20 clips can be saved; selected clips and clips referenced by an alarm cannot be deleted until another sound is selected. Only the chosen clip is retained; the original song is not copied in full. Imported audio and library metadata remain on-device and may be included in iOS backups.

1. Review onboarding and grant alarm permission. On iOS 26+, WakeForce uses AlarmKit. iOS 18–25 use local notifications with materially weaker delivery behavior.
2. Tap +, choose a time, repeat days, label and challenge. Math supports 1–20 randomized questions and three difficulty levels. Memory uses a randomized sequence; shake counts gentle motion; QR compares scanned content exactly against your locally saved target.
3. Configure snooze (1–30 minutes), strict mode, a wake-up check and a backup (0 disables each). Strict mode removes in-app snooze. The emergency flow requires typing `STOP` and records the outcome.
4. A backup is a system-scheduled **one-shot for the next occurrence**, not an indefinitely repeating chain. Saving, snoozing or completing a repeating alarm re-arms the backup for the next main occurrence. If you only stop alarms from system UI and never return, the main weekly schedule continues but future backup occurrences are not re-armed.
5. After in-app completion, a wake-up check is scheduled at the selected delay. Tap “I am awake” on the dashboard before it fires to cancel it. Otherwise it rings again. Repeating alarms continue separately.
6. Start a manual sleep log at bedtime. Completing a challenge ends it and records estimated duration. Statistics reflect in-app events, not proof of sleep or waking. System-only dismissals are not classified as successful challenges.

## Build from Windows

The repository includes a complete `WakeForce.xcodeproj`, shared scheme, tests and a GitHub Actions macOS workflow. Windows cannot run Xcode or compile an iOS binary locally.

```powershell
gh workflow run build.yml --repo ni1ghtz/WakeForce
gh run list --repo ni1ghtz/WakeForce --workflow build.yml
gh run watch RUN_ID --repo ni1ghtz/WakeForce --exit-status
gh run download RUN_ID --repo ni1ghtz/WakeForce --name WakeForce-iphone-arm64 --dir dist
python scripts/verify_ipa.py dist/WakeForce.ipa --report dist/verification.json
```

The workflow also runs on pushes to `main`. It selects the newest installed stable Xcode >=26, runs XCTest and XCUITest on an available iPhone simulator, builds a Release `arm64` app for `generic/platform=iOS`, puts the actual binary in `Payload/WakeForce.app`, creates a ZIP-format IPA, and verifies its Mach-O CPU and `LC_BUILD_VERSION` platform. It uploads `WakeForce-iphone-arm64` and `WakeForce-build-logs` (including `.xcresult`, SDK versions, build logs and test summary). Test failure prevents device packaging. No simulator binary or dummy archive is substituted.

`scripts/generate_project.py`, `generate_assets.py` and `localize.py` reproducibly regenerate the committed project, icon/sounds and translations with Python's standard library. Run `python scripts/check_source.py` for Windows-compatible resource checks. Full tests need Xcode. No Homebrew, package manager or paid dependency is needed.

## Optional signed CI

The default workflow is unsigned and needs no signing secrets. For a manually dispatched signed run, set these repository Actions secrets:

| Secret | Value |
|---|---|
| `IOS_CERTIFICATE_P12_BASE64` | Base64-encoded Apple signing certificate and private key |
| `IOS_CERTIFICATE_PASSWORD` | P12 password |
| `IOS_PROFILE_BASE64` | Base64-encoded matching development/ad hoc provisioning profile |
| `IOS_KEYCHAIN_PASSWORD` | Random temporary CI keychain password |
| `IOS_TEAM_ID` | Apple developer team ID |
| `IOS_SIGNING_IDENTITY` | Exact installed signing identity, e.g. Apple Distribution identity |
| `IOS_BUNDLE_ID` | App identifier matching that profile |

Dispatch with `signed=true`. The job imports into a temporary keychain, installs the supplied profile, uses manual signing, verifies the signature and exports entitlements to logs. Temporary signing files and keychain are removed in an always-run cleanup step. Do not commit credentials. This workflow does not purchase, create or renew Apple memberships or certificates. A distribution profile must permit the installation method/device; an App Store profile is not a sideloading profile.

## Installation

See [installation instructions](docs/INSTALLATION.md), [platform limitations](docs/LIMITATIONS.md), [test report](docs/TEST_REPORT.md), and [API verification](docs/API_VERIFICATION.md).

## Implementation

- `Models.swift`: validated Codable models, DST-aware next-occurrence calculation, randomized arithmetic, atomic file persistence.
- `AlarmScheduler.swift`: availability-gated AlarmKit, local notification fallback, persistent OS identifier ledger, explicit scheduling failures and capacity protection.
- `AppStore.swift`: main-actor app state, scheduling and completion flows, audio, notification routing, history and confirmation persistence.
- `WakeForceApp.swift`, `Challenges.swift`, `Settings.swift`: dashboard, editor, ringing and all challenges, AVFoundation QR scanner, Core Motion, diagnostics, statistics, safety and onboarding.
- Five original 12-second, mono 16-bit PCM alarm sounds are bundled for system delivery, including two insistent patterns; foreground playback can loop with controlled app gain. Preview stops after four seconds at 15% app gain. iOS controls actual hardware loudness. More insistent sounds do not override the system volume or guarantee waking.

App data is atomically saved in Application Support with protection until first authentication. No application network calls. iOS backups may include the data. A corrupt file is preserved and future writes are blocked rather than silently overwriting it. The OS alarm ledger is retained in UserDefaults, declared in the privacy manifest. QR content is neither executed nor opened as a URL.

## License

MIT for source. Original generated icon and audio are dedicated to the public domain under CC0. No third-party samples or imagery.
