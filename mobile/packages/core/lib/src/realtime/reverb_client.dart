import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';

import '../config/api_config.dart';
import '../network/api_client.dart';
import '../storage/token_storage.dart';
import 'realtime_socket.dart';

enum ReverbConnectionState {
  disabled,
  disconnected,
  connecting,
  connected,
}

class ReverbEvent {
  const ReverbEvent({
    required this.channel,
    required this.event,
    required this.data,
  });

  final String channel;
  final String event;
  final Map<String, dynamic> data;
}

class ReverbClient {
  ReverbClient({
    required ApiClient apiClient,
    required TokenStorage tokenStorage,
    String? baseUrl,
    String? wsUrl,
    String? appKey,
    String? hostHeader,
    void Function(String message)? onLog,
  })  : _apiClient = apiClient,
        _tokenStorage = tokenStorage,
        _baseUrl = baseUrl,
        _wsUrl = wsUrl,
        _appKey = appKey,
        _hostHeader = hostHeader ?? ApiConfig.hostHeader,
        _onLog = onLog {
    _state = _resolveUri() == null
        ? ReverbConnectionState.disabled
        : ReverbConnectionState.disconnected;
  }

  static String mitraChannel(String technicianPublicId) =>
      'private-mitra.$technicianPublicId';

  static String bookingChannel(String bookingPublicId) =>
      'private-booking.$bookingPublicId';

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final String? _baseUrl;
  final String? _wsUrl;
  final String? _appKey;
  final String _hostHeader;
  final void Function(String message)? _onLog;

  final StreamController<ReverbConnectionState> _stateController =
      StreamController<ReverbConnectionState>.broadcast();
  final Map<String, StreamController<ReverbEvent>> _channels = {};
  final Set<String> _activeChannels = {};
  final Set<String> _subscribingChannels = {};
  final Set<String> _subscribedChannels = {};

  RealtimeSocket? _socket;
  StreamSubscription<dynamic>? _socketSub;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  String? _socketId;
  int _socketEpoch = 0;
  int _reconnectAttempt = 0;
  bool _connecting = false;
  bool _disposed = false;
  bool _manualDisconnect = false;
  bool _fatalProtocolError = false;
  late ReverbConnectionState _state;

  ReverbConnectionState get connectionState => _state;

  Stream<ReverbConnectionState> get connectionStateStream =>
      _stateController.stream;

  bool get isEnabled => _resolveUri() != null;

  Stream<ReverbEvent> subscribe(String channelName) {
    final existing = _channels[channelName];
    if (existing != null && !existing.isClosed) {
      return existing.stream;
    }

    late final StreamController<ReverbEvent> controller;
    controller = StreamController<ReverbEvent>.broadcast(
      onListen: () => _addChannelInterest(channelName),
      onCancel: () {
        if (_channels[channelName] == controller && !controller.hasListener) {
          _channels.remove(channelName);
          _removeChannelInterest(channelName);
          unawaited(controller.close());
        }
      },
    );

    _channels[channelName] = controller;
    return controller.stream;
  }

  void reconnect() {
    if (_disposed || !isEnabled) {
      return;
    }
    _manualDisconnect = false;
    _fatalProtocolError = false;
    _reconnectAttempt = 0;
    if (_activeChannels.isNotEmpty) {
      unawaited(_ensureConnected());
    }
  }

  void disconnect() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pingTimer?.cancel();
    _pingTimer = null;
    _socketId = null;
    _subscribingChannels.clear();
    _subscribedChannels.clear();
    _socketEpoch++;

    final sub = _socketSub;
    _socketSub = null;
    final socket = _socket;
    _socket = null;
    _connecting = false;

    if (sub != null) {
      unawaited(sub.cancel());
    }
    if (socket != null) {
      unawaited(socket.close().catchError((_) {}));
    }

    if (isEnabled) {
      _setState(ReverbConnectionState.disconnected);
    }
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    disconnect();
    _activeChannels.clear();

    final controllers = _channels.values.toList();
    _channels.clear();
    for (final controller in controllers) {
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
    }

