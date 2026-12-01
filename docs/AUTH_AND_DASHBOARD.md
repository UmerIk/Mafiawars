<!-- Created by Hamza Ali on 2026-11-27. -->
# Authentication and dashboard

| Module | Behavior |
| --- | --- |
| Google sign-in | Android, iOS, and macOS use the official Google plugin to get credentials. Web uses Firebase’s Google popup. Firebase resolves the same account UID, and the client loads its existing Firestore profile. New Google profiles start setup with a name from the Google account. |
| Apple sign-in | Only the native iOS app shows the Apple button. Firebase's native Apple provider presents the authorization sheet, requests name/email, and handles the nonce and credential exchange. Existing profiles and progress are restored by Firebase UID; new profiles continue to name/avatar setup. Missing names on repeat Apple authorizations use the existing generated agent-name fallback. Cancellation returns to sign-in without an error. A current anonymous account is linked to Apple, preserving its UID; account conflicts show an error rather than replacing the guest. |
| Guest accounts | A player still signed in as a guest can open their dashboard profile and choose **Link Google**. Firebase links the credential to the guest UID, preserving saved progress. A Google account already linked elsewhere triggers a conflict, and a signed-out anonymous UID has no Google identity to recover it. |
| Dashboard profile | Tapping the card opens the shared profile popup. The edit action opens the editor. **Save** returns to the dashboard. |
| Shared controls | Profile and invitation overlays use a clipped backdrop blur with Figma’s 10-radius glass setting and half-opacity burgundy fill. Active invites fill the available route. Disabled controls tint their icons, including brand artwork, with the disabled foreground. |
| Agent Network and chat | The dashboard shows empty agent slots when no friends are online. Agent Network and chat reconnect when their route is shown again, while active Firestore streams continue to receive updates. |

## Firebase configuration

Enable Google in the Firebase project, register the Android signing SHA-1 fingerprints, and download the updated Android `google-services.json` with OAuth client entries. The file currently in this workspace has an empty OAuth client list. For Apple platforms, configure the Google client and its reversed URL scheme. For web, configure the Firebase project and authorized domains. [Firebase Google sign-in setup](https://firebase.google.com/docs/auth/flutter/federated-auth) and [Android configuration](https://firebase.google.com/docs/auth/android/google-signin)

Verify that the deployed Firestore rules permit profile owners to write the optional `profileSetupComplete` field. Older profiles retain their existing setup detection until the profile is saved.

## iOS Apple sign-in setup and verification

The client uses the existing `firebase_auth` dependency; no additional plugin or client secret is needed. `ios/Runner/Runner.entitlements` includes `com.apple.developer.applesignin`, and Debug, Profile, and Release reference it through `CODE_SIGN_ENTITLEMENTS`.

Before device testing or release:

1. Enable **Sign in with Apple** for the Apple Developer App ID matching the Runner bundle ID (`com.devruptors.mafiawars`) and regenerate provisioning profiles if needed.
2. Enable **Apple** in Firebase Authentication's sign-in providers for the Firebase project used by `lib/firebase_options.dart` and `ios/Runner/GoogleService-Info.plist`. Follow the Firebase console's Apple provider configuration requirements; keep any private signing key on the service side. See [Firebase's Apple provider setup](https://firebase.google.com/docs/auth/ios/apple) and [Flutter native provider flow](https://firebase.google.com/docs/auth/flutter/federated-auth).
3. On a signed iOS device with an Apple ID, verify first authorization (including Hide My Email), name/avatar setup, sign-out and returning sign-in with saved progress, cancellation, and connection failures. Apple supplies a name only on first authorization and provides no profile photo; saved Firestore fields remain authoritative.
4. Confirm Android, web, and desktop builds show no Apple button. Repository calls also reject these platforms before starting authentication.

Automated coverage exercises the native-provider repository boundary, guest linking, profile restoration, controller retries/cancellation/concurrent requests, platform visibility, and setup/dashboard routing. Live Apple authorization, Developer account capabilities, provisioning, and Firebase console settings require device/environment verification.

Verification on 2026-12-01: all 24 authentication tests and focused authentication analysis passed. All 45 first-row UI tests passed using a temporary package configuration pointing to cached `google_fonts` 6.3.3, with project dependencies unchanged. The pinned 6.2.1 fails to compile with the installed Flutter 3.44.8 SDK. Project-wide analysis also reports an existing `CardTheme`/`CardThemeData` mismatch in `lib/core/theme/app_theme.dart`, along with existing lint warnings. A signed iOS build and live Apple authorization were not verified.
