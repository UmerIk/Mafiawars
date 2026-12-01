import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/app_icon.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/design/agent_avatar.dart';
import '../../../../core/widgets/design/app_surface.dart';
import '../../../../core/widgets/design/app_dialog.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../providers/social_providers.dart';

enum ProfileDialogType {
  friend,
  friendRequest,
  newUser,
  requestSent,
  ownProfile
}

final _agentProfileProvider =
    StreamProvider.autoDispose.family<UserEntity?, String>(
  (ref, uid) => ref.watch(socialRepositoryProvider).getUserStream(uid),
);

/// Shared Figma relationship dialog; unknown metrics are never sample numbers.
class UserProfileDialog extends StatelessWidget {
  const UserProfileDialog(
      {super.key,
      required this.displayName,
      this.streakDays,
      this.roleLabel,
      this.gamesPlayed,
      this.winAsMafia,
      this.winAsCitizen,
      this.winRatio,
      this.avatarAsset,
      this.avatarUrl,
      this.type = ProfileDialogType.friend,
      this.onPrimaryAction,
      this.onLinkGoogle,
      this.onSecondaryAction});
  final String displayName;
  final String? streakDays, winRatio, avatarAsset, avatarUrl, roleLabel;
  final int? gamesPlayed, winAsMafia, winAsCitizen;
  final ProfileDialogType type;
  final VoidCallback? onPrimaryAction, onSecondaryAction, onLinkGoogle;

  static Future<void> show(BuildContext context,
          {required String displayName,
          String? streakDays,
          int? gamesPlayed,
          int? winAsMafia,
          int? winAsCitizen,
          String? winRatio,
          String? avatarAsset,
          String? avatarUrl,
          ProfileDialogType type = ProfileDialogType.friend,
          VoidCallback? onPrimaryAction,
          VoidCallback? onLinkGoogle,
          VoidCallback? onSecondaryAction}) =>
      AppDialog.show<void>(
        context,
        builder: (_) => UserProfileDialog(
          displayName: displayName,
          streakDays: streakDays,
          gamesPlayed: gamesPlayed,
          winAsMafia: winAsMafia,
          winAsCitizen: winAsCitizen,
          winRatio: winRatio,
          avatarAsset: avatarAsset,
          avatarUrl: avatarUrl,
          type: type,
          onPrimaryAction: onPrimaryAction,
          onLinkGoogle: onLinkGoogle,
          onSecondaryAction: onSecondaryAction,
        ),
      );

  static Future<void> showAgent(
    BuildContext context, {
    required String uid,
    required String displayName,
    required String avatarUrl,
    String? roleLabel,
    UserEntity? initialProfile,
    VoidCallback? onLinkGoogle,
    ProfileDialogType type = ProfileDialogType.newUser,
    VoidCallback? onPrimaryAction,
    VoidCallback? onSecondaryAction,
  }) =>
      AppDialog.show<void>(
        context,
        builder: (_) => Consumer(builder: (context, ref, _) {
          final user = ref.watch(_agentProfileProvider(uid)).valueOrNull ?? initialProfile;
          final friends = ref.watch(friendsStreamProvider);
          final isFriend =
              friends.valueOrNull?.any((friend) => friend.uid == uid) == true;
          final relationship = isFriend && type != ProfileDialogType.ownProfile
              ? ProfileDialogType.friend
              : type;
          final canUsePrimary = switch (relationship) {
            ProfileDialogType.friend => type == ProfileDialogType.friend,
            ProfileDialogType.newUser => friends.hasValue,
            ProfileDialogType.friendRequest || ProfileDialogType.ownProfile => true,
            _ => false,
          };
          return UserProfileDialog(
            displayName: user?.displayName ?? displayName,
            avatarUrl: user?.avatarUrl ?? avatarUrl,
            roleLabel: roleLabel,
            gamesPlayed: user?.gamesPlayed,
            winAsMafia: user?.winsAsMafia,
            winAsCitizen: user?.winsAsCitizen,
            onLinkGoogle: onLinkGoogle,
            winRatio: user != null && user.gamesPlayed > 0
                ? '${(100 * user.wins / user.gamesPlayed).round()}%'
                : null,
            type: relationship,
            onPrimaryAction: canUsePrimary ? onPrimaryAction : null,
            onSecondaryAction: onSecondaryAction,
          );
        }),
      );

