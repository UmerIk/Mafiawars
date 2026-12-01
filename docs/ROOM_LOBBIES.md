<!-- Created by Hamza Ali on 2026-11-30. -->

# Admin and Agent lobbies

Both lobbies start 16 logical pixels below the top safe-area inset. They share the room-code panel, invite and chat actions, scrollable three-column roster, and bottom voice toolbar. A tile shows the room host, your agent, or an open slot as appropriate. Occupied guest tiles display their current readiness. [Admin Lobby in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=51-2154) · [Agent Lobby in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=89-2801)

Guests choose **Mark As Ready** after joining and again for a rematch. The button shows **Ready** when the player record confirms the change. The admin can choose **Start Game** with at least five members once every guest is ready. The repository checks the roster and each readiness flag in the same Firestore transaction that starts the round.

The microphone starts enabled after a successful room connection and permission grant. Tap to mute or unmute. If connection setup fails, the microphone button can retry it. The speaker button mutes and restores remote voices and narration across the app, including when room voice is disconnected. The Flutter Widget Previewer includes **Mafia Wars Admin Lobby** and **Mafia Wars Agent Lobby**.
