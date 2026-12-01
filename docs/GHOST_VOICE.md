<!-- Created by Hamza Ali on 2026-12-01. -->
# Ghost voice

Living players publish and listen in the main LiveKit room. Killed and voted-out players listen to the main room and use a second, match-specific room to talk to other eliminated players. The shared speaker control mutes both rooms and narration. The Ghost microphone control toggles publishing in the Ghost room. The Ghost room closes on the local client when the match ends. A rematch requests fresh main-room publishing permissions.

## Deploy the Firebase functions

1. Copy [room_voice.ts](../firebase/room_voice.ts) into your Firebase project at `functions/src/room_voice.ts`.
2. Remove the original `export const generateLiveKitToken = onCall(…)` implementation from `functions/src/index.ts`. Keep your other function exports.
3. Add this line to `functions/src/index.ts`.

   ```typescript
   export {generateLiveKitToken, revokeEliminatedMainMic} from "./room_voice";
   ```

4. Reuse the existing `LIVEKIT_API_KEY` and `LIVEKIT_API_SECRET`. The `LIVEKIT_URL` secret for Mafia Wars is `wss://mafiawars-zgy5e1hx.livekit.cloud`. Use a current v2 version of `livekit-server-sdk`.
5. Run these commands from the Firebase project root.

   ```sh
   npm --prefix functions run lint
   npm --prefix functions run build
   firebase deploy --only functions:generateLiveKitToken,functions:revokeEliminatedMainMic
   ```

Deploy between matches, then release the Flutter update. The old function issued two-hour tokens. Allow those tokens to expire before relying on the new isolation guarantees for previously issued credentials. Match voice tokens require room membership. The built-in WebRTC test still uses its dedicated diagnostic room. The Ghost token also requires a killed or voted-out player in the active match. The Firestore trigger revokes main-room publishing on elimination even when the player does not open Ghost voice.

## Device check

Use three devices. Eliminate two players and confirm that each can hear the other Ghost and the living player. Confirm that the living player cannot hear either Ghost. Toggle the Ghost microphone and the speaker, and start a rematch to confirm that microphone publishing returns to the main room.
