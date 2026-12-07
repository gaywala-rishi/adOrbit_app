import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import '../../../domain/models/screen_config.dart';
import '../../../domain/models/playlist_content.dart';
import '../../../domain/models/content_play_log.dart';
import '../../../domain/models/sync_batch_record.dart';
import 'isar_schemas.dart';

class DatabaseImplementation {
  static late Isar _isar;

  static Future<void> init() async {
    final dir = await getApplicationDocumentsDirectory();
    _isar = await Isar.open(
      [
        ScreenConfigSchemaSchema,
        PlaylistContentSchemaSchema,
        ContentPlayLogSchemaSchema,
        SyncBatchRecordSchemaSchema,
      ],
      directory: dir.path,
    );
  }

  static Future<void> saveConfig(ScreenConfig config) async {
    final existing = await _isar.screenConfigSchemas.where().findFirst();
    final schema = ScreenConfigSchema()
      ..id = existing?.id ?? Isar.autoIncrement
      ..screenId = config.screenId
      ..screenToken = config.screenToken
      ..heartbeatIntervalSeconds = config.heartbeatIntervalSeconds
      ..metricsUploadBatchSize = config.metricsUploadBatchSize
      ..syncIntervalMinutes = config.syncIntervalMinutes;
    
    await _isar.writeTxn(() => _isar.screenConfigSchemas.put(schema));
  }

  static Future<void> updateMetricsBatchSize(
    int batchSize, {
    String? screenId,
    String? screenToken,
  }) async {
    final clamped = batchSize.clamp(1, 500);
    final existing = await _isar.screenConfigSchemas.where().findFirst();
    final schema = ScreenConfigSchema()
      ..id = existing?.id ?? Isar.autoIncrement
      ..screenId = existing?.screenId ?? screenId ?? ''
      ..screenToken = existing?.screenToken ?? screenToken ?? ''
      ..heartbeatIntervalSeconds = existing?.heartbeatIntervalSeconds ?? 60
      ..metricsUploadBatchSize = clamped
      ..syncIntervalMinutes = existing?.syncIntervalMinutes ?? 15;

    await _isar.writeTxn(() => _isar.screenConfigSchemas.put(schema));
  }

  static Future<ScreenConfig?> getConfig() async {
    final schema = await _isar.screenConfigSchemas.where().findFirst();
    if (schema == null) return null;
    return ScreenConfig(
      id: schema.id,
      screenId: schema.screenId,
      screenToken: schema.screenToken,
      heartbeatIntervalSeconds: schema.heartbeatIntervalSeconds,
      metricsUploadBatchSize: schema.metricsUploadBatchSize,
      syncIntervalMinutes: schema.syncIntervalMinutes,
    );
  }

  static Future<void> updatePlaylist(List<PlaylistContent> contents) async {
    final schemas = contents.map((c) => PlaylistContentSchema()
      ..contentId = c.contentId
      ..url = c.url
      ..type = c.type
      ..durationSeconds = c.durationSeconds
      ..localPath = c.localPath
      ..isDownloaded = c.isDownloaded
      ..regionId = c.regionId
      ..order = c.order
      ..campaignId = c.campaignId
      ..scheduleId = c.scheduleId
    ).toList();

    await _isar.writeTxn(() async {
      await _isar.playlistContentSchemas.where().deleteAll();
      await _isar.playlistContentSchemas.putAll(schemas);
    });
  }

  static Future<List<PlaylistContent>> getPlaylistForRegion(String regionId) async {
    final schemas = await _isar.playlistContentSchemas
        .filter()
        .regionIdEqualTo(regionId)
        .sortByOrder()
        .findAll();
    
    return schemas.map((s) => PlaylistContent(
      id: s.id,
      contentId: s.contentId,
      url: s.url,
      type: s.type,
      durationSeconds: s.durationSeconds,
      localPath: s.localPath,
      isDownloaded: s.isDownloaded,
      regionId: s.regionId,
      order: s.order,
      campaignId: s.campaignId,
      scheduleId: s.scheduleId,
    )).toList();
  }

  static Future<List<PlaylistContent>> getAllContents() async {
    final schemas = await _isar.playlistContentSchemas.where().findAll();
    return schemas.map((s) => PlaylistContent(
      id: s.id,
      contentId: s.contentId,
      url: s.url,
      type: s.type,
      durationSeconds: s.durationSeconds,
      localPath: s.localPath,
      isDownloaded: s.isDownloaded,
      regionId: s.regionId,
      order: s.order,
      campaignId: s.campaignId,
      scheduleId: s.scheduleId,
    )).toList();
  }

