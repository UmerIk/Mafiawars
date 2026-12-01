import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/design/app_icon.dart';
import '../../../core/design/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/design/mafia_page.dart';
import 'providers/auth_providers.dart';
import 'providers/profile_form_provider.dart';
import 'google_sign_in_feedback.dart';

class AuthScreen extends ConsumerWidget {
  const AuthScreen({super.key});

  Future<void> _signIn(BuildContext context, WidgetRef ref) async {
    final profile =
        await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!context.mounted || profile == null) return;
    if (hasCompletedProfile(profile)) {
      context.go('/lobby');
    } else {
      context.go('/profile_setup', extra: profile);
    }
  }

  /*
  // Apple Sign-In code is commented out until Apple Sign-In is enabled for production.
  Future<void> _signInWithApple(BuildContext context, WidgetRef ref) async {
    // Apple sign-in implementation goes here
  }
  */

  // Testing-only fallback for Apple Sign-In button press
  Future<void> _signInAnonymouslyForTesting(
      BuildContext context, WidgetRef ref) async {
    await ref
        .read(authControllerProvider.notifier)
        .signInAnonymously(displayName: 'Test Agent');
    if (!context.mounted) return;
    context.go('/lobby');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    return MafiaPage(
        scrollable: false,
        padding: EdgeInsets.zero,
        child: LayoutBuilder(builder: (context, constraints) {
          final height = math.max(constraints.maxHeight, 600.0);
          final scale = (height / 956).clamp(.65, 1.0);
          final buttonHeight = math.max(48.0, 60 * scale);
          final titleSize = (constraints.maxWidth / 440 * 24).clamp(20.0, 24.0);
          return SingleChildScrollView(
              child: SizedBox(
                  height: height,
                  child: Column(children: [
                    Image.asset(AppAssets.logo,
                        width: 264 * scale,
                        height: 132 * scale,
                        fit: BoxFit.contain,
                        semanticLabel: 'Mafia Wars'),
                    SizedBox(height: 54 * scale),
                    Text('Welcome back agent!',
                        style:
                            AppTypography.uiTitle.copyWith(fontSize: titleSize),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 3),
                    const Text('Time to take new assignments',
                        style: AppTypography.uiCaption),
                    SizedBox(height: 24 * scale),
                    Padding(
                        padding: EdgeInsets.symmetric(
                            horizontal: 30 *
                                (constraints.maxWidth / 440).clamp(.8, 1.15)),
                        child: Column(children: [
                          AppButton(
                              text: 'Sign In With Google',
                              variant: AppButtonVariant.secondary,
                              leading: const AppIcon(AppGlyph.google,
                                  size: 26, color: AppColors.figmaWhite),
                              height: buttonHeight,
                              isFullWidth: true,
                              isLoading: auth.isLoading,
                              onPressed: auth.isLoading
                                  ? null
                                  : () => _signIn(context, ref)),
                          const SizedBox(height: 10),
                          AppButton(
                              text: 'Sign In With Apple',
                              variant: AppButtonVariant.secondary,
                              leading: const AppIcon(AppGlyph.apple,
                                  color: AppColors.figmaWhite, size: 23),
                              height: buttonHeight,
                              isFullWidth: true,
                              onPressed: auth.isLoading
                                  ? null
                                  : () => _signInAnonymouslyForTesting(
                                      context, ref)),
                          if (auth.hasError)
                            Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(googleSignInFeedback(auth.error),
                                    style: AppTypography.uiCaption
                                        .copyWith(color: AppColors.error))),
                        ])),
                    SizedBox(height: 35 * scale),
                    Expanded(
                        child: ClipRect(
                            child: OverflowBox(
                                maxWidth: constraints.maxWidth * 509 / 440,
                                minWidth: constraints.maxWidth * 509 / 440,
                                alignment: Alignment.bottomCenter,
                                child: Image.asset(AppAssets.characters,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.bottomCenter,
                                    excludeFromSemantics: true)))),
                  ])));
        }));
  }
}
