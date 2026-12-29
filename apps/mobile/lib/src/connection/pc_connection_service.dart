import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:superhands_protocol/protocol.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../pairing/paired_pc_store.dart';

/// Connection lifecycle shown across the mobile pairing screen.
enum PcConnectionPhase {
  unpaired,
  connecting,
  connected,
  reconnecting,
  error,
}

/// Immutable snapshot consumed by the mobile pairing UI.
@immutable
class PcConnectionSnapshot {
  const PcConnectionSnapshot({
    required this.phase,
    this.pairedPc,
    this.activeIp,
    this.latencyMs,
    this.errorMessage,
    this.retryAttempt = 0,
    this.remotePaused = false,
    this.youtubeMode = false,
    this.foregroundTitle = '',
    this.textBoxFocused = false,
  });

  final PcConnectionPhase phase;
  final PairingPayload? pairedPc;
  final String? activeIp;
  final int? latencyMs;
  final String? errorMessage;
  final int retryAttempt;
  final bool remotePaused;
  final bool youtubeMode;
  final String foregroundTitle;
  final bool textBoxFocused;

  PcConnectionSnapshot copyWith({
    PcConnectionPhase? phase,
    PairingPayload? pairedPc,
    bool clearPairedPc = false,
    String? activeIp,
    bool clearActiveIp = false,
    int? latencyMs,
    bool clearLatency = false,
    String? errorMessage,
    bool clearError = false,
    int? retryAttempt,
    bool? remotePaused,
    bool? youtubeMode,
    String? foregroundTitle,
    bool? textBoxFocused,
  }) {
    return PcConnectionSnapshot(
      phase: phase ?? this.phase,
      pairedPc: clearPairedPc ? null : (pairedPc ?? this.pairedPc),
      activeIp: clearActiveIp ? null : (activeIp ?? this.activeIp),
      latencyMs: clearLatency ? null : (latencyMs ?? this.latencyMs),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      retryAttempt: retryAttempt ?? this.retryAttempt,
      remotePaused: remotePaused ?? this.remotePaused,
      youtubeMode: youtubeMode ?? this.youtubeMode,
      foregroundTitle: foregroundTitle ?? this.foregroundTitle,
      textBoxFocused: textBoxFocused ?? this.textBoxFocused,
    );
  }
}

/// Controller contract consumed by the mobile pairing UI.
abstract class PcConnectionController extends ChangeNotifier {
  PcConnectionSnapshot get snapshot;

  Future<void> initialize();
  Future<void> pair(PairingPayload payload);
  Future<void> retryNow();
  Future<void> onAppResumed();
  Future<void> forgetPc();
  void sendMessage(ProtocolMessage message);
}

/// WebSocket client that authenticates with the PC token and auto-reconnects.
class PcConnectionService extends PcConnectionController {
  PcConnectionService({
    PairedPcStore? store,
    Duration connectTimeout = const Duration(seconds: 3),
    Duration? heartbeatInterval,
    Duration? heartbeatTimeout,
    Duration initialRetryDelay = const Duration(seconds: 1),
    Duration maxRetryDelay = const Duration(seconds: 5),
    this.deviceName = 'Android Phone',
  })  : _store = store ?? PairedPcStore(),
        _connectTimeout = connectTimeout,
        _heartbeatInterval =
            heartbeatInterval ?? ProtocolConstants.heartbeatInterval,
        _heartbeatTimeout =
            heartbeatTimeout ?? ProtocolConstants.heartbeatTimeout,
        _initialRetryDelay = initialRetryDelay,
        _maxRetryDelay = maxRetryDelay;

  final PairedPcStore _store;
  final Duration _connectTimeout;
  final Duration _heartbeatInterval;
  final Duration _heartbeatTimeout;
  final Duration _initialRetryDelay;
  final Duration _maxRetryDelay;
  final String deviceName;

  WebSocketChannel? _channel;
  StreamSubscription<Object?>? _subscription;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  DateTime? _lastServerActivityAt;
  String? _lastWorkingIp;
  int _seq = 0;
  int _connectGeneration = 0;
  bool _disposed = false;
  bool _fatalAuthError = false;

  PcConnectionSnapshot _snapshot = const PcConnectionSnapshot(
    phase: PcConnectionPhase.unpaired,
  );

  @override
  PcConnectionSnapshot get snapshot => _snapshot;

  @override
  Future<void> initialize() async {
    final saved = await _store.load();
    _lastWorkingIp = await _store.loadLastWorkingIp();
    if (saved == null) {
      _updateSnapshot(const PcConnectionSnapshot(phase: PcConnectionPhase.unpaired));
      return;
    }
    _updateSnapshot(
      PcConnectionSnapshot(
        phase: PcConnectionPhase.connecting,
        pairedPc: saved,
      ),
    );
    await _attemptConnect(saved);
  }

