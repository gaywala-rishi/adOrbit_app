import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/presentation/widgets/media_blur_transition.dart';

void main() {
  testWidgets('MediaBlurTransition bypasses blur at 0.0 and blurs at > 0.0', (tester) async {
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 200),
      value: 0.0,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaBlurTransition(
          progress: controller,
          child: const Text('Ad Frame'),
        ),
      ),
    );

    expect(find.text('Ad Frame'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);

    controller.value = 1.0;
    await tester.pump();

    expect(find.text('Ad Frame'), findsOneWidget);
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);

    controller.value = 0.0;
    await tester.pump();

    expect(find.byType(ImageFiltered), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
  });
}
