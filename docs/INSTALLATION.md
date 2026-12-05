# Install on an iPhone from Windows

1. Obtain `WakeForce.ipa` from the successful Actions run's `WakeForce-iphone-arm64` artifact or local `dist/` folder. Compare its SHA-256 with the verification report.
2. Use your chosen Windows sideloading/signing tool to re-sign this unsigned IPA using your Apple identity and a provisioning profile valid for your device. Use its documented installation flow. No sideloading service, account or credential is embedded in WakeForce.
3. Preserve the app's bundle resources, permissions and privacy manifest when re-signing. The default bundle identifier is `com.wakeforce.wakeforce`; your signing tool may need a unique identifier matching your profile. This app has no extension, app group, push notification entitlement or critical-alert entitlement.
4. Trust the developer profile in iPhone Settings if iOS requests it. Enable Developer Mode if your installation method requires it. Follow the device's prompts; do not bypass protections.
5. Launch, grant alarm authorization on iOS 26+ (notification authorization on older versions), create a real alarm 2–3 minutes ahead, lock the phone and verify delivery. Test silent mode, Focus, audio routing and backup behavior separately. Camera permission is requested only when scanning.
6. Renew/re-sign before your provisioning expires. An expired or revoked profile can prevent app use. We cannot promise alarm operation after signing expiration, revocation or OS changes. Keep an independent alarm until testing is complete.

An unsigned IPA is a packaging artifact, not proof that Apple will allow installation. There is no legitimate way to install arbitrary unsigned executable code on a stock iPhone. No paid service is necessary for the unsigned GitHub Actions compilation; available Actions quota depends on your GitHub account. The project does not enable paid billing.
