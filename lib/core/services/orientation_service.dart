import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'secure_storage_service.dart';

/// Manages the active display orientation (`landscape` or `portrait`) driven by backend configuration.
///
/// Defaults to `landscape` whenever no explicit orientation is configured.
class OrientationService {
  static const String defaultOrientation = 'landscape';
  static const String portrait = 'portrait';
  static const String landscape = 'landscape';

  static final ValueNotifier<String> orientationNotifier =
      ValueNotifier<String>(defaultOrientation);

  static String get currentOrientation => orientationNotifier.value;
  static bool get isPortrait => currentOrientation == portrait;

  /// Normalizes any backend orientation value to `portrait` or `landscape` (default).
  static String normalize(String? rawOrientation) {
    if (rawOrientation != null &&
        rawOrientation.trim().toLowerCase() == portrait) {
      return portrait;
    }
    return defaultOrientation;
  }

  /// Extracts an explicit orientation string from nested API or WebSocket payloads if present.
  static String? extractFromPayload(Map<String, dynamic> payload) {
    final direct = payload['orientation']?.toString();
    if (direct != null && direct.trim().isNotEmpty) return direct;

    final data = payload['data'];
    if (data is Map<String, dynamic>) {
      final dataOrientation = data['orientation']?.toString();
      if (dataOrientation != null && dataOrientation.trim().isNotEmpty) {
        return dataOrientation;
      }
      final dataSchedule = data['schedule'];
      if (dataSchedule is Map<String, dynamic>) {
        final layout = dataSchedule['layout'];
        if (layout is Map<String, dynamic>) {
          final layoutOrientation = layout['orientation']?.toString();
          if (layoutOrientation != null &&
              layoutOrientation.trim().isNotEmpty) {
            return layoutOrientation;
          }
        }
      }
    }

    final schedule = payload['schedule'];
    if (schedule is Map<String, dynamic>) {
      final layout = schedule['layout'];
      if (layout is Map<String, dynamic>) {
        final layoutOrientation = layout['orientation']?.toString();
        if (layoutOrientation != null && layoutOrientation.trim().isNotEmpty) {
          return layoutOrientation;
        }
      }
    }

    final layout = payload['layout'];
    if (layout is Map<String, dynamic>) {
      final layoutOrientation = layout['orientation']?.toString();
      if (layoutOrientation != null && layoutOrientation.trim().isNotEmpty) {
        return layoutOrientation;
      }
    }

    return null;
  }

  /// Initializes preferred orientation from persisted storage at app startup.
  static Future<void> initFromStorage() async {
    try {
      final saved = await SecureStorageService().getScreenOrientation();
      await applyOrientation(saved, persist: false);
    } catch (e) {
      debugPrint('[OrientationService] Failed to load saved orientation: $e');
      await applyOrientation(defaultOrientation, persist: false);
    }
  }

  /// Applies the given orientation (defaulting to `landscape` if absent) and updates OS preferences.
  static Future<void> applyOrientation(
    String? rawOrientation, {
    bool persist = true,
  }) async {
    final normalized = normalize(rawOrientation);

    if (persist) {
      try {
        await SecureStorageService().saveScreenOrientation(normalized);
      } catch (e) {
        debugPrint('[OrientationService] Failed to persist orientation: $e');
      }
    }

    if (orientationNotifier.value != normalized) {
      orientationNotifier.value = normalized;
    }

    try {
      await SystemChrome.setPreferredOrientations(
        normalized == portrait
            ? const [
                DeviceOrientation.portraitUp,
                DeviceOrientation.portraitDown,
              ]
            : const [
                DeviceOrientation.landscapeLeft,
                DeviceOrientation.landscapeRight,
              ],
      );
    } catch (e) {
      debugPrint('[OrientationService] Failed to set preferred orientations: $e');
    }
  }

  /// Resets the orientation to the default (`landscape`) without persisting.
  static Future<void> resetToDefault() =>
      applyOrientation(defaultOrientation, persist: false);
}

