import 'dart:ui';
import 'package:flutter/material.dart';

/// Renders a blur-out / blur-in veil driven by [progress] (`0.0` = clear,
/// `1.0` = blurred out into a soft dark frosted veil).
///
/// When [progress] is `0.0`, returns [child] directly with zero offscreen filter
/// overhead during normal video playback.
class MediaBlurTransition extends StatelessWidget {
  final Animation<double> progress;
  final Widget child;
  final double maxSigma;
  final double maxScrimOpacity;

  const MediaBlurTransition({
    super.key,
    required this.progress,
    required this.child,
    this.maxSigma = 22.0,
    this.maxScrimOpacity = 0.78,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, builtChild) {
        final t = progress.value.clamp(0.0, 1.0);
        if (t <= 0.005) {
          return builtChild ?? const SizedBox.shrink();
        }

        final sigma = t * maxSigma;
        final overlaySigma = sigma * 0.5;
        final scrimAlpha = t * maxScrimOpacity;

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                  tileMode: TileMode.decal,
                ),
                child: builtChild,
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: overlaySigma,
                      sigmaY: overlaySigma,
                    ),
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: scrimAlpha),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
