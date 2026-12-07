import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../network/dio_client.dart';
import '../../data/local/isar_database_manager.dart';
import '../../data/local/metrics_buffer_manager.dart';
import 'orientation_service.dart';
import 'screen_update_notifier.dart';
import 'secure_storage_service.dart';

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  io.Socket? _socket;
  String? _activeToken;
  final Map<String, Map<String, dynamic>> _lastPlaybackByRegion = {};

  // Check if socket client is connected
  bool get isConnected => _socket?.connected ?? false;

  // Dynamic listeners for quick action callbacks
  Function()? _onSyncCommand;
  Function()? _onRebootCommand;
  Function(Map<String, dynamic> data)? _onScreenUpdated;

  // Initialize pairing WebSocket (unauthenticated session)
  void initPairingSocket({
    required String serialNumber,
    required Function(String screenId, String token, String? orientation) onPaired,
  }) {
    _cleanup();

    // Derive WebSocket URL from REST base URL (e.g. http://192.168.1.79:3000/api/v1 -> http://192.168.1.79:3000)
    final String baseUrl = DioClient.activeBaseUrl.replaceAll('/api/v1', '');
    debugPrint('[SocketService] Connecting pairing socket to $baseUrl...');

    final options = io.OptionBuilder()
        .setTransports(['websocket'])
        .disableAutoConnect()
        .build();
    options['forceNew'] = true;

    _socket = io.io(baseUrl, options);

    _socket!.onConnect((_) {
      debugPrint('[SocketService] Connected. Emitting join:pairing for device $serialNumber');
      _socket!.emit('join:pairing', {'serialNumber': serialNumber});
    });

    _socket!.on('screen:paired', (data) {
      debugPrint('[SocketService] Received screen:paired event: $data');
      if (data is Map) {
        final screenId = data['screenId']?.toString();
        final token = data['screenToken']?.toString();
        final orientation = data['orientation']?.toString();
        if (screenId != null && token != null) {
          onPaired(screenId, token, orientation);
        }
      }
    });

    _socket!.onDisconnect((_) {
      debugPrint('[SocketService] Pairing socket disconnected');
    });

    _socket!.connect();
  }

  // Initialize telemetry & command WebSocket (authenticated session)
  void initAuthenticatedSocket({
    required String token,
    Function()? onSyncCommand,
    Function()? onRebootCommand,
    Function(Map<String, dynamic> data)? onScreenUpdated,
  }) {
    if (_socket != null && _activeToken == token) {
      _onSyncCommand = onSyncCommand ?? _onSyncCommand;
      _onRebootCommand = onRebootCommand ?? _onRebootCommand;
      _onScreenUpdated = onScreenUpdated ?? _onScreenUpdated;
      if (!_socket!.connected) {
        _socket!.connect();
      }
      return;
    }

    _cleanup();

    _activeToken = token;
    _onSyncCommand = onSyncCommand;
    _onRebootCommand = onRebootCommand;
    _onScreenUpdated = onScreenUpdated;

    final String baseUrl = DioClient.activeBaseUrl.replaceAll('/api/v1', '');
    debugPrint('[SocketService] Connecting authenticated socket to $baseUrl...');

    final options = io.OptionBuilder()
        .setTransports(['websocket'])
        .setAuth({'token': token})
        .setQuery({'token': token}) // Query fallback to ensure compatibility
        .disableAutoConnect()
        .build();
    options['forceNew'] = true;

    _socket = io.io(baseUrl, options);

    _socket!.onConnect((_) {
      debugPrint('[SocketService] Authenticated socket connected.');
      for (final entry in _lastPlaybackByRegion.values) {
        _socket!.emit('screen:playback', entry);
      }
    });

    // Handle Quick Action: Ping
    _socket!.on('action:ping', (data) {
      debugPrint('[SocketService] Received action:ping command: $data');
      if (data is Map) {
        final timestampStr = data['timestamp']?.toString();
        if (timestampStr != null) {
          final reqTime = DateTime.tryParse(timestampStr);
          final latencyMs = reqTime != null 
              ? DateTime.now().difference(reqTime).inMilliseconds 
              : 0;

          // Respond back instantly with latency and diagnostics stats
          _socket!.emit('action:ping:response', {
            'timestamp': timestampStr,
            'latency': latencyMs,
            'diagnostics': {
              'platform': 'android',
              'timestamp': DateTime.now().toIso8601String(),
            }
          });
          debugPrint('[SocketService] Dispatched action:ping:response to server.');
        }
      }
    });

    // Handle Quick Action: Sync Content
    _socket!.on('action:sync', (_) {
      debugPrint('[SocketService] Received action:sync command');
      if (_onSyncCommand != null) {
        _onSyncCommand!();
      }
    });

    // Handle Quick Action: Reboot
    _socket!.on('action:reboot', (_) {
      debugPrint('[SocketService] Received action:reboot command');
      if (_onRebootCommand != null) {
        _onRebootCommand!();
      }
    });

    // Handle Admin Screen Update
    _socket!.on('screen:updated', (data) async {
      debugPrint('[SocketService] Received screen:updated event: $data');
      if (data is Map) {
        final payload = Map<String, dynamic>.from(data);

        final rawOrientation = OrientationService.extractFromPayload(payload);
        if (rawOrientation != null) {
          await OrientationService.applyOrientation(rawOrientation);
        }

        final screenName = payload['screenName']?.toString();
        final venue = payload['venue'];
        if (screenName != null || venue is Map) {
          final secureStorage = SecureStorageService();
          final existing = await secureStorage.getScreenDetails();
          final venueMap =
              venue is Map ? Map<String, dynamic>.from(venue) : <String, dynamic>{};
          final nextScreenName = screenName ?? existing['screenName']!;
          final nextVenueName =
              venueMap['name']?.toString() ?? existing['venueName']!;
          final address = venueMap['address']?.toString() ?? '';
          final city = venueMap['city']?.toString() ?? '';
          final combinedAddress = [address, city]
              .where((part) => part.trim().isNotEmpty)
              .join(', ');
          await secureStorage.saveScreenDetails(
            nextScreenName,
            nextVenueName,
            combinedAddress.isNotEmpty
                ? combinedAddress
                : existing['venueAddress']!,
          );
        }

        final config = payload['config'];
        if (config is Map && config['metricsUploadBatchSize'] != null) {
          final batchSize = (config['metricsUploadBatchSize'] as num?)?.toInt();
          if (batchSize != null && batchSize >= 1) {
            await IsarDatabaseManager.updateMetricsBatchSize(batchSize);
            MetricsBufferManager.syncStateVersion.value++;
          }
        }

        ScreenUpdateNotifier.notify(payload);
        _onScreenUpdated?.call(payload);
      }
    });

    // Handle live sync batch-size configuration pushed by Admin Profile
    _socket!.on('config:updated', (data) async {
      debugPrint('[SocketService] Received config:updated event: $data');
      if (data is Map) {
        final batchSize = (data['metricsUploadBatchSize'] as num?)?.toInt();
        if (batchSize != null && batchSize >= 1) {
          final secureStorage = SecureStorageService();
          await IsarDatabaseManager.updateMetricsBatchSize(
            batchSize,
            screenId: await secureStorage.getScreenId(),
            screenToken: await secureStorage.getScreenToken(),
          );
          MetricsBufferManager.syncStateVersion.value++;
        }
      }
    });

    _socket!.onDisconnect((_) {
      debugPrint('[SocketService] Authenticated socket disconnected');
    });

    _socket!.connect();
  }

  // Stream telemetry logs over WebSocket
  void emitTelemetry(Map<String, dynamic> vitals) {
    if (_socket != null && _socket!.connected) {
      debugPrint('[SocketService] Streaming telemetry: $vitals');
      _socket!.emit('screen:telemetry', vitals);
    } else {
      debugPrint('[SocketService] Telemetry skipped: socket client is disconnected');
    }
  }

  // Stream currently playing and next-up content per region over WebSocket
  void emitPlaybackState({
    required String regionId,
    required String contentId,
    String? campaignId,
    String? scheduleId,
    String? nextContentId,
    String? nextCampaignId,
    int? durationSeconds,
    int? playlistIndex,
  }) {
    final payload = <String, dynamic>{
      'regionId': regionId,
      'contentId': contentId,
      if (campaignId != null && campaignId.isNotEmpty) 'campaignId': campaignId,
      if (scheduleId != null && scheduleId.isNotEmpty) 'scheduleId': scheduleId,
      if (nextContentId != null && nextContentId.isNotEmpty)
        'nextContentId': nextContentId,
      if (nextCampaignId != null && nextCampaignId.isNotEmpty)
        'nextCampaignId': nextCampaignId,
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (playlistIndex != null) 'playlistIndex': playlistIndex,
      'startedAt': DateTime.now().toUtc().toIso8601String(),
    };
    _lastPlaybackByRegion[regionId] = payload;
    if (_socket != null && _socket!.connected) {
      _socket!.emit('screen:playback', payload);
    }
  }

  // Close and cleanup socket connections
  void dispose() {
    _cleanup();
  }

  void _cleanup() {
    if (_socket != null) {
      _socket!.clearListeners();
      _socket!.disconnect();
      _socket!.close();
      _socket = null;
      _activeToken = null;
      _onSyncCommand = null;
      _onRebootCommand = null;
      _onScreenUpdated = null;
      debugPrint('[SocketService] Disconnected and cleaned up.');
    }
  }
}
