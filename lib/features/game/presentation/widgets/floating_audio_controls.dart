import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/app_icon.dart';
import '../../../audio/providers/audio_providers.dart';

class FloatingAudioControls extends ConsumerWidget {
  final VoidCallback? onDisconnect;

  const FloatingAudioControls({super.key, this.onDisconnect});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMutedAsync = ref.watch(isMicMutedProvider);
    final isConnectedAsync = ref.watch(isAudioConnectedProvider);
    final isMuted = isMutedAsync.value ?? false;
    final isConnected = isConnectedAsync.value ?? false;
    final output = ref.watch(appAudioOutputProvider);
    final audioService = ref.watch(liveKitAudioServiceProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1F2833).withOpacity(0.95),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0xFFFF1E56).withOpacity(0.4)),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // MIC MUTE / UNMUTE BUTTON
          IconButton(
            icon: Text(isMuted ? 'Unmute' : 'Mute',
                style: TextStyle(
                    color: isMuted ? Colors.redAccent : Colors.white)),
            style: IconButton.styleFrom(
              backgroundColor: isMuted
                  ? Colors.redAccent.withOpacity(0.2)
                  : const Color(0xFF0B0C10),
            ),
            onPressed: !isConnected
                ? null
                : () async {
                    try {
                      await audioService.toggleMicrophone();
                    } catch (error, stack) {
                      debugPrint('Could not update microphone: $error\n$stack');
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Could not update the microphone.')),
                        );
                      }
                    }
                  },
            tooltip: isMuted ? 'Unmute Microphone' : 'Mute Microphone',
          ),
          const SizedBox(width: 12),

          // LOCAL AUDIO OUTPUT TOGGLE
          IconButton(
            icon: Text(
              output.muted ? 'Unmute audio' : 'Mute audio',
              style: const TextStyle(color: Colors.white),
            ),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFF0B0C10),
            ),
            onPressed: output.busy
                ? null
                : () async {
                    try {
                      await ref.read(appAudioOutputProvider.notifier).toggle();
                    } catch (error, stack) {
                      debugPrint(
                          'Could not update audio output: $error\n$stack');
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Could not update audio output.')),
                        );
                      }
                    }
                  },
            tooltip: output.muted ? 'Unmute app audio' : 'Mute app audio',
          ),
          const SizedBox(width: 12),

          // DISCONNECT / LEAVE AUDIO BUTTON
          IconButton(
            icon: const AppIcon(AppGlyph.logout, color: Colors.white),
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xFFFF1E56),
            ),
            onPressed: () {
              audioService.disconnect();
              if (onDisconnect != null) onDisconnect!();
            },
            tooltip: isConnected ? 'Disconnect Audio' : 'Audio Disconnected',
          ),
        ],
      ),
    );
  }
}
