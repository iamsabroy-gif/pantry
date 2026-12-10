import 'package:animations/animations.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Page transitions for the app theme: on Android, screens slide in and out
/// along a shared horizontal axis (Material motion). iOS and macOS keep the
/// Cupertino slide and its swipe-back gesture.
PageTransitionsTheme appPageTransitions({required Color fillColor}) =>
    PageTransitionsTheme(
      builders: {
        TargetPlatform.android: ReducedMotionAwareTransitionsBuilder(
          SharedAxisPageTransitionsBuilder(
            transitionType: SharedAxisTransitionType.horizontal,
            fillColor: fillColor,
          ),
        ),
        TargetPlatform.iOS: const CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: const CupertinoPageTransitionsBuilder(),
      },
    );

/// Uses [inner] for page transitions, except when the platform asks for
/// reduced motion (`MediaQuery.disableAnimations`): then the new screen
/// appears without movement.
class ReducedMotionAwareTransitionsBuilder extends PageTransitionsBuilder {
  const ReducedMotionAwareTransitionsBuilder(this.inner);

  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(
    PageRoute<T>? route,
    BuildContext? context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduced =
        context != null &&
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (reduced) return child;
    return inner.buildTransitions<T>(
      route!,
      context!,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
