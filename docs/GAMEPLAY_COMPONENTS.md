<!-- Created by Hamza Ali on 2026-11-28. -->
# Gameplay components

| Module | Behavior |
| --- | --- |
| Game chat | The glass bottom sheet uses the Figma Public, Mafia, and Ghost variants, including channel bubbles, avatars, composer, and Read Only footer. Locked channels remain visible. Eliminated players can read Public and their permitted Mafia chat, and can write in Ghost. A failed send retains the draft. [Ghost voice](GHOST_VOICE.md) uses the shared microphone control. |
| Agent cards | The fourth gameplay control uses the supplied full-color agent icon and opens Agent Briefing. See the **Mafia Wars gameplay controls** Flutter preview. Players can flip between their private role and the original team breakdown. Citizen uses the original Figma `Citizen01` portrait. |
| Lobby | Players join ready. Guests see the waiting status, and the host retains Start Game. Rematches reset returning players to ready. |
| Gameplay panels | Sunrise and action panels share the popup width of 400 logical pixels and shrink to fit smaller screens. Night actions and voting open panels only for eligible players. Spectators see the roster and timer, and vote eliminations appear on the roster. |
| Briefings | Agent Briefing shows the assigned role for 5 seconds and the role counts for the next 10 seconds, fading during the last second. The Sunrise countdown displays the Figma kill or no-kill outcome for 15 seconds and plays the recorded Sunrise announcement. |
| Departures and results | Leaving during a match marks the agent Disconnected. The final results reveal every assigned role. Back to lobby reopens the same room for the remaining members, who follow the shared room state. |
| Audio and feedback | Microphone and speaker states use the original Figma glyphs. The speaker button mutes room playback and narration without changing the microphone. Recorded narration keeps its position while muted. Phase recordings come from ElevenLabs and are bundled with the app. |

The audio, globe, and ghost glyphs were rasterized from their authored Figma layers. The Flutter Widget Previewer includes the Citizen card, game chat bubbles, Sunrise outcomes, and both winning screen variants. [Game chat bottom sheet in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=174-4879)


## Winning screen

`GameScreen` shows `GameResultsView` at match completion. The room’s published winner determines the heading and team order. The role reveal groups each agent by the existing faction rules, including the Snitch on Team Mafia. The roster includes disconnected players whose roles were revealed and displays an unavailable role separately when its reveal is missing. Back To Lobby uses the existing room return flow. [Winning screen in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=278-676)

The victory heading uses bundled Cinzel so it renders offline. The shared `MafiaPage` adds 16 logical pixels above screen content, beyond the top safe-area inset. The winning screen scrolls on short displays and has two Flutter previews, **Mafia Wars Civilians win** and **Mafia Wars Mafia win**.


## Snitch

Online rooms assign a Snitch at nine or more players.

The team breakdown shows separate counts for Mafia and Snitch. The Snitch shares the Mafia faction outcome. Town wins once the last actual Mafia member is eliminated, and the Snitch is excluded from the Mafia and Town headcounts used for parity.

During the timed briefing and in the toolbar dialog, the Snitch card shows actual Mafia members by name and avatar. The roster is captured at round start and saved only on the Snitch’s private role document. Rounds already underway when the client is updated may lack the roster. The Flutter preview is **Mafia Wars Snitch card**.


## Elimination Decision

After a vote eliminates an agent and the round continues into night, the **Final Decision** dialog shows the eliminated player with the jail overlay, the tally, and the names and avatars of the voters against them. It closes on the shared room deadline after five seconds. Tied votes and rounds that end the match follow their usual transitions. The Flutter preview is **Mafia Wars Elimination Decision**. [Elimination Decision in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=286-1336)

## Night actions and final voting

The night action panel uses the four Figma frames from UI/UX. It uses the game deadline for the countdown. Picking an agent highlights the local selection. Submit saves it, and a failed submission keeps the selection available for retry. The multiple Mafia variant marks teammates' submitted targets and shows the coordination instruction while another actual Mafia agent is alive. The private role document supplies the Mafia roster.

Final Vote shows up to four voter avatars per target. At five votes or more, the fourth avatar carries a badge showing the total beyond the first three. Five votes show `+2`.
