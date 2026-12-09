import '../../domain/models/layout_config.dart';
import '../../domain/models/playlist_content.dart';

/// Evaluates schedule & campaign calendar/time rules locally on the device when
/// the backend is unreachable, using the cached `offlineManifest`.
class OfflineScheduleEvaluator {
  static String _twoDigits(int v) => v.toString().padLeft(2, '0');

  static String _normalizeTime(String time) {
    final trimmed = time.trim();
    if (RegExp(r'^\d{2}:\d{2}$').hasMatch(trimmed)) {
      return '$trimmed:00';
    }
    return trimmed;
  }

  /// Mirrors backend `isWithinTimeWindow(startTime, endTime, currentTime)`.
  static bool isWithinTimeWindow(
    String? startTime,
    String? endTime,
    String currentTime,
  ) {
    final hasStart = startTime != null && startTime.trim().isNotEmpty;
    final hasEnd = endTime != null && endTime.trim().isNotEmpty;
    if (!hasStart && !hasEnd) return true;

    final start = hasStart ? _normalizeTime(startTime) : null;
    final end = hasEnd ? _normalizeTime(endTime) : null;

    if (start != null && end != null) {
      if (start.compareTo(end) <= 0) {
        return currentTime.compareTo(start) >= 0 &&
            currentTime.compareTo(end) <= 0;
      }
      // Overnight window (e.g. 22:00:00 -> 04:00:00)
      return currentTime.compareTo(start) >= 0 ||
          currentTime.compareTo(end) <= 0;
    }
    if (start != null) return currentTime.compareTo(start) >= 0;
    return currentTime.compareTo(end!) <= 0;
  }

  /// Checks whether a schedule or campaign rule set is active at server wall-clock [wallNow].
  static bool isRuleActive({
    String? startDate,
    String? endDate,
    String? startTime,
    String? endTime,
    List<int>? daysOfWeek,
    required DateTime wallNow,
  }) {
    final currentDate =
        '${wallNow.year.toString().padLeft(4, '0')}-${_twoDigits(wallNow.month)}-${_twoDigits(wallNow.day)}';
    final currentTime =
        '${_twoDigits(wallNow.hour)}:${_twoDigits(wallNow.minute)}:${_twoDigits(wallNow.second)}';
    // Dart DateTime.weekday uses 1=Mon .. 7=Sun; backend Moment uses 0=Sun .. 6=Sat.
    final currentDay = wallNow.weekday % 7;

    if (startDate != null &&
        startDate.trim().isNotEmpty &&
        currentDate.compareTo(startDate.trim()) < 0) {
      return false;
    }
    if (endDate != null &&
        endDate.trim().isNotEmpty &&
        currentDate.compareTo(endDate.trim()) > 0) {
      return false;
    }
    if (daysOfWeek != null &&
        daysOfWeek.isNotEmpty &&
        !daysOfWeek.contains(currentDay)) {
      return false;
    }
    return isWithinTimeWindow(startTime, endTime, currentTime);
  }

  /// Computes the current server wall-clock time so offline day/time checks match
  /// the backend timezone even if the Android device is in a different timezone.
  static DateTime computeServerWallTime({
    Map<String, dynamic>? manifest,
    Map<String, dynamic>? cachedRoot,
    DateTime? deviceNowUtc,
  }) {
    final nowUtc = (deviceNowUtc ?? DateTime.now().toUtc());
    final serverIso = manifest?['serverTimestamp']?.toString();
    final serverDt = serverIso != null ? DateTime.tryParse(serverIso)?.toUtc() : null;
    final cachedAtMs = (cachedRoot?['_offlineCachedAtUtcMs'] as num?)?.toInt();

    final offsetMinutes =
        (manifest?['serverUtcOffsetMinutes'] as num?)?.toInt() ??
            DateTime.now().timeZoneOffset.inMinutes;

    int effectiveUtcMs;
    if (nowUtc.year < 2024 && serverDt != null) {
      // Device lost RTC battery on cold boot offline; fall back to last known server time.
      effectiveUtcMs = serverDt.millisecondsSinceEpoch;
    } else if (serverDt != null && cachedAtMs != null) {
      final driftMs = serverDt.millisecondsSinceEpoch - cachedAtMs;
      effectiveUtcMs = nowUtc.millisecondsSinceEpoch + driftMs;
    } else {
      effectiveUtcMs = nowUtc.millisecondsSinceEpoch;
    }

    return DateTime.fromMillisecondsSinceEpoch(
      effectiveUtcMs + offsetMinutes * 60000,
      isUtc: true,
    );
  }

  /// Extracts `offlineManifest` from any top-level or nested `/content` payload shape.
  static Map<String, dynamic>? extractManifest(Map<String, dynamic> responseData) {
    final direct = responseData['offlineManifest'];
    if (direct is Map) return Map<String, dynamic>.from(direct);

    final data = responseData['data'];
    if (data is Map) {
      final nested = data['offlineManifest'];
      if (nested is Map) return Map<String, dynamic>.from(nested);
      final dataSchedule = data['schedule'];
      if (dataSchedule is Map && dataSchedule['offlineManifest'] is Map) {
        return Map<String, dynamic>.from(dataSchedule['offlineManifest'] as Map);
      }
    }

    final schedule = responseData['schedule'];
    if (schedule is Map && schedule['offlineManifest'] is Map) {
      return Map<String, dynamic>.from(schedule['offlineManifest'] as Map);
    }

    return null;
  }

