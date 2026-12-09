import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/core/services/offline_schedule_evaluator.dart';

void main() {
  group('OfflineScheduleEvaluator.isRuleActive', () {
    test('enforces Monday-only daysOfWeek accurately', () {
      // 2026-12-07 is a Monday (weekday == 1 -> currentDay == 1)
      final monday = DateTime.utc(2026, 12, 7, 10, 0, 0);
      // 2026-12-08 is a Tuesday (weekday == 2 -> currentDay == 2)
      final tuesday = DateTime.utc(2026, 12, 8, 10, 0, 0);
      // 2026-12-06 is a Sunday (weekday == 7 -> 7 % 7 == 0)
      final sunday = DateTime.utc(2026, 12, 6, 10, 0, 0);

      expect(
        OfflineScheduleEvaluator.isRuleActive(
          daysOfWeek: [1],
          wallNow: monday,
        ),
        isTrue,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          daysOfWeek: [1],
          wallNow: tuesday,
        ),
        isFalse,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          daysOfWeek: [1],
          wallNow: sunday,
        ),
        isFalse,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          daysOfWeek: [0],
          wallNow: sunday,
        ),
        isTrue,
      );
    });

    test('enforces daytime and overnight startTime/endTime windows', () {
      final morning = DateTime.utc(2026, 12, 7, 11, 59, 59);
      final afternoon = DateTime.utc(2026, 12, 7, 14, 30, 0);
      final evening = DateTime.utc(2026, 12, 7, 17, 0, 1);

      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '12:00:00',
          endTime: '17:00:00',
          wallNow: morning,
        ),
        isFalse,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '12:00:00',
          endTime: '17:00:00',
          wallNow: afternoon,
        ),
        isTrue,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '12:00:00',
          endTime: '17:00:00',
          wallNow: evening,
        ),
        isFalse,
      );

      // Overnight window 22:00 -> 04:00
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '22:00',
          endTime: '04:00',
          wallNow: DateTime.utc(2026, 12, 7, 23, 15, 0),
        ),
        isTrue,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '22:00',
          endTime: '04:00',
          wallNow: DateTime.utc(2026, 12, 8, 2, 0, 0),
        ),
        isTrue,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startTime: '22:00',
          endTime: '04:00',
          wallNow: afternoon,
        ),
        isFalse,
      );
    });

    test('enforces startDate and endDate bounds', () {
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startDate: '2026-12-08',
          endDate: '2026-12-10',
          wallNow: DateTime.utc(2026, 12, 7, 23, 59, 59),
        ),
        isFalse,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startDate: '2026-12-08',
          endDate: '2026-12-10',
          wallNow: DateTime.utc(2026, 12, 9, 12, 0, 0),
        ),
        isTrue,
      );
      expect(
        OfflineScheduleEvaluator.isRuleActive(
          startDate: '2026-12-08',
          endDate: '2026-12-10',
          wallNow: DateTime.utc(2026, 12, 11, 0, 0, 0),
        ),
        isFalse,
      );
    });
  });

  group('OfflineScheduleEvaluator.buildEvaluatedSchedulePayload', () {
    final sampleManifest = {
      'serverTimestamp': '2026-12-06T12:00:00.000Z',
      'serverUtcOffsetMinutes': 330,
      'layout': {
        'id': 'layout-1',
        'name': 'Split',
        'orientation': 'landscape',
        'regions': [
          {
            'id': 'reg-1',
            'code': 'AD_1',
            'name': 'Main',
            'xPos': 0,
            'yPos': 0,
            'width': 1,
            'height': 1,
            'hasAudio': true,
          },
        ],
      },
      'schedules': [
        {
          'id': 'sched-low',
          'priority': 1,
          'loopContent': true,
          'startDate': null,
          'endDate': null,
          'startTime': null,
          'endTime': null,
          'daysOfWeek': [1, 2, 3],
          'items': [
            {
              'contentId': 'venue-1',
              'contentType': 'image',
              'url': 'https://cdn.example.com/venue1.png',
              'durationSeconds': 10,
              'name': 'Venue 1',
            },
            {
              'contentId': 'venue-2',
              'contentType': 'image',
              'url': 'https://cdn.example.com/venue2.png',
              'durationSeconds': 10,
              'name': 'Venue 2',
            },
            {
              'contentId': 'venue-3',
              'contentType': 'image',
              'url': 'https://cdn.example.com/venue3.png',
              'durationSeconds': 10,
              'name': 'Venue 3',
            },
          ],
        },
        {
          'id': 'sched-high-afternoon',
          'priority': 10,
          'loopContent': false,
          'startDate': null,
          'endDate': null,
          'startTime': '12:00:00',
          'endTime': '16:00:00',
          'daysOfWeek': [2],
          'items': [
            {
              'contentId': 'venue-afternoon',
              'contentType': 'video',
              'url': 'https://cdn.example.com/afternoon.mp4',
              'durationSeconds': 15,
              'name': 'Afternoon',
            },
          ],
        },
      ],
      'campaigns': [
        {
          'id': 'camp-mon',
          'name': 'Monday Promo',
          'startDate': '2026-12-01',
          'endDate': '2026-12-31',
          'startTime': null,
          'endTime': null,
          'daysOfWeek': [1],
          'targeting': [],
          'item': {
            'contentId': 'ad-mon',
            'contentType': 'video',
            'url': 'https://cdn.example.com/monday.mp4',
            'durationSeconds': 10,
            'name': 'Monday Ad',
            'campaignId': 'camp-mon',
            'campaignName': 'Monday Promo',
            'isCampaignAd': true,
          },
        },
      ],
    };

    test('returns null on Sunday when nothing matches, yet extracts prefetch media', () {
      final sunday = DateTime.utc(2026, 12, 6, 14, 0, 0);
      expect(
        OfflineScheduleEvaluator.buildEvaluatedSchedulePayload(
          manifest: sampleManifest,
          wallNow: sunday,
        ),
        isNull,
      );

      final prefetch =
          OfflineScheduleEvaluator.extractAllManifestContents(sampleManifest);
      expect(
        prefetch.map((e) => e.contentId).toSet(),
        equals({'venue-1', 'venue-2', 'venue-3', 'venue-afternoon', 'ad-mon'}),
      );
    });

    test('activates Monday campaign interleaved every 3rd item on Monday', () {
      final monday = DateTime.utc(2026, 12, 7, 10, 0, 0);
      final res = OfflineScheduleEvaluator.buildEvaluatedSchedulePayload(
        manifest: sampleManifest,
        wallNow: monday,
      );
      expect(res, isNotNull);
      expect(res!['scheduleId'], 'sched-low');
      final items =
          (res['regionsData']['reg-1']['items'] as List).cast<Map<String, dynamic>>();
      expect(
        items.map((e) => e['contentId']).toList(),
        ['venue-1', 'venue-2', 'venue-3', 'ad-mon'],
      );
    });

    test('picks higher priority Tuesday afternoon schedule within window', () {
      final tuesdayAfternoon = DateTime.utc(2026, 12, 8, 13, 0, 0);
      final res = OfflineScheduleEvaluator.buildEvaluatedSchedulePayload(
        manifest: sampleManifest,
        wallNow: tuesdayAfternoon,
      );
      expect(res, isNotNull);
      expect(res!['scheduleId'], 'sched-high-afternoon');
      final items =
          (res['regionsData']['reg-1']['items'] as List).cast<Map<String, dynamic>>();
      expect(items.map((e) => e['contentId']).toList(), ['venue-afternoon']);
    });

    test('computeServerWallTime aligns device UTC clock with backend server offset', () {
      final cachedRoot = {
        '_offlineCachedAtUtcMs': DateTime.utc(2026, 12, 8, 4, 30, 0).millisecondsSinceEpoch,
      };
      // Backend reported UTC 04:30 with +330m offset (= 10:00 AM IST), evaluated 2 hours later:
      final wall = OfflineScheduleEvaluator.computeServerWallTime(
        manifest: {
          'serverTimestamp': '2026-12-08T04:30:00.000Z',
          'serverUtcOffsetMinutes': 330,
        },
        cachedRoot: cachedRoot,
        deviceNowUtc: DateTime.utc(2026, 12, 8, 6, 30, 0),
      );
      expect(wall.hour, 12);
      expect(wall.minute, 0);
      expect(wall.day, 8);
    });
  });
}
