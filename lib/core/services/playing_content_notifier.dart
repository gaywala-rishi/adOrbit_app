import 'package:flutter/foundation.dart';
import '../../domain/models/playlist_content.dart';

class ActivePlayingItem {
  final String regionId;
  final String contentId;
  final int order;
  final Object owner;

  const ActivePlayingItem({
    required this.regionId,
    required this.contentId,
    required this.order,
    required this.owner,
  });
}

/// Tracks the currently playing [PlaylistContent] per layout region so UI
/// listeners (such as DiagnosticsHUD) update immediately on content transitions.
class PlayingContentNotifier {
  static final ValueNotifier<Map<String, ActivePlayingItem>> notifier =
      ValueNotifier<Map<String, ActivePlayingItem>>(<String, ActivePlayingItem>{});

  static void setPlaying({
    required String regionId,
    required PlaylistContent content,
    required Object owner,
  }) {
    final next = Map<String, ActivePlayingItem>.from(notifier.value);
    next[regionId] = ActivePlayingItem(
      regionId: regionId,
      contentId: content.contentId,
      order: content.order,
      owner: owner,
    );
    notifier.value = next;
  }

  static void clearForRegion({
    required String regionId,
    required Object owner,
  }) {
    final current = notifier.value[regionId];
    if (current == null || !identical(current.owner, owner)) {
      return;
    }
    final next = Map<String, ActivePlayingItem>.from(notifier.value);
    next.remove(regionId);
    notifier.value = next;
  }

  static bool isContentPlaying(
    PlaylistContent content,
    Map<String, ActivePlayingItem> activeMap,
  ) {
    final active = activeMap[content.regionId];
    if (active == null) return false;
    return active.contentId == content.contentId &&
        active.order == content.order;
  }
}