  @override
  Future<void> pair(PairingPayload payload) async {
    _fatalAuthError = false;
    _lastWorkingIp = null;
    await _store.save(payload);
    await _teardownConnection();
    _updateSnapshot(
      PcConnectionSnapshot(
        phase: PcConnectionPhase.connecting,
        pairedPc: payload,
      ),
    );
    await _attemptConnect(payload);
  }

  @override
  Future<void> retryNow() async {
    final pc = _snapshot.pairedPc;
    if (pc == null) {
      return;
    }
    _fatalAuthError = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _teardownConnection();
    _updateSnapshot(
      _snapshot.copyWith(
        phase: PcConnectionPhase.connecting,
        clearError: true,
        retryAttempt: 0,
      ),
    );
    await _attemptConnect(pc);
  }

  @override
  Future<void> onAppResumed() async {
    final pc = _snapshot.pairedPc;
    if (pc == null || _fatalAuthError) {
      return;
    }
    if (_snapshot.phase == PcConnectionPhase.reconnecting) {
      await retryNow();
    }
  }

  @override
  Future<void> forgetPc() async {
    _connectGeneration++;
    _fatalAuthError = false;
    await _teardownConnection();
    _lastWorkingIp = null;
    await _store.forget();
    _updateSnapshot(const PcConnectionSnapshot(phase: PcConnectionPhase.unpaired));
  }

  @override
  void sendMessage(ProtocolMessage message) {
    final channel = _channel;
    if (channel == null || _snapshot.phase != PcConnectionPhase.connected) {
      return;
    }
    try {
      channel.sink.add(message.encode());
    } on Object {
      // Drop errors; reconnect handler responds to socket teardown.
    }
  }

  int nextSeq() => ++_seq;

  Future<void> _attemptConnect(PairingPayload payload) async {
    final generation = ++_connectGeneration;
    final candidates = _orderedIps(payload);

    for (final ip in candidates) {
      if (_disposed || generation != _connectGeneration) {
        return;
      }

      _updateSnapshot(
        _snapshot.copyWith(
          phase: _snapshot.retryAttempt > 0
              ? PcConnectionPhase.reconnecting
              : PcConnectionPhase.connecting,
          activeIp: ip,
          clearError: true,
        ),
      );

      final uri = Uri(
        scheme: 'ws',
        host: ip,
        port: payload.port,
        path: ProtocolConstants.webSocketPath,
      );

      WebSocketChannel? channel;
      try {
        channel = IOWebSocketChannel.connect(
          uri,
          connectTimeout: _connectTimeout,
        );
        await channel.ready;
      } on Object {
        if (channel != null) {
          unawaited(channel.sink.close());
        }
        continue;
      }

      if (_disposed || generation != _connectGeneration) {
        unawaited(channel.sink.close());
        return;
      }

      _channel = channel;
      _lastServerActivityAt = DateTime.now();
      _subscription = channel.stream.listen(
        (Object? raw) => _handleServerMessage(payload, ip, generation, raw),
        onDone: () => _handleDisconnect(generation, 'Disconnected from PC.'),
        onError: (Object _) => _handleDisconnect(generation, 'Connection error.'),
        cancelOnError: true,
      );

      channel.sink.add(
        ProtocolMessage.hello(
          seq: nextSeq(),
          ts: DateTime.now().millisecondsSinceEpoch,
          token: payload.token,
          deviceName: deviceName,
        ).encode(),
      );
      return;
    }

    if (!_disposed && generation == _connectGeneration) {
      _scheduleReconnect(
        'Could not reach ${payload.pcName}. Check Wi-Fi, hotspot, and Windows Firewall.',
      );
    }
  }

