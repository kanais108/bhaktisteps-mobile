import 'package:flutter/material.dart';

/// Short, non-blocking motion; respect the device's Reduce Motion setting.
Duration devotionalMotionDuration(BuildContext context, {int milliseconds = 240}) =>
    MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Duration(milliseconds: milliseconds);

/// Animate a section once when it enters the tree, without rebuilding its content
/// on every animation tick. No looping animations or delayed input.
class DevotionalReveal extends StatelessWidget {
  const DevotionalReveal({super.key, required this.child, this.milliseconds = 280});

  final Widget child;
  final int milliseconds;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: devotionalMotionDuration(context, milliseconds: milliseconds),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, child) => Opacity(
        opacity: .85 + .15 * value,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}
