import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/core/services/orientation_service.dart';
import 'package:adscreen_revenue/core/services/screen_update_notifier.dart';
import 'package:adscreen_revenue/presentation/widgets/orientation_fallback_wrapper.dart';

void main() {
  group('OrientationService', () {
    test('defaults to landscape when orientation is absent or invalid', () {
      expect(OrientationService.normalize(null), OrientationService.landscape);
      expect(OrientationService.normalize(''), OrientationService.landscape);
      expect(OrientationService.normalize('unknown'), OrientationService.landscape);
      expect(OrientationService.normalize('LANDSCAPE'), OrientationService.landscape);
      expect(OrientationService.normalize(' portrait '), OrientationService.portrait);
    });

    test('extracts orientation from direct, nested data, or layout payload', () {
      expect(
        OrientationService.extractFromPayload({'orientation': 'portrait'}),
        'portrait',
      );
      expect(
        OrientationService.extractFromPayload({
          'data': {'orientation': 'portrait'},
        }),
        'portrait',
      );
      expect(
        OrientationService.extractFromPayload({
          'schedule': {
            'layout': {'orientation': 'portrait'},
          },
        }),
        'portrait',
      );
      expect(OrientationService.extractFromPayload({'schedule': null}), isNull);
    });
  });

  group('OrientationFallbackWrapper', () {
    tearDown(() {
      OrientationService.orientationNotifier.value = OrientationService.defaultOrientation;
    });

    testWidgets('applies software rotation and swaps MediaQuery size when physical aspect mismatches', (tester) async {
      OrientationService.orientationNotifier.value = OrientationService.landscape;
      late Size observedSize;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(1080, 1920)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: OrientationFallbackWrapper(
              child: Builder(
                builder: (context) {
                  observedSize = MediaQuery.of(context).size;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );

      expect(find.byType(RotatedBox), findsOneWidget);
      expect(observedSize, const Size(1920, 1080));
    });

    testWidgets('does not rotate when physical aspect matches target orientation', (tester) async {
      OrientationService.orientationNotifier.value = OrientationService.portrait;
      late Size observedSize;

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(1080, 1920)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: OrientationFallbackWrapper(
              child: Builder(
                builder: (context) {
                  observedSize = MediaQuery.of(context).size;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );

      expect(find.byType(RotatedBox), findsNothing);
      expect(observedSize, const Size(1080, 1920));
    });
  });

  group('ScreenUpdateNotifier', () {
    test('notifies listeners when screen:updated payload arrives', () {
      Map<String, dynamic>? received;
      void listener() {
        received = ScreenUpdateNotifier.notifier.value;
      }

      ScreenUpdateNotifier.notifier.addListener(listener);
      addTearDown(() => ScreenUpdateNotifier.notifier.removeListener(listener));

      ScreenUpdateNotifier.notify({
        'screenId': 'screen-1',
        'screenName': 'Updated Lobby Screen',
        'orientation': 'portrait',
      });

      expect(received, isNotNull);
      expect(received!['screenName'], 'Updated Lobby Screen');
      expect(received!['orientation'], 'portrait');
    });
  });
}

