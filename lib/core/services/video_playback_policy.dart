/// Helpers for deciding when [VideoPlayerController] metadata can be trusted
/// to signal video completion.
class VideoPlaybackPolicy {
  /// Threshold below which a reported video duration is treated as missing or
  /// corrupted metadata (for example Android Media3 `C.TIME_UNSET`, which
  /// overflows Dart's `Duration(milliseconds: -9223372036854775807)` to `1ms`).
  static const Duration minReliableDuration = Duration(milliseconds: 500);

  /// Absolute floor below which reported duration is never valid.
  static const Duration hardInvalidDuration = Duration(milliseconds: 50);

  /// Minimum elapsed playback time before trusting `!isPlaying && !isBuffering`
  /// as end-of-playback when metadata duration is unavailable.
  static const Duration minElapsedBeforeEndedFallback = Duration(seconds: 1);

  /// Extra margin added to `content.durationSeconds` for the hard safety timer
  /// when container duration metadata is missing.
  static const int fallbackMarginSeconds = 2;

  /// Returns `true` when [reportedDuration] is a usable track duration.
  static bool isReportedDurationReliable(
    Duration reportedDuration,
    int expectedDurationSeconds,
  ) {
    if (reportedDuration <= hardInvalidDuration) {
      return false;
    }
    if (expectedDurationSeconds >= 2 &&
        reportedDuration < minReliableDuration) {
      return false;
    }
    return true;
  }

  /// Safety timeout used when the container lacks duration metadata (so
  /// `VideoPlayerController.value.duration` cannot be trusted).
  static Duration fallbackDurationForUnreliableMetadata(
    int expectedDurationSeconds,
  ) {
    final baseSeconds = expectedDurationSeconds > 0 ? expectedDurationSeconds : 10;
    return Duration(seconds: baseSeconds + fallbackMarginSeconds);
  }

  /// Determines whether playback for the active video should finish now.
  static bool shouldAdvanceOnUpdate({
    required Duration reportedDuration,
    required Duration reportedPosition,
    required bool isPlaying,
    required bool isBuffering,
    required bool sawPlaybackActive,
    required Duration elapsedSincePlayStart,
    required int expectedDurationSeconds,
  }) {
    if (isReportedDurationReliable(reportedDuration, expectedDurationSeconds)) {
      return reportedPosition >= reportedDuration;
    }

    // When duration metadata is invalid (e.g. `1ms` from `C.TIME_UNSET` in a
    // fragmented MP4 without `mehd`), `video_player` clamps `value.position` to
    // `value.duration` and marks `isCompleted = true` at the first 100ms tick.
    // Wait instead until ExoPlayer emits `STATE_ENDED` (which pauses and sets
    // `isPlaying = false`) after real playback has run.
    return sawPlaybackActive &&
        !isPlaying &&
        !isBuffering &&
        elapsedSincePlayStart >= minElapsedBeforeEndedFallback;
  }
}