  /// Evaluates [manifest] against [wallNow] and builds a live `schedule`-shaped
  /// payload, or `null` if no region has eligible items at this moment.
  static Map<String, dynamic>? buildEvaluatedSchedulePayload({
    required Map<String, dynamic> manifest,
    required DateTime wallNow,
  }) {
    final layoutRaw = manifest['layout'];
    if (layoutRaw is! Map) return null;
    final layoutMap = Map<String, dynamic>.from(layoutRaw);
    final layout = LayoutConfig.fromJson(layoutMap);

    final schedulesRaw = manifest['schedules'] as List? ?? const [];
    final matchingSchedules = schedulesRaw
        .whereType<Map>()
        .map((s) => Map<String, dynamic>.from(s))
        .where((s) {
          final items = s['items'] as List? ?? const [];
          if (items.isEmpty) return false;
          final days = (s['daysOfWeek'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList();
          return isRuleActive(
            startDate: s['startDate']?.toString(),
            endDate: s['endDate']?.toString(),
            startTime: s['startTime']?.toString(),
            endTime: s['endTime']?.toString(),
            daysOfWeek: days,
            wallNow: wallNow,
          );
        })
        .toList();

    matchingSchedules.sort(
      (a, b) => ((b['priority'] as num?)?.toInt() ?? 0)
          .compareTo((a['priority'] as num?)?.toInt() ?? 0),
    );
    final activeSchedule =
        matchingSchedules.isNotEmpty ? matchingSchedules.first : null;

    final defaultScheduleItems = activeSchedule != null
        ? (activeSchedule['items'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];

    final campaignsRaw = manifest['campaigns'] as List? ?? const [];
    final activeCampaigns = campaignsRaw
        .whereType<Map>()
        .map((c) => Map<String, dynamic>.from(c))
        .where((c) {
          final days = (c['daysOfWeek'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList();
          return isRuleActive(
            startDate: c['startDate']?.toString(),
            endDate: c['endDate']?.toString(),
            startTime: c['startTime']?.toString(),
            endTime: c['endTime']?.toString(),
            daysOfWeek: days,
            wallNow: wallNow,
          );
        })
        .toList();

    final regionsData = <String, dynamic>{};
    var anyRegionHasItems = false;

    for (var idx = 0; idx < layout.regions.length; idx++) {
      final region = layout.regions[idx];
      final regionJsonList = layoutMap['regions'] as List? ?? const [];
      final rawRegion = idx < regionJsonList.length && regionJsonList[idx] is Map
          ? Map<String, dynamic>.from(regionJsonList[idx] as Map)
          : <String, dynamic>{};
      final regionCode = rawRegion['code']?.toString() ?? region.type;
      final isPrimaryRegion = regionCode == 'AD_1' || idx == 0;

      final regionAdItems = <Map<String, dynamic>>[];
      for (final campaign in activeCampaigns) {
        final targeting = (campaign['targeting'] as List? ?? const [])
            .whereType<Map>()
            .toList();
        final matchesRegion = targeting.isEmpty ||
            targeting.any((t) {
              final targetRegionId = t['layoutRegionId']?.toString();
              return targetRegionId == region.id ||
                  (isPrimaryRegion &&
                      (targetRegionId == null || targetRegionId.isEmpty));
            });
        if (matchesRegion && campaign['item'] is Map) {
          regionAdItems.add(
            Map<String, dynamic>.from(campaign['item'] as Map),
          );
        }
      }

      final merged = <Map<String, dynamic>>[];
      if (regionCode == 'AD_1') {
        var adIndex = 0;
        for (var i = 0; i < defaultScheduleItems.length; i++) {
          merged.add(defaultScheduleItems[i]);
          if (regionAdItems.isNotEmpty && (i + 1) % 3 == 0) {
            merged.add(regionAdItems[adIndex % regionAdItems.length]);
            adIndex++;
          }
        }
        if (defaultScheduleItems.isEmpty) {
          merged.addAll(regionAdItems);
        }
      } else {
        if (regionAdItems.isNotEmpty) {
          merged.addAll(regionAdItems);
        } else {
          merged.addAll(defaultScheduleItems);
        }
      }

      if (merged.isNotEmpty) {
        anyRegionHasItems = true;
      }

      regionsData[region.id] = {
        'loopContent': activeSchedule?['loopContent'] ?? true,
        'items': merged,
      };
    }

    if (!anyRegionHasItems) {
      return null;
    }

    return {
      'scheduleId': activeSchedule?['id'],
      'layout': layoutMap,
      'regionsData': regionsData,
    };
  }

  /// Collects all unique downloadable media entries across both currently
  /// active and future/dayparted manifest entries so they can be pre-cached.
  static List<PlaylistContent> extractAllManifestContents(
    Map<String, dynamic> manifest,
  ) {
    final byContentId = <String, PlaylistContent>{};

    void addItem(Map item) {
      final contentId = item['contentId']?.toString() ?? '';
      final url = item['url']?.toString() ?? '';
      final type = item['contentType']?.toString() ?? 'image';
      if (contentId.isEmpty || url.isEmpty) return;
      byContentId.putIfAbsent(
        contentId,
        () => PlaylistContent(
          contentId: contentId,
          url: url,
          type: type,
          durationSeconds: (item['durationSeconds'] as num?)?.toInt() ?? 30,
          regionId: 'PREFETCH',
          order: 0,
          campaignId: item['campaignId']?.toString(),
        ),
      );
    }

    for (final s in (manifest['schedules'] as List? ?? const [])) {
      if (s is Map) {
        for (final item in (s['items'] as List? ?? const [])) {
          if (item is Map) addItem(item);
        }
      }
    }

    for (final c in (manifest['campaigns'] as List? ?? const [])) {
      if (c is Map && c['item'] is Map) {
        addItem(c['item'] as Map);
      }
    }

    return byContentId.values.toList();
  }
}