  static Future<void> savePlaylistContent(PlaylistContent content) async {
    final schema = PlaylistContentSchema()
      ..id = content.id ?? Isar.autoIncrement
      ..contentId = content.contentId
      ..url = content.url
      ..type = content.type
      ..durationSeconds = content.durationSeconds
      ..localPath = content.localPath
      ..isDownloaded = content.isDownloaded
      ..regionId = content.regionId
      ..order = content.order
      ..campaignId = content.campaignId
      ..scheduleId = content.scheduleId;
    
    await _isar.writeTxn(() => _isar.playlistContentSchemas.put(schema));
  }

  static Future<void> logPlay(ContentPlayLog log) async {
    final schema = ContentPlayLogSchema()
      ..contentId = log.contentId
      ..campaignId = log.campaignId
      ..scheduleId = log.scheduleId
      ..layoutRegionId = log.layoutRegionId
      ..playedAt = log.playedAt
      ..durationSeconds = log.durationSeconds
      ..completed = log.completed
      ..errorMessage = log.errorMessage;
    
    await _isar.writeTxn(() => _isar.contentPlayLogSchemas.put(schema));
  }

  static List<ContentPlayLog> _mapLogs(List<ContentPlayLogSchema> schemas) {
    return schemas
        .map(
          (s) => ContentPlayLog(
            id: s.id,
            contentId: s.contentId,
            campaignId: s.campaignId,
            scheduleId: s.scheduleId,
            layoutRegionId: s.layoutRegionId,
            playedAt: s.playedAt,
            durationSeconds: s.durationSeconds,
            completed: s.completed,
            errorMessage: s.errorMessage,
          ),
        )
        .toList();
  }

  static Future<List<ContentPlayLog>> getPendingLogs(int limit) async {
    final schemas = await _isar.contentPlayLogSchemas
        .where()
        .sortByPlayedAt()
        .limit(limit)
        .findAll();
    return _mapLogs(schemas);
  }

  static Future<int> getPendingLogsCount() async {
    return _isar.contentPlayLogSchemas.count();
  }

  static Future<List<ContentPlayLog>> getPendingLogsPaginated({
    required int offset,
    required int limit,
  }) async {
    final schemas = await _isar.contentPlayLogSchemas
        .where()
        .sortByPlayedAtDesc()
        .offset(offset)
        .limit(limit)
        .findAll();
    return _mapLogs(schemas);
  }

  static Future<List<SyncBatchRecord>> getPendingBatches(int batchSize) async {
    final schemas = await _isar.contentPlayLogSchemas
        .where()
        .sortByPlayedAt()
        .findAll();
    return SyncBatchRecord.buildPendingBatches(_mapLogs(schemas), batchSize);
  }

  static Future<void> saveResolvedBatch(SyncBatchRecord batch) async {
    final schema = SyncBatchRecordSchema()
      ..batchId = batch.batchId
      ..status = batch.status
      ..itemCount = batch.itemCount
      ..configuredBatchSize = batch.configuredBatchSize
      ..startedAt = batch.startedAt
      ..endedAt = batch.endedAt
      ..syncedAt = batch.syncedAt ?? DateTime.now()
      ..errorMessage = batch.errorMessage;

    await _isar.writeTxn(() async {
      await _isar.syncBatchRecordSchemas.put(schema);
      final total = await _isar.syncBatchRecordSchemas.count();
      if (total > 500) {
        final overflow = await _isar.syncBatchRecordSchemas
            .where()
            .sortBySyncedAt()
            .limit(total - 500)
            .findAll();
        await _isar.syncBatchRecordSchemas
            .deleteAll(overflow.map((e) => e.id).toList());
      }
    });
  }

  static Future<List<SyncBatchRecord>> getResolvedBatches({int limit = 200}) async {
    final schemas = await _isar.syncBatchRecordSchemas
        .where()
        .sortBySyncedAtDesc()
        .limit(limit)
        .findAll();
    return schemas
        .map(
          (s) => SyncBatchRecord(
            id: s.id,
            batchId: s.batchId,
            status: s.status,
            itemCount: s.itemCount,
            configuredBatchSize: s.configuredBatchSize,
            startedAt: s.startedAt,
            endedAt: s.endedAt,
            syncedAt: s.syncedAt,
            errorMessage: s.errorMessage,
          ),
        )
        .toList();
  }

  static Future<void> deleteLogs(List<int> ids) async {
    await _isar.writeTxn(() => _isar.contentPlayLogSchemas.deleteAll(ids));
  }

  static Future<void> clearDatabase() async {
    await _isar.writeTxn(() async {
      await _isar.screenConfigSchemas.where().deleteAll();
      await _isar.playlistContentSchemas.where().deleteAll();
      await _isar.contentPlayLogSchemas.where().deleteAll();
      await _isar.syncBatchRecordSchemas.where().deleteAll();
    });
  }
}
