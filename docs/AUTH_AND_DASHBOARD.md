<!-- Created by Hamza Ali on 2026-11-27. -->
# Authentication and dashboard

| Module | Behavior |
| --- | --- |
| Google sign-in | Android, iOS, and macOS use the official Google plugin to get credentials. Web uses Firebase’s Google popup. Firebase resolves the same account UID, and the client loads its existing Firestore profile. New Google profiles start setup with a name from the Google account. |
| Guest accounts | A player still signed in as a guest can open their dashboard profile and choose **Link Google**. Firebase links the credential to the guest UID, preserving saved progress. A Google account already linked elsewhere triggers a conflict, and a signed-out anonymous UID has no Google identity to recover it. |
| Dashboard profile | Tapping the card opens the shared profile popup. The edit action opens the editor. **Save** returns to the dashboard. |
| Shared controls | Profile and invitation overlays use a clipped backdrop blur with Figma’s 10-radius glass setting and half-opacity burgundy fill. Active invites fill the available route. Disabled controls tint their icons, including brand artwork, with the disabled foreground. |
| Agent Network and chat | The dashboard shows empty agent slots when no friends are online. Agent Network and chat reconnect when their route is shown again, while active Firestore streams continue to receive updates. |

## Firebase configuration

Enable Google in the Firebase project, register the Android signing SHA-1 fingerprints, and download the updated Android `google-services.json` with OAuth client entries. The file currently in this workspace has an empty OAuth client list. For Apple platforms, configure the Google client and its reversed URL scheme. For web, configure the Firebase project and authorized domains. [Firebase Google sign-in setup](https://firebase.google.com/docs/auth/flutter/federated-auth) and [Android configuration](https://firebase.google.com/docs/auth/android/google-signin)

Verify that the deployed Firestore rules permit profile owners to write the optional `profileSetupComplete` field. Older profiles retain their existing setup detection until the profile is saved.