  @override
  Widget build(BuildContext context) => AppSurface(
      radius: 20,
      glass: true,
      padding: const EdgeInsets.all(22),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AgentAvatar(value: avatarUrl ?? avatarAsset ?? '', size: 96),
        const SizedBox(height: 12),
        Text(displayName,
            textAlign: TextAlign.center, style: AppTypography.uiTitle),
        if (roleLabel != null) Text(roleLabel!, style: AppTypography.uiCaption),
        if (streakDays != null)
          Text('$streakDays day streak', style: AppTypography.uiBody),
        const SizedBox(height: 28),
        _StatRow(label: 'Games Played', value: gamesPlayed?.toString() ?? '—'),
        _StatRow(label: 'Win as Mafia', value: winAsMafia?.toString() ?? '—'),
        _StatRow(
            label: 'Win as Citizen', value: winAsCitizen?.toString() ?? '—'),
        _StatRow(label: 'Win ratio', value: winRatio ?? '—'),
        const SizedBox(height: 24),
        if (type == ProfileDialogType.friend) ...[
          const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AppIcon(AppGlyph.confirm, size: 18),
            SizedBox(width: 6),
            Text('Friends', style: AppTypography.uiBody),
          ]),
          if (onPrimaryAction != null) const SizedBox(height: 12),
        ],
        if (type == ProfileDialogType.friendRequest) ...[
          Text('$displayName has sent you a friend request!',
              style: AppTypography.uiCaption, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: AppButton(
                    text: 'Reject',
                    variant: AppButtonVariant.danger,
                    onPressed: onSecondaryAction == null
                        ? null
                        : () {
                            Navigator.pop(context);
                            onSecondaryAction!();
                          })),
            const SizedBox(width: 10),
            Expanded(
                child: AppButton(
                    text: 'Accept',
                    variant: AppButtonVariant.success,
                    onPressed: onPrimaryAction == null
                        ? null
                        : () {
                            Navigator.pop(context);
                            onPrimaryAction!();
                          })),
          ])
        ] else if (type == ProfileDialogType.ownProfile) ...[
          if (onPrimaryAction != null)
            AppButton(
              text: 'Edit Profile',
              icon: AppGlyph.edit,
              isFullWidth: true,
              onPressed: () {
                Navigator.pop(context);
                onPrimaryAction!();
              },
            ),
          if (onLinkGoogle != null) ...[
            const SizedBox(height: 12),
            AppButton(
              text: 'Link Google',
              icon: AppGlyph.google,
              variant: AppButtonVariant.secondary,
              isFullWidth: true,
              onPressed: () {
                Navigator.pop(context);
                onLinkGoogle!();
              },
            ),
          ],
        ] else if (type == ProfileDialogType.requestSent)
          const Text('Request Sent', style: AppTypography.uiBody)
        else if (type == ProfileDialogType.newUser ||
            (type == ProfileDialogType.friend && onPrimaryAction != null))
          AppButton(
              text: type == ProfileDialogType.friend
                  ? 'Remove Friend'
                  : 'Add Friend',
              isFullWidth: true,
              variant: type == ProfileDialogType.friend
                  ? AppButtonVariant.secondary
                  : AppButtonVariant.primary,
              icon: type == ProfileDialogType.friend
                  ? AppGlyph.remove
                  : AppGlyph.addUser,
              onPressed: onPrimaryAction == null
                  ? null
                  : () {
                      Navigator.pop(context);
                      onPrimaryAction!();
                    }),
      ]));
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(children: [
        Row(children: [
          Expanded(child: Text(label, style: AppTypography.uiBody)),
          Text(value,
              style: AppTypography.uiBody.copyWith(fontWeight: FontWeight.w700))
        ]),
        const SizedBox(height: 8),
        const Divider(height: 1, color: Colors.white24)
      ]));
}
