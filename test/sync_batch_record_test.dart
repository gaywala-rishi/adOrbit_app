import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/domain/models/content_play_log.dart';
import 'package:adscreen_revenue/domain/models/sync_batch_record.dart';

void main() {
  group('SyncBatchRecord.buildPendingBatches', () {
    List<ContentPlayLog> makeLogs(int count) {
      final base = DateTime(2026, 12, 7, 10, 0, 0);
      return List.generate(
        count,
        (i) => ContentPlayLog(
          id: i + 1,
          contentId: 'content-${i % 3}',
          campaignId: 'camp-1',
          scheduleId: 'sched-1',
          layoutRegionId: 'AD_1',
          playedAt: base.add(Duration(seconds: i * 10)),
          durationSeconds: 10,
        ),
      );
    }

    test('returns empty list for empty logs', () {
      expect(SyncBatchRecord.buildPendingBatches(const [], 50), isEmpty);
    });

    test('chunks more than 1000 logs cleanly without truncation', () {
      final logs = makeLogs(1250);
      final batches = SyncBatchRecord.buildPendingBatches(logs, 50);

      expect(batches.length, 25);
      expect(batches.first.batchId, 'PENDING-1');
      expect(batches.first.itemCount, 50);
      expect(batches.last.batchId, 'PENDING-25');
      expect(batches.last.itemCount, 50);
      final totalItems = batches.fold<int>(0, (sum, b) => sum + b.itemCount);
      expect(totalItems, 1250);
    });

    test('regroups logs according to custom batch size including remainder', () {
      final logs = makeLogs(120);
      final batches = SyncBatchRecord.buildPendingBatches(logs, 25);

      expect(batches.length, 5);
      expect(batches.map((b) => b.itemCount).toList(), [25, 25, 25, 25, 20]);
      expect(batches.first.startedAt, logs[0].playedAt);
      expect(batches.first.endedAt, logs[24].playedAt);
      expect(batches.last.startedAt, logs[100].playedAt);
      expect(batches.last.endedAt, logs[119].playedAt);
      expect(batches.every((b) => b.isPending && !b.isResolved), isTrue);
    });

    test('clamps invalid batch size below 1 to 1', () {
      final logs = makeLogs(3);
      final batches = SyncBatchRecord.buildPendingBatches(logs, 0);
      expect(batches.length, 3);
      expect(batches.every((b) => b.configuredBatchSize == 1), isTrue);
    });
  });
}
