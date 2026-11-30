import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/core/services/video_playback_policy.dart';

void main() {
  group('VideoPlaybackPolicy.isReportedDurationReliable', () {
    test('rejects C.TIME_UNSET 64-bit signed overflow duration (1ms)', () {
      const timeUnsetOverflow = Duration(milliseconds: -9223372036854775807);
      expect(timeUnsetOverflow, const Duration(microseconds: 1000));
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(timeUnsetOverflow, 10),
        isFalse,
      );
    });

    test('rejects zero and near-zero durations', () {
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(Duration.zero, 10),
        isFalse,
      );
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(
          const Duration(milliseconds: 50),
          0,
        ),
        isFalse,
      );
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(
          const Duration(milliseconds: 400),
          10,
        ),
        isFalse,
      );
    });

    test('accepts valid durations for normal and short videos', () {
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(
          const Duration(seconds: 10),
          10,
        ),
        isTrue,
      );
      expect(
        VideoPlaybackPolicy.isReportedDurationReliable(
          const Duration(seconds: 1),
          1,
        ),
        isTrue,
      );
    });
  });

  group('VideoPlaybackPolicy.shouldAdvanceOnUpdate', () {
    test('does not skip at 100ms when duration overflowed to 1ms and video is playing', () {
      const timeUnsetOverflow = Duration(milliseconds: -9223372036854775807);
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: timeUnsetOverflow,
          reportedPosition: const Duration(milliseconds: 1),
          isPlaying: true,
          isBuffering: false,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(milliseconds: 100),
          expectedDurationSeconds: 10,
        ),
        isFalse,
      );
    });

    test('does not skip during buffering or initial startup jitter when duration is invalid', () {
      const timeUnsetOverflow = Duration(milliseconds: -9223372036854775807);
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: timeUnsetOverflow,
          reportedPosition: const Duration(milliseconds: 1),
          isPlaying: false,
          isBuffering: true,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(seconds: 3),
          expectedDurationSeconds: 10,
        ),
        isFalse,
      );
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: timeUnsetOverflow,
          reportedPosition: const Duration(milliseconds: 1),
          isPlaying: false,
          isBuffering: false,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(milliseconds: 300),
          expectedDurationSeconds: 10,
        ),
        isFalse,
      );
    });

    test('advances when ExoPlayer stops playing after active playback with invalid duration', () {
      const timeUnsetOverflow = Duration(milliseconds: -9223372036854775807);
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: timeUnsetOverflow,
          reportedPosition: const Duration(milliseconds: 1),
          isPlaying: false,
          isBuffering: false,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(seconds: 10),
          expectedDurationSeconds: 10,
        ),
        isTrue,
      );
    });

    test('uses normal position >= duration check when duration is valid', () {
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: const Duration(seconds: 10),
          reportedPosition: const Duration(seconds: 9),
          isPlaying: true,
          isBuffering: false,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(seconds: 9),
          expectedDurationSeconds: 10,
        ),
        isFalse,
      );
      expect(
        VideoPlaybackPolicy.shouldAdvanceOnUpdate(
          reportedDuration: const Duration(seconds: 10),
          reportedPosition: const Duration(seconds: 10),
          isPlaying: true,
          isBuffering: false,
          sawPlaybackActive: true,
          elapsedSincePlayStart: const Duration(seconds: 10),
          expectedDurationSeconds: 10,
        ),
        isTrue,
      );
    });
  });

  test('fallbackDurationForUnreliableMetadata adds grace margin', () {
    expect(
      VideoPlaybackPolicy.fallbackDurationForUnreliableMetadata(10),
      const Duration(seconds: 12),
    );
    expect(
      VideoPlaybackPolicy.fallbackDurationForUnreliableMetadata(0),
      const Duration(seconds: 12),
    );
  });
}
