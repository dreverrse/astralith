import 'package:flutter/material.dart';

/// Flagship fluid page route (smooth slide-up/in + opacity + subtle scale-behind)
class AstralithPageRoute<T> extends PageRouteBuilder<T> {
  AstralithPageRoute({
    required WidgetBuilder builder,
    bool slideUp = false,
  }) : super(
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final primaryCurve = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInCubic,
            );

            final beginOffset = slideUp
                ? const Offset(0.0, 0.08)
                : const Offset(0.12, 0.0);

            return SlideTransition(
              position: Tween<Offset>(
                begin: beginOffset,
                end: Offset.zero,
              ).animate(primaryCurve),
              child: FadeTransition(
                opacity: Tween<double>(begin: 0.0, end: 1.0).animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: const Interval(0.0, 0.72, curve: Curves.easeOut),
                  ),
                ),
                child: child,
              ),
            );
          },
        );
}
