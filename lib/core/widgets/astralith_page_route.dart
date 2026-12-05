import 'package:flutter/material.dart';

/// Snappy flagship page route (fast 240ms slide + fade with zero sluggishness)
class AstralithPageRoute<T> extends PageRouteBuilder<T> {
  AstralithPageRoute({
    required WidgetBuilder builder,
    bool slideUp = false,
  }) : super(
          transitionDuration: const Duration(milliseconds: 240),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curve = CurvedAnimation(
              parent: animation,
              curve: Curves.fastOutSlowIn,
              reverseCurve: Curves.easeInCubic,
            );

            final beginOffset = slideUp
                ? const Offset(0.0, 0.06)
                : const Offset(0.08, 0.0);

            return SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(curve),
              child: FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curve),
                child: child,
              ),
            );
          },
        );
}
