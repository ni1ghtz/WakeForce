# Test report

Verified 2026-12-05. **15 tests passed, zero failures, zero skipped.** Release physical-device build, packaging and IPA verification succeeded. The downloaded IPA was independently verified on Windows and matched the CI SHA-256.

| Check | Result |
|---|---|
| Tested app/source commit | `03790aaab70c4d7d27131cebb81f8a1a8336eed1` |
| [Successful Actions run](https://github.com/ni1ghtz/WakeForce/actions/runs/47532218341) | All required steps passed |
| Xcode / SDK | Xcode 26.3 (17C529), iPhoneOS and iPhoneSimulator SDK 26.2 |
| Runner | macOS 15.8.2 |
| XCTest | 10 passed |
| XCUITest | 5 passed |
| Test destination | iPhone 17 Pro simulator, iOS 26.2, arm64 |
| Release destination | Generic physical iOS device, arm64, deployment target 18.0 |
| IPA ZIP and bundle | Valid `Payload/WakeForce.app`; ZIP CRC checks passed |
| Executable | 2,033,504-byte Mach-O executable, ARM64 CPU, physical iOS build platform |
| Executable permissions | Executable bit retained in IPA |
| Release cleanliness | No XCTest/Testing frameworks packaged |
| Permission declarations | AlarmKit, camera and motion usage descriptions present |
| Signing | Unsigned; no code-signature load command, entitlements or provisioning profile |
| Resources | All five PCM sounds, English/Arabic strings and privacy manifest present |
| Visual review | Arabic RTL dashboard, sound library screenshot and custom icon inspected |
| Windows checks | Resource checks, Python syntax checks, dummy-IPA rejection, archive/architecture/permissions/checksum checks passed |

SHA-256 of `WakeForce.ipa`:

```text
57be9245b039d1918603b096963e82041b9fad06ec5c3c9b56d75e186a9b5906
```

Local verified IPA: `C:\Users\Abdo\Documents\WakeForce\dist\WakeForce.ipa` (2,197,622 bytes). [Actual IPA/source artifact](https://github.com/ni1ghtz/WakeForce/actions/runs/47532218341/artifacts/15937697965). [Actual logs/results artifact](https://github.com/ni1ghtz/WakeForce/actions/runs/47532218341/artifacts/15937254082). Repository access is required because the repository is private; GitHub artifacts have finite retention.

Automated tests cover: one-time rollover; weekly matching; DST spring-forward gap; model bounds and QR validation; arithmetic correctness and diversity over 600 samples; persistence round trip and corruption; the weekday-rollover utility; editor cancellation; deliberate emergency dismissal; actual Arabic dashboard text and screenshot attachment; saving, editing and deleting a disabled alarm without requiring system authorization. Version 1.1 additionally tests real AVAudioConverter resampling/downmixing of a 40-second stereo WAV to a non-silent, mono 16-bit 22,050 Hz clip capped at 29 seconds; invalid offsets and path rejection; library save/reload/delete; and the sound picker/import control. They do not constitute an AlarmKit scheduling integration test on physical hardware.

Version 1.1 (build 2) passed its complete 15-test suite and device build. The version 1.0 baseline previously passed 11 tests. The final documentation-only commit records these results; app code and test code remain identical to the tested commit above. Optional certificate-based CI signing was configured but not exercised, since no signing secrets were supplied and the requested deliverable is unsigned.

`scripts/check_source.py` validates plists, resource existence, original audio format/duration, localization syntax and shared scheme. `scripts/verify_ipa.py` validates ZIP integrity, `Payload/WakeForce.app`, executable Mach-O type, arm64 CPU, physical iOS platform, privacy permission strings, expected resources and SHA-256. It rejects a simulator executable.

## Physical-device acceptance required

Importing MP3/M4A and file-provider/iCloud documents through the real Files picker, selecting a song segment on physical hardware, and locked-screen playback of imported sounds remain manual acceptance checks. The converter test uses real stereo PCM WAV input, not a mock, but does not establish support for every codec or DRM scheme.

No iPhone is connected to this Windows build session. The following cannot be truthfully reported as passed by simulator compilation: locked-screen audible delivery, AlarmKit authorization prompt and revocation, system-only stop behavior, exact Focus/silent handling, hardware volume and routing, Bluetooth/headphones, real vibration, motion sensor calibration, camera scanning under different lighting, reboot/first unlock, force quit, expired signing profile, VoiceOver use, travel/DST changes and battery effects. Test these before relying on the app. A successful CI build is not a production hardware acceptance certification.