  void _handleServerMessage(
    PairingPayload payload,
    String ip,
    int generation,
    Object? raw,
  ) {
    if (_disposed || generation != _connectGeneration || raw is! String) {
      return;
    }

    final ProtocolMessage message;
    try {
      message = ProtocolMessage.decode(raw);
    } on ProtocolException {
      return;
    }

    _lastServerActivityAt = DateTime.now();

    if (message.type == MessageType.welcome) {
      _lastWorkingIp = ip;
      unawaited(_store.save(payload, lastWorkingIp: ip));
      _startHeartbeat(payload.token, generation);
      _updateSnapshot(
        _snapshot.copyWith(
          phase: PcConnectionPhase.connected,
          pairedPc: payload,
          activeIp: ip,
          clearError: true,
          retryAttempt: 0,
        ),
      );
      return;
    }

    if (message.type == MessageType.pong) {
      final echoTs = message.payload['echoTs'];
      if (echoTs is int) {
        final rtt = DateTime.now().millisecondsSinceEpoch - echoTs;
        _updateSnapshot(_snapshot.copyWith(latencyMs: rtt >= 0 ? rtt : 0));
      }
      return;
    }

    if (message.type == MessageType.status) {
      final paused = message.payload['paused'];
      final yt = message.payload['youtubeMode'];
      final title = message.payload['foregroundTitle'];
      final textFocused = message.payload['textBoxFocused'];
      _updateSnapshot(
        _snapshot.copyWith(
          remotePaused: paused is bool ? paused : _snapshot.remotePaused,
          youtubeMode: yt is bool ? yt : _snapshot.youtubeMode,
          foregroundTitle: title is String ? title : _snapshot.foregroundTitle,
          textBoxFocused:
              textFocused is bool ? textFocused : _snapshot.textBoxFocused,
        ),
      );
      return;
    }

    if (message.type == MessageType.error) {
      final code = message.payload['code'];
      final errorText = message.payload['message'];
      final readable = errorText is String && errorText.isNotEmpty
          ? errorText
          : 'PC rejected the connection.';

      if (code == 'UNAUTHORIZED' ||
          code == 'TOKEN_ROTATED' ||
          code == 'UNSUPPORTED_VERSION') {
        _fatalAuthError = true;
        unawaited(_teardownConnection());
        _updateSnapshot(
          _snapshot.copyWith(
            phase: PcConnectionPhase.error,
            errorMessage: '$readable Scan the new QR code on your PC.',
            clearLatency: true,
          ),
        );
        return;
      }

      if (code == 'BUSY') {
        _fatalAuthError = true;
        unawaited(_teardownConnection());
        _updateSnapshot(
          _snapshot.copyWith(
            phase: PcConnectionPhase.error,
            errorMessage: readable,
            clearLatency: true,
          ),
        );
        return;
      }
    }
  }

  void _startHeartbeat(String token, int generation) {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      if (_disposed || generation != _connectGeneration) {
        return;
      }
      final lastSeen = _lastServerActivityAt;
      if (lastSeen != null &&
          DateTime.now().difference(lastSeen) > _heartbeatTimeout) {
        _handleDisconnect(generation, 'PC stopped responding.');
        return;
      }
      sendMessage(
        ProtocolMessage.ping(
          seq: nextSeq(),
          ts: DateTime.now().millisecondsSinceEpoch,
          token: token,
        ),
      );
    });
  }

  void _handleDisconnect(int generation, String reason) {
    if (_disposed || generation != _connectGeneration || _fatalAuthError) {
      return;
    }
    unawaited(_teardownConnection());
    if (_snapshot.pairedPc != null) {
      _scheduleReconnect(reason);
    }
  }

  void _scheduleReconnect(String reason) {
    final pc = _snapshot.pairedPc;
    if (_disposed || pc == null || _fatalAuthError) {
      return;
    }
    final nextAttempt = _snapshot.retryAttempt + 1;
    final multiplier = 1 << (nextAttempt - 1).clamp(0, 3);
    final rawMs = _initialRetryDelay.inMilliseconds * multiplier;
    final delayMs = rawMs.clamp(
      _initialRetryDelay.inMilliseconds,
      _maxRetryDelay.inMilliseconds,
    );

    _updateSnapshot(
      _snapshot.copyWith(
        phase: PcConnectionPhase.reconnecting,
        errorMessage: reason,
        clearLatency: true,
        retryAttempt: nextAttempt,
      ),
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!_disposed && !_fatalAuthError && _snapshot.pairedPc != null) {
        unawaited(_attemptConnect(pc));
      }
    });
  }

  List<String> _orderedIps(PairingPayload payload) {
    final last = _lastWorkingIp;
    if (last == null || !payload.ips.contains(last)) {
      return payload.ips;
    }
    return <String>[
      last,
      ...payload.ips.where((ip) => ip != last),
    ];
  }

  Future<void> _teardownConnection() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      await sub.cancel();
    }
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await channel.sink.close();
      } on Object {
        // Ignore close failures on dropped links.
      }
    }
    _lastServerActivityAt = null;
  }

  void _updateSnapshot(PcConnectionSnapshot next) {
    _snapshot = next;
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _connectGeneration++;
    _heartbeatTimer?.cancel();
    _reconnectTimer?.cancel();
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(channel.sink.close());
    }
    super.dispose();
  }
}
