<!-- Created by Hamza Ali on 2026-11-27. -->
# Figma icons

The app's icon catalog comes from the original vector layers in the [Mafia Wars Figma design](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars). The bundled 4× PNGs were rasterized from the vector paths in the workspace's `Mafia Wars.fig` archive. Filenames match their source layers, with the Figma namespace prefix removed.

| Module | Icon usage |
| --- | --- |
| Shared UI | `AppGlyph` declares the bundled assets and `AppIcon` applies the parent icon size and tint. `AppIconButton`, `AppButton`, segmented controls, and badges share the renderer. |
| Authentication and profiles | Original Google and Apple artwork, back navigation, agent name, avatar shuffle, and edit actions. |
| Lobby, friends, and messages | Original people, search, invite, chat, compose, and send glyphs. |
| Online rooms and gameplay | Original navigation, room code copy, chat, role visibility, success, and host controls. |
| In-person play and audio diagnostics | Shared navigation, profile, status, and action glyphs. Audio mode, microphone actions, and count increments use text where a corresponding export was unavailable. |

The Google and Apple marks retain their original gradient colors. The shared renderer tints the monochrome exports to match each control's context. Use an icon from the catalog or export the corresponding layer from Figma and add it to the catalog. Use a visible action label where the design asset is unavailable.

The current Chrome Figma session showed additional icons for day/night, audio, and game controls. The live archive export stalled, so the assets in this pass come from the local Figma archive. Phase headings and audio statuses carry those meanings in text.

Run `flutter widget-preview start` with a Flutter SDK that includes the Widget Previewer and select **Figma icon catalog**. [Flutter Widget Previewer](https://docs.flutter.dev/tools/widget-previewer)


## Launcher icon

The 512 × 512 App Icon frame on the Components page was exported through Chrome at 2×. The platform resources use resized copies of that export for Android, iOS, macOS, Windows, and web. Web maskable icons include a protective margin for launcher cropping. [App Icon in Figma](https://www.figma.com/design/T9Dqxoc5WduuS1vXwiZ87A/Mafia-Wars?node-id=217-808)
