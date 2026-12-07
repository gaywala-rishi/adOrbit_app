import 'content_play_log.dart';

class SyncBatchRecord {
  final int? id;
  final String batchId;
  final String status; // 'pending' | 'resolved'
  final int itemCount;
  final int configuredBatchSize;
  final DateTime startedAt;
  final DateTime endedAt;
  final DateTime? syncedAt;
  final String? errorMessage;

  const SyncBatchRecord({
    this.id,
    required this.batchId,
    required this.status,
    required this.itemCount,
    required this.configuredBatchSize,
    required this.startedAt,
    required this.endedAt,
    this.syncedAt,
    this.errorMessage,
  });

  bool get isResolved => status == 'resolved';
  bool get isPending => status == 'pending';

  /// Groups pending logs (assumed oldest-first) into FIFO upload batches of [batchSize].
  static List<SyncBatchRecord> buildPendingBatches(
    List<ContentPlayLog> oldestFirstLogs,
    int batchSize,
  ) {
    if (oldestFirstLogs.isEmpty) return const [];
    final effectiveSize = batchSize < 1 ? 1 : batchSize;
    final batches = <SyncBatchRecord>[];

    for (var start = 0; start < oldestFirstLogs.length; start += effectiveSize) {
      final end = (start + effectiveSize < oldestFirstLogs.length)
          ? start + effectiveSize
          : oldestFirstLogs.length;
      final chunk = oldestFirstLogs.sublist(start, end);
      final batchNum = (start ~/ effectiveSize) + 1;
      batches.add(
        SyncBatchRecord(
          batchId: 'PENDING-$batchNum',
          status: 'pending',
          itemCount: chunk.length,
          configuredBatchSize: effectiveSize,
          startedAt: chunk.first.playedAt,
          endedAt: chunk.last.playedAt,
        ),
      );
    }

    return batches;
  }
}

