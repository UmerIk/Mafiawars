// Created by Hamza Ali on 2026-11-27.
import 'package:flutter/material.dart';
// Optional on Flutter versions without the Widget Previewer.
// ignore: uri_does_not_exist
import 'package:flutter/widget_previews.dart';

import 'design_components.dart';

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars field and overlays', size: Size(440, 480))
Widget previewAppOverlays() => const Material(
      color: Color(0xFF1E1E1E),
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppTextField(
              hintText: 'Search codename',
              prefixIcon: AppIcon(AppGlyph.search),
            ),
            SizedBox(height: 20),
            _OverlayPreviewButtons(),
          ],
        ),
      ),
    );

class _OverlayPreviewButtons extends StatelessWidget {
  const _OverlayPreviewButtons();

  @override
  Widget build(BuildContext context) => Column(children: [
        AppButton(
          text: 'Open popup',
          onPressed: () => AppDialog.confirm(
            context,
            title: 'Leave Room?',
            message: 'Are you sure you want to exit this game lobby?',
            action: 'Leave',
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          text: 'Open invite sheet',
          onPressed: () => AppSheet.show<void>(
            context,
            builder: (_) => const AppSheet(
              title: 'Active invites',
              child: Text('No active invitations.'),
            ),
          ),
        ),
      ]);
}

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Agents Network presence', size: Size(440, 300))
Widget previewAgentPresence() => const Material(
      color: Color(0xFF1E1E1E),
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            AgentNetworkRow(
                name: 'Rayven',
                avatar: 'avatar_11',
                action: 'Message',
                subtitle: 'Online',
                presenceColor: AppColors.figmaGreen),
            SizedBox(height: 8),
            AgentNetworkRow(
                name: 'PandaRed',
                avatar: 'avatar_7',
                action: 'Message',
                subtitle: 'In game',
                presenceColor: AppColors.figmaYellow),
            SizedBox(height: 8),
            AgentNetworkRow(
                name: 'AgentX',
                avatar: 'avatar_10',
                action: 'Message',
                subtitle: 'Offline',
                presenceColor: AppColors.textMuted),
          ],
        ),
      ),
    );
