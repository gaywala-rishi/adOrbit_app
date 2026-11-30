import 'package:flutter/foundation.dart';

/// Broadcasts live `screen:updated` payloads received over Socket.IO to UI widgets.
class ScreenUpdateNotifier {
  static final ValueNotifier<Map<String, dynamic>?> notifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  static void notify(Map<String, dynamic> payload) {
    notifier.value = Map<String, dynamic>.from(payload);
  }
}

