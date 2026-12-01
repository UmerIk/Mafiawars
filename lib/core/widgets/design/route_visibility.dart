// Created by Hamza Ali on 2026-11-27.
import 'package:flutter/material.dart';

/// Gives a page one callback per reveal without rebuilding its route.
class RouteVisibility extends StatefulWidget {
  const RouteVisibility(
      {super.key, required this.onVisible, required this.child});

  final ValueChanged<bool> onVisible;
  final Widget child;

  @override
  State<RouteVisibility> createState() => _RouteVisibilityState();
}

class _RouteVisibilityState extends State<RouteVisibility> {
  bool _visible = false;
  bool _hasShown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    if (visible && !_visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_visible) return;
        final returning = _hasShown;
        _hasShown = true;
        widget.onVisible(returning);
      });
    }
    _visible = visible;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
