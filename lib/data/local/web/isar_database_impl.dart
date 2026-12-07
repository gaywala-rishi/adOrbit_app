import 'package:flutter/foundation.dart';
import '../../../domain/models/screen_config.dart';
import '../../../domain/models/playlist_content.dart';
import '../../../domain/models/content_play_log.dart';
import '../../../domain/models/sync_batch_record.dart';

class DatabaseImplementation {
  static Future<void> init() async {
    // No-op for web or use local storage
    debugPrint('Database initialized for Web (MOCK)');
  }

  static Future<void> saveConfig(ScreenConfig config) async {}
  static Future<ScreenConfig?> getConfig() async => null;
  static Future<void> updateMetricsBatchSize(
    int batchSize, {
    String? screenId,
    String? screenToken,
  }) async {}
  
  static Future<void> updatePlaylist(List<PlaylistContent> contents) async {}
  
  static Future<List<PlaylistContent>> getPlaylistForRegion(String regionId) async => [];
  
  static Future<List<PlaylistContent>> getAllContents() async => [];
  
  static Future<void> savePlaylistContent(PlaylistContent content) async {}

  static Future<void> logPlay(ContentPlayLog log) async {}
  
  static Future<List<ContentPlayLog>> getPendingLogs(int limit) async => [];

  static Future<int> getPendingLogsCount() async => 0;

  static Future<List<ContentPlayLog>> getPendingLogsPaginated({
    required int offset,
    required int limit,
  }) async =>
      [];

  static Future<List<SyncBatchRecord>> getPendingBatches(int batchSize) async =>
      [];

  static Future<void> saveResolvedBatch(SyncBatchRecord batch) async {}

  static Future<List<SyncBatchRecord>> getResolvedBatches({int limit = 200}) async =>
      [];

  static Future<void> deleteLogs(List<int> ids) async {}

  static Future<void> clearDatabase() async {}
}
