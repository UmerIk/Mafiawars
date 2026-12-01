# Mafia Wars

The app displays as **Mafia Wars** on Android, iOS, macOS, Windows, Linux, and the web.

A Flutter social deduction game with online rooms, LiveKit voice, text chat, friends, and local pass-the-phone play. This repository contains the client application; The profile-stat recording function is provided as a standalone deployment module.

The current priority is implementing the new Figma UI. First, use this documentation to distinguish existing behavior, unfinished integrations, and release requirements.

## Documentation

- [Gameplay components](docs/GAMEPLAY_COMPONENTS.md) covers the two-sided Agent Briefing, the Agent Briefing toolbar icon, the Snitch’s private Mafia roster, night action panels, final-vote counts, chat permissions, the Elimination Decision dialog, and the Mafia and Civilians winning screens.
- [Authentication and dashboard](docs/AUTH_AND_DASHBOARD.md) covers Google accounts, iOS-only Apple sign-in and its release configuration, guest linking, shared glass overlays, and chat refresh.
- [Room membership and Agent Network](docs/ROOMS_AND_RELATIONSHIPS.md) covers dashboard departures, invite switching, live Agents Network status, and Firestore rollout.
- [Admin and Agent lobbies](docs/ROOM_LOBBIES.md) covers the Figma layouts, top spacing, microphone behavior, and manual readiness.
- [Figma icons](docs/FIGMA_ICONS.md) covers the launcher icon, shared asset catalog, and Flutter widget preview.
- [Shared UI and all four rows](docs/DESIGN_SYSTEM.md): reusable components, assets, responsive layouts, profiles, messages, room lobbies, briefing, and gameplay states.
- [Current project status](docs/PROJECT_STATUS.md): what exists, what is incomplete, priorities, and verification results.
- [Architecture and data](docs/ARCHITECTURE.md): modules, routes, rules, persistence, and service contracts.
- [Figma UI implementation plan](docs/UI_IMPLEMENTATION_PLAN.md): preparation, screen mapping, sequence, and acceptance checks.

Assessment date: **2026-11-25**. These documents describe inspected client code and local checks, not deployed Firebase/LiveKit health. All four main Figma rows have been implemented and visually reviewed through Chrome. Exact pixel-diff certification and remaining overlay/platform polish are documented as follow-ups. See the shared UI document for current behavior and limitations.

Room voice errors identify whether Firebase token setup, the voice connection, or microphone access needs attention. Tapping unmute reconnects if room voice just dropped. LiveKit uses WebRTC to request microphone permission when it starts capture.

## ElevenLabs narration

From the project root in zsh, enter your secret key at the hidden prompt and set your voice ID. This generates the phase recordings in `assets/narration/`. Rebuild the app to bundle them. The runtime uses the MP3s offline and displays captions if a clip is missing.

```zsh
read -rs 'ELEVENLABS_API_KEY?ElevenLabs API key: '
export ELEVENLABS_API_KEY
export ELEVENLABS_VOICE_ID='your-voice-id'
dart tool/generate_narration.dart
unset ELEVENLABS_API_KEY ELEVENLABS_VOICE_ID
```

To review the game's scripts without sending a request, run `dart tool/generate_narration.dart --list`. [ElevenLabs speech generation API](https://elevenlabs.io/docs/api-reference/text-to-speech/convert)

## Profile statistics

Profile dialogs read games played, Mafia wins, Citizen wins, and win rate from Firestore. Deploy the [match statistics function](docs/PROFILE_STATS.md) to credit completed online matches.

## Local development

1. Install Flutter with Dart compatible with `pubspec.yaml` and its dependencies. Flutter 3.44.8 / Dart 3.12.2 passed the original 32-test baseline with `google_fonts` 6.3.3. This font dependency requires at least Flutter 3.35 / Dart 3.9; an exact Flutter version is not pinned.
2. Run `flutter pub get`.
3. Configure Firebase for the intended environment. Android configuration exists at `android/app/google-services.json` (another copy exists at the root); iOS configuration exists at `ios/Runner/GoogleService-Info.plist`. Startup initializes Firebase with `lib/firebase_options.dart`; verify that these files target the intended project and bundle ID.
4. For online features, configure Google Firebase Authentication and the [iOS Apple provider](docs/AUTH_AND_DASHBOARD.md#ios-apple-sign-in-setup-and-verification), provide Firestore rules and indexes, and deploy or locate the `generateLiveKitToken` callable function. Its contract is documented in [Architecture](docs/ARCHITECTURE.md). Keep LiveKit signing credentials on the backend.
5. Android specifies compile SDK 36 and minimum SDK 24. Install the corresponding Android toolchain. iOS requires version 15.0 or later, matching the minimum supported by the installed Xcode 27.2 SDK. Apple targets require Xcode/CocoaPods, Firebase configuration, and microphone permissions.
6. Run `flutter devices`, then `flutter run -d <device-id>`.

iOS uses Flutter's Swift Package Manager integration, with CocoaPods for the WebRTC and LiveKit plugins, and Flutter's UIScene lifecycle integration.

There is no environment/flavor switch or Firebase emulator bootstrap in the app. Online calls use the configured Firebase project. Local in-person routes bypass the sign-in redirect, but startup still attempts Firebase initialization.

## Agent Network

Search by the beginning of an agent’s display name. Updated profiles support case-insensitive lookup. See the [name search and Firestore requirements](docs/ARCHITECTURE.md#agent-network-name-search).

## Verification

```sh
flutter analyze --no-pub
flutter test --no-pub
```

Run `flutter pub get` first on a fresh checkout. Device builds and real multiplayer/voice testing are separate checks. Current results and limitations are recorded in [Project status](docs/PROJECT_STATUS.md).

## Repository layout

```text
lib/main.dart           Startup and provider scope
lib/core/               Theme tokens, shared widgets, router
lib/features/auth/      Anonymous authentication and profiles
lib/features/lobby/     Dashboard, room entry, invite sheet
lib/features/game/      Online room data, rules, controllers, gameplay UI
lib/features/audio/     LiveKit, narration scripts, recorded audio playback
lib/features/social/    Friends, requests, direct messages, invites, presence
lib/features/in_person/ Local setup, role reveal, game and moderator modes
assets/images/          Logo, backgrounds, characters, avatars, unnamed assets
test/                   Unit and widget tests
Mafia Wars.fig          Local design archive; live Figma references documented in docs/
```

Android, iOS, macOS, Windows, Linux, and web scaffolds exist. This does not establish that every platform builds or supports every integration. Release branding, signing, App Check, platform setup, and backend authorization still need verification.

### Ghost voice

Eliminated agents hear the main room and can speak privately to other eliminated agents. See the [Ghost voice module](docs/GHOST_VOICE.md) for Firebase deployment and device testing.
