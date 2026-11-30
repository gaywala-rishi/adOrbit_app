import 'package:flutter/material.dart';
import '../../core/services/orientation_service.dart';

/// Software orientation fallback when the OS or display firmware ignores
/// [SystemChrome.setPreferredOrientations] (for example, fixed-panel Android TVs).
class OrientationFallbackWrapper extends StatelessWidget {
  final Widget child;
  const OrientationFallbackWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: OrientationService.orientationNotifier,
      builder: (context, targetOrientation, _) {
        final mediaQuery = MediaQuery.of(context);
        final size = mediaQuery.size;
        final isPhysicallyPortrait = size.height > size.width;
        final isPhysicallyLandscape = size.width > size.height;

        final needsRotation =
            (targetOrientation == OrientationService.landscape &&
                isPhysicallyPortrait) ||
            (targetOrientation == OrientationService.portrait &&
                isPhysicallyLandscape);

        if (!needsRotation || size.isEmpty) {
          return child;
        }

        // Rotate 90deg CW: old bottom -> left, left -> top, top -> right, right -> bottom.
        EdgeInsets rotateEdgeInsets(EdgeInsets e) =>
            EdgeInsets.fromLTRB(e.bottom, e.left, e.top, e.right);

        final rotatedMediaQuery = mediaQuery.copyWith(
          size: Size(size.height, size.width),
          padding: rotateEdgeInsets(mediaQuery.padding),
          viewPadding: rotateEdgeInsets(mediaQuery.viewPadding),
          viewInsets: rotateEdgeInsets(mediaQuery.viewInsets),
        );

        return RotatedBox(
          quarterTurns: 1,
          child: MediaQuery(
            data: rotatedMediaQuery,
            child: child,
          ),
        );
      },
    );
  }
}

