# Test report

Initial status: Windows resource checks pass. Xcode compilation, XCTest and XCUITest must be validated on the macOS workflow; final run results will be recorded here after execution.

Automated tests cover: one-time rollover; weekly matching; DST spring-forward gap; model bounds and QR validation; arithmetic correctness and diversity over 600 samples; persistence round trip and corruption; backup midnight/week rollover; editor cancellation; deliberate emergency dismissal; Arabic dashboard launch and screenshot attachment.

`scripts/check_source.py` validates plists, resource existence, original audio format/duration, localization syntax and shared scheme. `scripts/verify_ipa.py` validates ZIP integrity, `Payload/WakeForce.app`, executable Mach-O type, arm64 CPU, physical iOS platform, privacy permission strings, expected resources and SHA-256. It rejects a simulator executable.

## Physical-device acceptance required

No iPhone is connected to this Windows build session. The following cannot be truthfully reported as passed by simulator compilation: locked-screen audible delivery, AlarmKit authorization prompt and revocation, system-only stop behavior, exact Focus/silent handling, hardware volume and routing, Bluetooth/headphones, real vibration, motion sensor calibration, camera scanning under different lighting, reboot/first unlock, force quit, expired signing profile, VoiceOver use, travel/DST changes and battery effects. Test these before relying on the app. A successful CI build is not a production hardware acceptance certification.
