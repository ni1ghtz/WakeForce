# Official API references

Reviewed 2026-12-05 against Apple's live documentation. SDK selection is recorded in each CI run; no claim is made that Windows supplies an iOS SDK.

- [AlarmKit overview](https://developer.apple.com/documentation/alarmkit): system alarm framework, introduced in iOS 26.
- [Apple scheduling sample](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit): authorization, `NSAlarmKitUsageDescription`, fixed/relative schedules, weekly `Locale.Weekday`, observation. Apple says alarms can override Focus and silent mode. Countdown presentations require a widget extension; WakeForce uses alarm-only presentations and no countdown UI.
- [AlarmManager](https://developer.apple.com/documentation/alarmkit/alarmmanager): `schedule`, throwing `alarms` getter, `cancel`, `alarmUpdates` and authorization.
- [Alarm configuration factory](https://developer.apple.com/documentation/alarmkit/alarmmanager/alarmconfiguration/alarm(schedule:attributes:stopintent:secondaryintent:sound:)): alarm schedule and bundled alert sound.
- [Alarm presentation](https://developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct): system stop controls. The original iOS 26 stop-button initializer remains available but is deprecated in newer SDKs. WakeForce uses it for iOS 26.0 compatibility; no assumption that its custom stop text overrides current system UI.
- [ActivityKit AlertSound](https://developer.apple.com/documentation/activitykit/alertconfiguration/alertsound): `.named` bundle resource sounds.
- [UNNotificationSound](https://developer.apple.com/documentation/usernotifications/unnotificationsound): supported PCM formats and custom sound duration under 30 seconds; WakeForce assets are 12 seconds.
- [Apple AlarmKit session](https://developer.apple.com/videos/play/wwdc2025/230/): named sounds may reside in the main bundle or the data container's `Library/Sounds`. Version 1.1 uses that documented location for imported clips, passes their filename to AlarmKit and UserNotifications, and resolves the same file for foreground playback. Import uses native AVAudioFile and AVAudioConverter, with a 29-second output cap; no DRM bypass or streaming integration is used.
- [Xcode SDK support](https://developer.apple.com/xcode/system-requirements/): current SDK/host matrix. Workflow requires installed stable Xcode >=26 and fails explicitly if unavailable.
- [App Store minimum SDK requirement](https://developer.apple.com/support/upcoming-requirements/requirement-20260428a/): Xcode 26/iOS 26 SDK requirement for App Store Connect uploads effective April 28, 2026. Sideloading is a separate signing/distribution flow; this project targets deployment iOS 18 while linking with a current SDK.

No system-volume setter, background challenge enforcement, Focus detection, silent-switch detection or ability to disable the system stop control is claimed.
