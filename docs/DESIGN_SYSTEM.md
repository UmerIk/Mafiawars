<!-- Created by Hamza Ali on 2026-11-25. -->

# Shared UI implementation

The [Figma icon catalog](FIGMA_ICONS.md) documents the bundled glyphs and how shared controls render them.

The first-row implementation covers splash, Login A, profile creation/editing, dashboard, Agent Network, relationship dialogs, and the incoming-invitation sheet. The second row now covers Messages, New Chat, direct chat, host/player lobbies, and Agent Briefing. The third row adds the shared night-action/sunrise screen. The fourth row covers discussion, voting, final decision and eliminated-player states; the match-completion screen shows every assigned role; game-room invites use the shared Invite Friends dialog. Components were inspected through Chrome because the connected Figma API account could not read the file. This is not a completed automated pixel-diff certification.

## Foundations

Use `lib/core/widgets/design/design_components.dart` as the shared component import. Existing legacy theme tokens remain available to screens outside this migration.

| Source | Responsibility |
| --- | --- |
| `core/design/app_assets.dart` | Canonical artwork paths, avatar IDs, atlas labels and display order |
| `core/theme/app_colors.dart` | Existing palette plus named Figma swatches |
| `core/theme/app_gradients.dart` | Button, translucent burgundy, neon stroke, profile, rim-light and splash fills |
| `core/theme/app_effects.dart` | Button elevation, glow and field inset shading |
| `core/theme/app_typography.dart` | Bundled Inter styles for migrated UI; legacy Google Fonts styles remain |

`assets/fonts/Inter.ttf` is the official Inter variable font, bundled with its OFL license. The login character composition and dashboard join/create/in-person images were exported from Figma. Existing image filenames are unreliable: for example, `avatars_grid.png` contains room artwork. Always use `AppAssets` rather than inferring contents from filenames.

## Components

| Component | Configuration / behavior |
| --- | --- |
| `AppButton` | Primary, secondary, outlined, danger, success, disabled/loading, compact, leading/trailing content |
| `AppTextField` | Label, error, prefix/suffix, keyboard action, formatters, autofill |
| `AppSurface` | Independent gradient stroke, translucent fill, radius, shadow and optional tap |
| `AppIconButton` | Shared floating button appearance and accessible tooltip |
| `AgentAvatar` | Original 5×5 avatar atlas, existing asset paths, HTTPS image values, online/selected state and fallback |
| `ProfileHeader` | Avatar, name, optional subtitle, edit action |
| `AgentNetworkRow` | Profile action, optional subtitle/presence, configurable action button |
| `AppSegmentedControl` | Selection controlled by the caller; optional icons |
| `InviteFriendsDialog` | Searchable friend list, per-friend busy/sent states, retry; uses the existing invitation method |
| `AppSheet` | Safe-area-aware, height-constrained bottom-sheet shell |
| `AgentChip` | Target/vote selection, enabled state, voter avatars |
| `AgentRoleCard` | Artwork, title, role color, mission/victory text, supplied teammate widgets |
| `AgentBriefingCard` | Caller-controlled secret-role reveal and role counts |
| `AppFloatingControls` | Wrapping floating-action tray |
| `MafiaPage` | Artwork background, system/keyboard insets, scrollable content, phone-width limit on tablets |

Role cards, briefing cards and selection chips are shared presentation primitives; they do not change online game behavior. Backend eligibility, timers and role data remain owned by the existing features.

## Profile flow

Google sign-in loads the saved profile under the Firebase account UID. New Google profiles use their account name as a setup suggestion. See [Authentication and dashboard](AUTH_AND_DASHBOARD.md) for Firebase configuration.

After sign-in, `/profile_setup` asks for a name and avatar, then calls the existing `AuthController.updateProfile`. Empty names and names longer than 30 characters are rejected. A failed save keeps the draft and permits retry. The dashboard edit action opens `/profile_setup?edit=true` with the current user and returns after saving. No new Firestore field or repository method was introduced.

`profileSetupPendingProvider` prevents authentication redirects from skipping setup during sign-in. On restart, existing `avatar_N` values and custom names identify completed profiles; generated `Agent_...`, `Agent47`, and `Agent` defaults without a saved avatar are sent to setup. This is a compatibility heuristic using existing fields, not a backend completion flag.

## Data boundaries and known limitations

- Friend/request/profile UI uses existing repository streams/actions. Search has a cancellable debounce and ignores stale results; the repository's existing prefix-query behavior is unchanged.
- Dashboard friend previews use live friends. There are no invented streaks or per-role win totals; unknown dialog metrics use an em dash.
- Invitations display actual records and join using the existing room-code method. Decline is a local dismissal only: there is no backend decline/consume endpoint. Reopening can show the invitation again.
- The dashboard message shortcut opens `/chats`; the compose action opens `/new_chat`.
- Backend repositories, game rules, database models and security configuration were not changed.
- The live Figma UI/UX and Components pages were rechecked in Chrome for row two. Exact numeric verification of every effect and custom icon remains outstanding; shared styling centralizes subsequent corrections.

