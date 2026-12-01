// Created by Hamza Ali on 2026-11-27.
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class FriendRequestBadge extends StatelessWidget {
  const FriendRequestBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => count == 0
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
          child: Semantics(
            label: '$count unread friend requests',
            excludeSemantics: true,
            child: Badge(
              backgroundColor: AppColors.neonCrimson,
              label: Text('$count'),
            ),
          ),
        );
}
