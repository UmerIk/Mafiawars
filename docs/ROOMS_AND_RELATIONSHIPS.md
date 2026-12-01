<!-- Created by Hamza Ali on 2026-11-27. -->
# Room membership and Agent Network

| Module | Behavior |
| --- | --- |
| Shared Flutter controls | Text fields constrain leading icons to 18 logical pixels. Popups share the 400-pixel Figma dialog shell. Bottom sheets use the 440-pixel Figma frame width, safe areas, and the existing sheet surface. The Flutter preview is named **Mafia Wars field and overlays**. |
| Agent Network | The dashboard and Requests tab show the number of pending requests the current account has never viewed on this device. Opening the visible Requests list marks those entries seen. Receipt keys include the request creation time so a later request from the same sender can appear unread. |
| Agent profiles | Agent Network and room player tiles share the profile dialog and live friendship stream. Existing friends show a Friends status. The send transaction checks the sender's friendship and the pending request so repeat sends cannot overwrite an existing request. |
| Online rooms | The user's `activeRoomId`, the room's `memberSlots` and player count, and the public player entry update together in Firestore transactions. A completed room retains membership for a rematch until the player leaves. The last player leaving deletes the room document. Join rejects empty room records, and old invitations are checked against their original room ID. |

## Firebase rollout

The client uses existing `users/{uid}`, `rooms/{roomId}`, and public player documents. Rules in the deployed project must allow the authenticated writer to update their own membership field and perform the existing room roster writes, including host transfer. Friend-request senders must be able to read their own friendship document and their own outgoing request document for the transaction checks. Recipients read and delete their incoming request on acceptance.

Old room rosters are read from the existing public-player subcollection the first time an updated client joins or leaves. The per-user guard covers memberships recorded by the updated client. Existing members can record a legacy lobby membership by rejoining its code. Enforcing single-room membership for older clients and already-running legacy rooms requires server rules that validate these fields and a server-side backfill. This workspace does not contain deployed Firestore rules.

The app rejects an empty legacy room when someone tries its code. Firestore does not cascade-delete subcollections, and no background room cleanup or age-based expiry is configured. The client counts any room with a current host roster entry as occupied.


## Dashboard and room switching

Entering the dashboard releases the membership tracked by `users/{uid}.activeRoomId`. The existing departure rules transfer the host, apply in-match disconnection and win checks, and delete the room document when its final seat is released. Membership written by older clients without the active room pointer needs a separate migration.

Joining validates the destination and releases the previous lobby or completed room in the same transaction. A live match requires confirmation tied to its room ID. A full, started, or invalid destination leaves the original membership intact. Both in-app invites and opened FCM notifications use the same join flow. Push senders must include `roomId` and `roomCode` in the notification's data payload. A cold-start invite is handled before dashboard departure. The Flutter preview is **Mafia Wars switch match confirmation**.

No scheduled worker or background presence writes are needed. A sudden app shutdown releases the tracked membership on the next dashboard visit. Deploy Firestore rules that allow the existing departure and destination join writes to occur together, and verify permissions against the deployed rules.


## Live Agents Network status

Friends and search results watch their profile status while visible in Agents Network. Green is **Online**, amber is **In game**, and gray is **Offline**. A lobby and completed results screen count as online. A member watching an unfinished match counts as in game.

The app writes `status` and the server timestamp `lastActive` on the user's own profile as state changes, and renews it once a minute in the foreground. Backgrounding the app attempts an immediate offline write. After an abrupt loss of internet or app closure, the Agents Network viewer shows Offline when two minutes have passed since the last valid server timestamp. This needs the existing access rules for friends' user profiles and does not write to room documents. The Flutter preview is **Mafia Wars Agents Network presence**.