## Verification

`test/features/ui/first_row_ui_test.dart` covers 320-, 440- and 800-pixel layouts, larger text/keyboard insets, profile validation, save failure/retry, editing, pending setup routing and repeat-save prevention. It uses repository fakes and does not contact Firebase. Run:

```sh
flutter test --no-pub
flutter test --no-pub --dart-define=UI_PREVIEWS=true test/features/ui/first_row_ui_test.dart
```

The second command writes local review screenshots to `/tmp/mafia-first-row-previews`. Android debug APK compilation has been verified. Real-device behavior and deployed Firebase/voice integrations require separate verification. The first-row checkpoint passed 57 tests. After row two, the full suite passes 69 tests; analysis reports 52 existing legacy findings and no errors.


## Second row

Fresh Chrome references on 2026-11-25: file `T9Dqxoc5WduuS1vXwiZ87A`, UI/UX page, Chats List `48:959`, Chat screen `51:1995`, Admin Lobby `51:2154`, Agent Briefing game `133:1126`, and briefing card `197:764`. The frames use 440×956 layouts, 30-pixel margins, three-column room grids, and shared translucent surfaces.

- `PageHeader` and `AsyncFeedback` provide shared navigation and loading/error recovery layouts.
- `ChatContactRow`, `DirectMessageBubble`, and `ChatDateDivider` share friend identity, message colors, real timestamps and date grouping. No read receipts are invented because the message model has no receipt data.
- `RoomPlayerTile`/`RoomPlayersGrid` share avatar, host, own-player highlight, readiness, speaking and empty-slot presentation. Empty slots follow `slotIndex`; names truncate within accessible text scaling. Grids scroll on shorter phones; primary actions remain visible.
- `RoomCodePanel`, `RoomLobbyView`, and `RoomBriefingView` compose these widgets. The [updated lobbies](ROOM_LOBBIES.md) use the shared voice toolbar. The host can start once at least five members have joined and every guest is ready.
- `AppGradients.agentHighlight` and `briefing` centralize new fills. Avatars are clipped to circles; a zero-width `AppSurface` stroke now draws no border.

### Chat data and lifecycle

`chat_providers.dart` wraps the existing per-friend message/user streams in auto-disposed providers. The inbox derives its rows from current friends and their most recent stored message, orders by timestamp and stable ID, supports search, and offers retry for partially failed streams. Riverpod releases message subscriptions when dependencies or screens disappear.

There is no backend conversation-index endpoint. This compatibility implementation subscribes to existing histories for current friends while the inbox is visible; removed-friend conversations are not discoverable here and histories remain unbounded under the existing API. A scalable conversation index/pagination is future backend work.

New Chat searches actual friend records, replacing hardcoded sample IDs. The direct-chat composer rejects blank/repeat submissions, retains failed drafts, preserves edits made while a send is pending, and clears only a successfully sent draft. The list opens at recent messages while short conversations align with the top of the design. Errors leave retry available; Firestore may serve cached data using its existing behavior, but the UI does not claim a verified online/offline status.

### Agent Briefing

The shared first-night deadline reserves 15 seconds for Agent Briefing before Secret Attack. The role face is visible for the first 5 seconds. The card then flips to the team breakdown and fades during the last second. The gameplay toolbar reopens the same two-sided card. The private side watches the current player's assignment, and the public side uses the aggregate counts published at match start.

Microphone, speaker and leave controls delegate to the current audio service; disconnected players have disabled microphone controls and eliminated players use the Ghost microphone. The existing service's hardware audio-routing limitations remain. In-game channel chat retains its current drawer; its independent visual migration remains a follow-up.

### Second-row verification

`test/features/ui/second_row_ui_test.dart` exercises responsive layouts at 320×640, 440×956 and 800×1024, larger text/keyboard insets, search with real IDs, draft recovery, duplicate sends, host minimum/start/readiness, role privacy, actual countdown display, live inbox ordering, partial errors and subscription cleanup.

```sh
flutter test --no-pub --dart-define=UI_PREVIEWS=true test/features/ui/second_row_ui_test.dart
```

This writes local review images to `/tmp/mafia-second-row-previews`. Screenshots were visually compared against the current Chrome frames. Exact custom-icon matching and automated pixel-diff certification remain unverified. Real multiplayer/Firebase and hardware audio checks require devices and the deployed services.


## Third row: one gameplay screen with multiple states

Chrome UI/UX references rechecked on 2026-11-25: Secret Attack `155:2399`, Agent Protection `164:2731`, and Sunrise Briefing `167:3741`, with adjacent attack/disagreement, investigation and sunrise variants. These are states of the same screen rather than independent routes.

