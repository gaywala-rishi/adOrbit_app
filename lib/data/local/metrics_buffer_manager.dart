import 'package:flutter/foundation.dart';
import '../local/isar_database_manager.dart';
import '../../core/network/dio_client.dart';
import '../../core/services/secure_storage_service.dart';
import '../../domain/models/sync_batch_record.dart';

class MetricsBufferManager {
  static final MetricsBufferManager _instance = MetricsBufferManager._internal();
  factory MetricsBufferManager() => _instance;
  MetricsBufferManager._internal();

  /// Incremented whenever buffered/resolved batch state or batch size changes.
  static final ValueNotifier<int> syncStateVersion = ValueNotifier<int>(0);

  final DioClient _dioClient = DioClient();
  bool _isSyncing = false;

  Future<void> syncMetrics() async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final secureStorage = SecureStorageService();
      final screenId = await secureStorage.getScreenId() ?? 'MOCK-ID';
      final screenToken = await secureStorage.getScreenToken() ?? '';

      while (true) {
        final config = await IsarDatabaseManager.getConfig();
        final batchSize = (config?.metricsUploadBatchSize ?? 50).clamp(1, 500);
        if (config == null && screenId != 'MOCK-ID' && screenToken.isNotEmpty) {
          await IsarDatabaseManager.updateMetricsBatchSize(
            batchSize,
            screenId: screenId,
            screenToken: screenToken,
          );
        }

        final pendingLogs = await IsarDatabaseManager.getPendingLogs(batchSize);
        if (pendingLogs.isEmpty) {
          break;
        }

        final payload = pendingLogs
            .map(
              (log) => {
                'contentId': log.contentId,
                'creativeId': log.contentId,
                'campaignId': log.campaignId,
                'scheduleId': log.scheduleId,
                'regionId': log.layoutRegionId,
                'layoutRegionId': log.layoutRegionId,
                'playedAt': log.playedAt.toIso8601String(),
                'startedAt': log.playedAt.toIso8601String(),
                'duration': log.durationSeconds,
                'durationSeconds': log.durationSeconds,
                'completed': log.completed,
                'completedFully': log.completed,
                if (log.errorMessage != null) 'errorMessage': log.errorMessage,
              },
            )
            .toList();

        final response = await _dioClient.dio.post(
          '/android/screens/$screenId/metrics',
          data: {'plays': payload, 'logs': payload},
        );

        if (response.statusCode == 200) {
          final idsToDelete =
              pendingLogs.where((l) => l.id != null).map((l) => l.id!).toList();
          if (idsToDelete.isNotEmpty) {
            await IsarDatabaseManager.deleteLogs(idsToDelete);
          }

          await IsarDatabaseManager.saveResolvedBatch(
            SyncBatchRecord(
              batchId: 'BATCH-${DateTime.now().millisecondsSinceEpoch}',
              status: 'resolved',
              itemCount: pendingLogs.length,
              configuredBatchSize: batchSize,
              startedAt: pendingLogs.first.playedAt,
              endedAt: pendingLogs.last.playedAt,
              syncedAt: DateTime.now(),
            ),
          );

          await secureStorage.incrementSyncedLogsCount(pendingLogs.length);
          syncStateVersion.value++;
          debugPrint('Synced batch of ${pendingLogs.length} metrics');

          if (pendingLogs.length < batchSize) {
            break;
          }
        } else {
          break;
        }
      }
    } catch (e) {
      debugPrint('Metrics sync failed: $e');
    } finally {
      _isSyncing = false;
    }
  }
}