    unawaited(_stateController.close());
  }

  Uri? _resolveUri() {
    return ApiConfig.resolveReverbUri(
      baseUrlOverride: _baseUrl,
      wsUrlOverride: _wsUrl,
      appKeyOverride: _appKey,
    );
  }

  void _setState(ReverbConnectionState next) {
    if (_disposed || _state == next) {
      return;
    }
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void _log(String message) {
    _onLog?.call('[Reverb] $message');
  }

  void _addChannelInterest(String channelName) {
    if (_disposed) {
      return;
    }
    final isNew = _activeChannels.add(channelName);
    if (!isEnabled) {
      return;
    }
    _manualDisconnect = false;
    if (_socketId != null && _socket != null) {
      if (isNew || !_subscribedChannels.contains(channelName)) {
        unawaited(_authorizeAndSubscribe(channelName));
      }
    } else {
      unawaited(_ensureConnected());
    }
  }

  void _removeChannelInterest(String channelName) {
    _activeChannels.remove(channelName);
    _subscribingChannels.remove(channelName);
    final wasSubscribed = _subscribedChannels.remove(channelName);

    if (wasSubscribed && _socket != null) {
      _sendJson({
        'event': 'pusher:unsubscribe',
        'data': {'channel': channelName},
      });
    }

    if (_activeChannels.isEmpty) {
      disconnect();
    }
  }

  Future<void> _ensureConnected() async {
    if (_disposed ||
        _manualDisconnect ||
        _fatalProtocolError ||
        _connecting ||
        _socket != null ||
        _activeChannels.isEmpty) {
      return;
    }

    final uri = _resolveUri();
    if (uri == null) {
      _setState(ReverbConnectionState.disabled);
      return;
    }

    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      _setState(ReverbConnectionState.disconnected);
      return;
    }

    _connecting = true;
    _setState(ReverbConnectionState.connecting);
    final epoch = ++_socketEpoch;

    try {
      final headers = <String, dynamic>{
        if (_hostHeader.isNotEmpty) 'Host': _hostHeader,
      };
      final socket = await openRealtimeSocket(uri, headers: headers);

      if (_disposed ||
          _manualDisconnect ||
          epoch != _socketEpoch ||
          _activeChannels.isEmpty) {
        _connecting = false;
        await socket.close().catchError((_) {});
        return;
      }

      _socket = socket;
      _connecting = false;
      _socketSub = socket.stream.listen(
        (raw) => _handleRawMessage(epoch, raw),
        onError: (Object error) => _handleSocketClosed(epoch, error: error),
        onDone: () => _handleSocketClosed(epoch),
        cancelOnError: true,
      );
    } catch (error) {
      if (epoch == _socketEpoch) {
        _connecting = false;
        _log('Gagal terhubung: $error');
        _setState(ReverbConnectionState.disconnected);
        _scheduleReconnect();
      }
    }
  }

  void _handleRawMessage(int epoch, dynamic raw) {
    if (_disposed || epoch != _socketEpoch || raw is! String) {
      return;
    }

    Map<String, dynamic> frame;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return;
      }
      frame = decoded;
    } catch (_) {
      return;
    }

    final eventName = frame['event'] as String?;
    if (eventName == null || eventName.isEmpty) {
      return;
    }

    final channel = frame['channel'] as String?;
    final data = _decodePayload(frame['data']);

    switch (eventName) {
      case 'pusher:connection_established':
        final socketId = data['socket_id'] as String?;
        if (socketId == null || socketId.isEmpty) {
          return;
        }
        _socketId = socketId;
        _reconnectAttempt = 0;
        _setState(ReverbConnectionState.connected);
        _startPingTimer(data['activity_timeout']);
        for (final activeChannel in _activeChannels.toList()) {
          unawaited(_authorizeAndSubscribe(activeChannel));
        }
      case 'pusher:ping':
        _sendJson({'event': 'pusher:pong', 'data': <String, dynamic>{}});
      case 'pusher:pong':
        break;
      case 'pusher_internal:subscription_succeeded':
        if (channel != null) {
          _subscribingChannels.remove(channel);
          _subscribedChannels.add(channel);
        }
      case 'pusher:error':
        final code = data['code'];
        final message = data['message']?.toString() ?? 'Unknown error';
        _log('Error server ($code): $message');
        if (code == 4001 || code == 4004) {
          _fatalProtocolError = true;
          _reconnectTimer?.cancel();
        }
      default:
        if (channel == null || eventName.startsWith('pusher')) {
          return;
        }
        final controller = _channels[channel];
        if (controller != null && !controller.isClosed) {
          controller.add(
            ReverbEvent(
              channel: channel,
              event: eventName,
              data: data,
            ),
          );
        }
    }
  }

  Future<void> _authorizeAndSubscribe(String channelName) async {
    final socketId = _socketId;
    if (_disposed ||
        socketId == null ||
        _socket == null ||
        !_activeChannels.contains(channelName) ||
        _subscribingChannels.contains(channelName) ||
        _subscribedChannels.contains(channelName)) {
      return;
    }

    _subscribingChannels.add(channelName);

    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/broadcasting/auth',
        data: {
          'socket_id': socketId,
          'channel_name': channelName,
        },
      );

      if (_disposed ||
          _socketId != socketId ||
          !_activeChannels.contains(channelName)) {
        return;
      }

      final body = response.data;
      if (body is! Map) {
        _subscribingChannels.remove(channelName);
        return;
      }

      final auth = body['auth']?.toString() ?? '';
      if (auth.isEmpty) {
        _subscribingChannels.remove(channelName);
        return;
      }

      final subscribeData = <String, dynamic>{
        'auth': auth,
        'channel': channelName,
        if (body['channel_data'] != null) 'channel_data': body['channel_data'],
      };

      _sendJson({
        'event': 'pusher:subscribe',
        'data': subscribeData,
      });
    } on DioException catch (error) {
      _subscribingChannels.remove(channelName);
      final status = error.response?.statusCode;
      _log('Auth channel $channelName gagal (HTTP $status).');
      if (status == 401) {
        disconnect();
      }
    } catch (error) {
      _subscribingChannels.remove(channelName);
      _log('Auth channel $channelName error: $error');
    }
  }

  void _handleSocketClosed(int epoch, {Object? error}) {
    if (_disposed || epoch != _socketEpoch) {
      return;
    }
    if (error != null) {
      _log('Koneksi terputus: $error');
    }
    _pingTimer?.cancel();
    _pingTimer = null;
    _socketSub = null;
    _socket = null;
    _socketId = null;
    _connecting = false;
    _subscribingChannels.clear();
    _subscribedChannels.clear();
    _setState(ReverbConnectionState.disconnected);

    if (!_manualDisconnect && !_fatalProtocolError && _activeChannels.isNotEmpty) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_disposed || _manualDisconnect || _fatalProtocolError) {
      return;
    }
    _reconnectTimer?.cancel();
    final seconds = min(20, pow(2, min(_reconnectAttempt, 4)).toInt());
    _reconnectAttempt++;
    _reconnectTimer = Timer(Duration(seconds: seconds), () {
      if (!_disposed && !_manualDisconnect && _activeChannels.isNotEmpty) {
        unawaited(_ensureConnected());
      }
    });
  }

  void _startPingTimer(dynamic activityTimeoutRaw) {
    _pingTimer?.cancel();
    final rawSeconds = activityTimeoutRaw is num
        ? activityTimeoutRaw.toInt()
        : int.tryParse(activityTimeoutRaw?.toString() ?? '') ?? 30;
    final safeSeconds = rawSeconds.clamp(20, 90);
    _pingTimer = Timer.periodic(Duration(seconds: safeSeconds), (_) {
      if (_socket != null) {
        _sendJson({'event': 'pusher:ping', 'data': <String, dynamic>{}});
      }
    });
  }

  void _sendJson(Map<String, dynamic> payload) {
    final socket = _socket;
    if (socket == null) {
      return;
    }
    try {
      socket.send(jsonEncode(payload));
    } catch (error) {
      _log('Gagal kirim frame: $error');
    }
  }

  Map<String, dynamic> _decodePayload(dynamic rawData) {
    if (rawData is Map<String, dynamic>) {
      return rawData;
    }
    if (rawData is Map) {
      return Map<String, dynamic>.from(rawData);
    }
    if (rawData is String && rawData.isNotEmpty) {
      try {
        final parsed = jsonDecode(rawData);
        if (parsed is Map<String, dynamic>) {
          return parsed;
        }
        if (parsed is Map) {
          return Map<String, dynamic>.from(parsed);
        }
      } catch (_) {
        return <String, dynamic>{};
      }
    }
    return <String, dynamic>{};
  }
}