`NightGameView` composes `GamePhaseHeader`, `PhaseActionPanel`, configurable `AgentChip` targets, `SunriseOutcomeCard`, and the existing player grid. `GameFloatingControls` is shared with the initial Agent Briefing. `RoomRoleDialog` now lives in a separate file to keep shared controls independent of the briefing screen. Original avatar assets remain in use. Phase gradients live in `AppGradients`. Night target markers distinguish attack, protection, and investigation. The multiple Mafia panel shows teammates’ submitted choices separately from the local selection. Sunrise outcomes use the shared Figma icons and labels.

Night actions use a Riverpod controller scoped by room, phase and deadline. The UI preserves the existing eligibility: Mafia acts during `nightMafia`, Doctor during `nightDoctor`, Detective during `nightDetective`; eliminated agents cannot act, dead targets are excluded, and only Doctor can select themselves. A target tap updates the local draft, and Submit saves it. Failed writes keep the draft available for retry; pending writes cannot be duplicated. Targets disable at timer expiry. Actions go through the unchanged `GameRepository.submitPhaseAction` contract. Existing all-role reads are not used by the new UI; an investigation acknowledges submission without inventing a private investigation result.

Mafia selections from the existing actions stream are displayed only to a Mafia player during that phase. Divergent submitted targets show a coordination message. The UI does not claim that every living Mafia player has submitted: the current resolver counts submitted distinct targets, and backend enforcement remains unchanged.

Sunrise Briefing displays the night outcomes using the **Sunrise breifing dialogue** component’s kill and no-kill variants. The silent briefing lasts 15 seconds and advances automatically.

Narration still runs through the existing phase listener; available script text is shown inside the action panel. Host manual advance remains in the phase header's **Host controls** menu. The shared speaker control mutes playback for room voices and narration while the microphone remains a separate control. Eliminating a player mutes their microphone.

`test/features/ui/third_row_ui_test.dart` covers all six design variants at 320, 440 and 800 pixels, larger text and panel scrolling, action failure/retry/busy states, role/alive/self eligibility, timer expiry, host advance, missing/loading/error data, sunrise parsing, dismissal callbacks and phase-scoped state cleanup. Preview command:

```sh
flutter test --no-pub --dart-define=UI_PREVIEWS=true test/features/ui/third_row_ui_test.dart
```

Review images are written to `/tmp/mafia-third-row-previews`. The third-row checkpoint passed 81 tests. Static analysis has no errors and retains 52 legacy findings. Android debug APK compilation passes, with existing Kotlin migration warnings. Automated pixel-diff certification, real multiplayer and device audio remain unverified.


## Fourth row: discussion, final vote, and eliminated agents

The current Chrome references were rechecked on 2026-11-25: the final-vote selection frame `167:3180`, adjacent discussion variants, and the eliminated-player frame `133:1036`. `DayGameView` shares the phase header, voting panel, agent chips, and audio/chat controls with the other game screens.

`DayPlayersBoard` separates living agents from the eliminated roster, keeps slot order stable, shows current speakers, and scrolls on short screens or larger text. `PlayerStateAvatar` preserves the player's dynamic identity in grayscale and applies the original Figma blood or jail overlay according to `eliminationType`. Those two transparent PNGs were exported from their individual layers in Chrome at 4× and are catalogued as `AppAssets.eliminationBlood`/`eliminationJail`. The killed-player layer was `Crimson Blood Splatter Overlay 1`; the jailed layer was `image 5`. No composite screen screenshot is used as UI.

`AppGradients.discussion`, `finalVote` and `eliminatedVignette` centralize phase fills and the full-screen eliminated-player effect. `MafiaPage.backgroundOverlay` allows that effect without intercepting input. The shared player tile shows distinct `KILLED`/`ELIMINATED` labels and highlights only living local players. Eliminated players use the Ghost microphone. Readiness is unavailable, and chat eligibility remains owned by the drawer and repository.

### Actions

Readiness calls `toggleReadyToVote`; votes call `submitDayVote`. Both use phase/deadline-scoped Riverpod state, retain prior successful selections on a failed replacement, offer retry, and prevent duplicate pending submissions. Vote targets exclude self and eliminated agents, voting disables at deadline, and eliminated agents see read-only vote states. Voter avatars use actual existing vote records. Host manual advance remains available in the header menu.

When the backend resolves voting, it updates the roster and advances the phase automatically. Spectators follow the roster and phase timer while eligible players see the voting panel.

### Verification

`test/features/ui/fourth_row_ui_test.dart` covers responsive discussion and voting, larger text, readiness and vote retries, eligibility, eliminated audio controls, the role roster, and stream errors.

```sh
flutter test --no-pub --dart-define=UI_PREVIEWS=true test/features/ui/fourth_row_ui_test.dart
```

Review screenshots are written to `/tmp/mafia-fourth-row-previews`. The complete suite passes 94 tests. Analysis reports no errors and 52 existing legacy findings. Android debug APK compilation is verified; existing Kotlin migration warnings remain. Exact pixel-diff certification, deployed multiplayer/security and device audio routing remain unverified.
