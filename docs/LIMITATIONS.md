# Platform limitations and operating behavior

Version 1.1 supports imported audio clips in the app container's `Library/Sounds`. The app decodes a selected segment to 22,050 Hz mono 16-bit PCM WAV and caps it at 29 seconds to stay below the notification sound limit. Full-song background playback is not promised; the OS controls alarm sound repetition and may substitute a system sound if it cannot load a custom sound. Test a newly imported clip on the exact iOS/device with the screen locked. DRM-protected Apple Music/streaming tracks cannot be imported. File-provider content must first be accessible through Files; after conversion the saved clip works offline. Preview gain remains 15%, even for loud imported audio. Imported files are protected until first user authentication, so do not assume custom file availability before the first unlock after a restart. Existing alarms retain their previous sound until edited and saved.

| Capability | iOS 26+ AlarmKit | iOS 18–25 fallback |
|---|---|---|
| OS-scheduled alarm | AlarmKit, explicit authorization | Local notification, explicit authorization |
| Focus and silent mode | AlarmKit can override them | Normal notification settings apply; no bypass |
| Persistent system ringing | System-controlled | Not supported; short sound only |
| Challenge before system stop | Not enforceable | Not enforceable |
| Foreground challenge | Math, motion, memory, camera | Same |
| Programmatic hardware volume | Not used | Not used |
| System vibration configuration | iOS/user controlled | iOS/user controlled |

WakeForce does not keep an audio background mode alive to simulate an alarm. No private APIs, lock-screen hijacking, critical-alert entitlement, continuous camera/microphone activity, location tracking or background execution tricks are used. A stopped/suspended app cannot run its own audio or timers. System scheduling is delegated to the OS, which can still be affected by authorization, device power, OS bugs, signing validity and user actions. No app can guarantee waking a person.

Strict mode removes in-app snooze only. iOS can always offer stop controls. Force quit, uninstall, device shutdown, volume adjustments, revoked permission and signing expiration cannot be blocked. Emergency dismissal remains available even in strict mode and requires a deliberate text confirmation. Disabled/missed one-time alarms may remain visually enabled until handled in-app; consult OS state and test the actual schedule.

Sound previews use 15% app gain for four seconds; foreground alarms ramp from 15% toward a maximum of 70% app gain. These percentages are **not calibrated sound pressure levels** and do not guarantee hearing safety. Hardware volume, headphones, Bluetooth and routing determine output. Remove headphones, keep the phone away from ears, begin with low volume and stop if uncomfortable. System AlarmKit volume/escalation/haptics cannot be customized using the foreground audio APIs. The original bundled sound loops only inside the active app; the system controls its own sound lifecycle.

Weekly main alarms use local calendar rules. Fallback uses repeating calendar notification requests. DST gaps use next valid time in the app's estimate; verify travel and DST behavior on the target device. One-time alarms and backup/check/snooze requests use fixed dates. Backups cover the next occurrence only and are re-armed by saving/handling the alarm in-app; main weekly repeats do not require rearming. Wake-up checks are scheduled after completing a challenge, persisted locally, and cancellable from the dashboard. They indicate no physiological wake detection.

The notification fallback enforces a conservative 60-request cap to leave platform headroom. Multiple weekly alarms consume requests per repeat day. Large schedules may be rejected with a visible error. AlarmKit may reject requests due to its own OS limits. Scheduling/persistence changes span app storage and system APIs, so OS interruption can leave a partial update; re-save and verify in diagnostics after an error. Re-signing/reinstalling/restoring app data does not reconstruct previously accepted OS alarms automatically. Permission revocation does not automatically retry scheduling. No hidden fallback silently substitutes notifications for denied AlarmKit authorization.

Sleep duration is an opt-in, manually started interval ending at in-app completion. It is not HealthKit, a sleep-stage measurement or medical advice. History stores up to 2,000 events and 365 sleep intervals. System-only stops are not labeled completed. QR scanning requires usable camera access; motion requires a motion-capable device. Emergency dismissal provides an escape if a challenge cannot be completed. Memory controls use numbered cells and VoiceOver labels; Dynamic Type, system contrast and reduced motion are respected where applicable. Hardware and assistive-technology behavior requires physical-device acceptance testing.
