import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:superhands_protocol/protocol.dart';

import 'network_discovery.dart';
import 'pairing_store.dart';

/// Lifecycle state of the desktop pairing & WebSocket receiver server.
enum DesktopServerPhase {
  starting,
  waitingForPhone,
  connected,
  error,
}

/// Immutable UI snapshot exposed by [DesktopServerController].
@immutable
class DesktopServerSnapshot {
  const DesktopServerSnapshot({
    required this.phase,
    required this.ips,
    required this.port,
    required this.token,
    required this.pcName,
    this.connectedDeviceName,
    this.connectedAddress,
    this.lastError,
    this.lastDisconnectReason,
    this.rejectedCount = 0,
    this.lastLatencyMs,
  });

  final DesktopServerPhase phase;
  final List<String> ips;
  final int port;
  final String token;
  final String pcName;
  final String? connectedDeviceName;
  final String? connectedAddress;
  final String? lastError;
  final String? lastDisconnectReason;
  final int rejectedCount;
  final int? lastLatencyMs;

  bool get hasPairingData => ips.isNotEmpty && port > 0 && token.isNotEmpty;

  PairingPayload? get pairingPayload {
    if (!hasPairingData) {
      return null;
    }
    return PairingPayload(
      ips: ips,
      port: port,
      token: token,
      pcName: pcName,
    );
  }

  DesktopServerSnapshot copyWith({
    DesktopServerPhase? phase,
    List<String>? ips,
    int? port,
    String? token,
    String? pcName,
    String? connectedDeviceName,
    bool clearConnectedDevice = false,
    String? connectedAddress,
    bool clearConnectedAddress = false,
    String? lastError,
    bool clearError = false,
    String? lastDisconnectReason,
    bool clearDisconnectReason = false,
    int? rejectedCount,
    int? lastLatencyMs,
    bool clearLatency = false,
  }) {
    return DesktopServerSnapshot(
      phase: phase ?? this.phase,
      ips: ips ?? this.ips,
      port: port ?? this.port,
      token: token ?? this.token,
      pcName: pcName ?? this.pcName,
      connectedDeviceName: clearConnectedDevice
          ? null
          : (connectedDeviceName ?? this.connectedDeviceName),
      connectedAddress: clearConnectedAddress
          ? null
          : (connectedAddress ?? this.connectedAddress),
      lastError: clearError ? null : (lastError ?? this.lastError),
      lastDisconnectReason: clearDisconnectReason
          ? null
          : (lastDisconnectReason ?? this.lastDisconnectReason),
      rejectedCount: rejectedCount ?? this.rejectedCount,
      lastLatencyMs: clearLatency ? null : (lastLatencyMs ?? this.lastLatencyMs),
    );
  }
}

/// Controller contract consumed by the desktop dashboard UI.
abstract class DesktopServerController extends ChangeNotifier {
  DesktopServerSnapshot get snapshot;

  Future<void> start();
  Future<void> refreshNetwork();
  Future<void> regenerateToken();
  Future<void> disconnectPhone();
}

/// Single-client authenticated WebSocket server hosted on the Windows PC.
class DesktopWsServer extends DesktopServerController {
  DesktopWsServer({
    PairingStore? pairingStore,
    NetworkDiscovery? networkDiscovery,
    InternetAddress? bindAddress,
    int this._preferredPort = ProtocolConstants.defaultPort,
    Duration? heartbeatCheckInterval,
    Duration? heartbeatTimeout,
    Future<List<String>> Function()? this._ipProvider,
    this.onAuthenticatedMessage,
    this.onClientConnected,
    this.onClientDisconnected,
  })  : _pairingStore = pairingStore ?? PairingStore(),
        _networkDiscovery = networkDiscovery ?? const NetworkDiscovery(),
        _bindAddress = bindAddress ?? InternetAddress.anyIPv4,
        _heartbeatCheckInterval =
            heartbeatCheckInterval ?? ProtocolConstants.heartbeatInterval,
        _heartbeatTimeout =
            heartbeatTimeout ?? ProtocolConstants.heartbeatTimeout;

  final PairingStore _pairingStore;
  final NetworkDiscovery _networkDiscovery;
  final InternetAddress _bindAddress;
  final int _preferredPort;
  final Duration _heartbeatCheckInterval;
  final Duration _heartbeatTimeout;
  final Future<List<String>> Function()? _ipProvider;

  /// Hook invoked for authenticated control messages (used in Phases 3–5).
  final void Function(ProtocolMessage message)? onAuthenticatedMessage;

  /// Hook invoked right after a phone finishes the `hello`/`welcome` handshake.
  final VoidCallback? onClientConnected;

  /// Hook invoked when an active client disconnects or times out (safety release).
  final VoidCallback? onClientDisconnected;

  HttpServer? _httpServer;
  WebSocket? _activeSocket;
  final Map<WebSocket, StreamSubscription<Object?>> _socketSubscriptions =
      <WebSocket, StreamSubscription<Object?>>{};
  Timer? _heartbeatTimer;
  DateTime? _lastClientMessageAt;
  int _serverSeq = 0;
  bool _disposed = false;

  DesktopServerSnapshot _snapshot = const DesktopServerSnapshot(
    phase: DesktopServerPhase.starting,
    ips: <String>[],
    port: ProtocolConstants.defaultPort,
    token: '',
    pcName: 'Windows-PC',
  );

  @override
  DesktopServerSnapshot get snapshot => _snapshot;

  @override
  Future<void> start() async {
    _updateSnapshot(
      _snapshot.copyWith(
        phase: DesktopServerPhase.starting,
        clearError: true,
        clearConnectedDevice: true,
        clearConnectedAddress: true,
        clearLatency: true,
      ),
    );

    try {
      await _shutdownServer();
      final token = await _pairingStore.loadOrCreateToken();
      final ips = await _discoverIps();
      final pcName = _networkDiscovery.localHostname();
      final server = await _bindServer();

      _httpServer = server;
      server.listen(
        _handleHttpRequest,
        onError: (Object error) {
          _updateSnapshot(
            _snapshot.copyWith(
              phase: DesktopServerPhase.error,
              lastError: 'Server socket error: $error',
            ),
          );
        },
      );

      _heartbeatTimer = Timer.periodic(
        _heartbeatCheckInterval,
        (_) => _checkHeartbeat(),
      );

      _updateSnapshot(
        _snapshot.copyWith(
          phase: DesktopServerPhase.waitingForPhone,
          ips: ips,
          port: server.port,
          token: token,
          pcName: pcName,
          clearError: true,
          clearConnectedDevice: true,
          clearConnectedAddress: true,
          clearLatency: true,
        ),
      );
    } on Object catch (error) {
      _updateSnapshot(
        _snapshot.copyWith(
          phase: DesktopServerPhase.error,
          lastError: 'Could not start pairing server: $error',
        ),
      );
    }
  }

  @override
  Future<void> refreshNetwork() async {
    try {
      final ips = await _discoverIps();
      final pcName = _networkDiscovery.localHostname();
      _updateSnapshot(_snapshot.copyWith(ips: ips, pcName: pcName));
    } on Object catch (error) {
      _updateSnapshot(
        _snapshot.copyWith(lastError: 'Could not read network interfaces: $error'),
      );
    }
  }

  @override
  Future<void> regenerateToken() async {
    final newToken = await _pairingStore.regenerateToken();
    await _closeActiveClient(
      reasonCode: 'TOKEN_ROTATED',
      reasonMessage: 'Pairing code was regenerated on the PC.',
      uiReason: 'Pairing code changed. Scan the new QR code on your phone.',
      wsCode: WebSocketStatus.policyViolation,
    );
    _updateSnapshot(
      _snapshot.copyWith(
        token: newToken,
        phase: _httpServer != null
            ? DesktopServerPhase.waitingForPhone
            : DesktopServerPhase.error,
        clearError: _httpServer != null,
      ),
    );
  }

  @override
  Future<void> disconnectPhone() async {
    await _closeActiveClient(
      reasonCode: 'DISCONNECTED_BY_PC',
      reasonMessage: 'Disconnected from the PC dashboard.',
      uiReason: 'Disconnected manually from the PC.',
      wsCode: WebSocketStatus.normalClosure,
    );
  }

  Future<List<String>> _discoverIps() async {
    final provider = _ipProvider;
    if (provider != null) {
      return provider();
    }
    return _networkDiscovery.listLocalIpv4Addresses();
  }

  Future<HttpServer> _bindServer() async {
    try {
      return await HttpServer.bind(_bindAddress, _preferredPort);
    } on SocketException {
      if (_preferredPort == 0) {
        rethrow;
      }
      return HttpServer.bind(_bindAddress, 0);
    }
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    if (request.uri.path != ProtocolConstants.webSocketPath) {
      request.response.statusCode = HttpStatus.notFound;
      request.response.write('Not found');
      await request.response.close();
      return;
    }

    if (!WebSocketTransformer.isUpgradeRequest(request)) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.write('Expected WebSocket upgrade');
      await request.response.close();
      return;
    }

    final remoteAddress = request.connectionInfo?.remoteAddress.address ?? 'unknown';
    final WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(request);
    } on Object {
      return;
    }

    // Stored in _socketSubscriptions and cancelled in _closeActiveClient / dispose.
    // ignore: cancel_subscriptions
    final subscription = socket.listen(
      (Object? data) {
        unawaited(_handleSocketData(socket, remoteAddress, data));
      },
      onDone: () {
        _socketSubscriptions.remove(socket);
        if (identical(_activeSocket, socket)) {
          _onActiveSocketClosed('Phone disconnected.');
        }
      },
      onError: (Object _) {
        _socketSubscriptions.remove(socket);
        if (identical(_activeSocket, socket)) {
          _onActiveSocketClosed('Connection dropped unexpectedly.');
        }
      },
      cancelOnError: true,
    );
    _socketSubscriptions[socket] = subscription;
  }

  Future<void> _handleSocketData(
    WebSocket socket,
    String remoteAddress,
    Object? rawData,
  ) async {
    if (rawData is! String) {
      await _rejectSocket(
        socket,
        code: 'INVALID_FORMAT',
        message: 'Only UTF-8 JSON text messages are accepted.',
        wsCode: WebSocketStatus.unsupportedData,
        countAsUnauthorized: false,
      );
      return;
    }

    final ProtocolMessage message;
    try {
      message = ProtocolMessage.decode(rawData);
    } on ProtocolException catch (err) {
      await _rejectSocket(
        socket,
        code: err.code,
        message: err.message,
        wsCode: WebSocketStatus.protocolError,
        countAsUnauthorized: false,
      );
      return;
    }

    final suppliedToken = message.token;
    if (suppliedToken == null ||
        !TokenSecurity.constantTimeEquals(suppliedToken, _snapshot.token)) {
      await _rejectSocket(
        socket,
        code: 'UNAUTHORIZED',
        message: 'Invalid or missing pairing token.',
        wsCode: WebSocketStatus.policyViolation,
        countAsUnauthorized: true,
      );
      return;
    }

    if (identical(_activeSocket, socket)) {
      _lastClientMessageAt = DateTime.now();
      _processAuthenticatedMessage(socket, message);
      return;
    }

    if (_activeSocket != null) {
      await _rejectSocket(
        socket,
        code: 'BUSY',
        message: 'Another phone is already connected to this PC.',
        wsCode: 1013, // RFC 6455 Try Again Later
        countAsUnauthorized: false,
      );
      return;
    }

    if (message.type != MessageType.hello) {
      await _rejectSocket(
        socket,
        code: 'HANDSHAKE_REQUIRED',
        message: 'First message must be "hello".',
        wsCode: WebSocketStatus.policyViolation,
        countAsUnauthorized: false,
      );
      return;
    }

    final deviceName = _stringOrDefault(
      message.payload['deviceName'],
      'Android Phone',
    );
    _activeSocket = socket;
    _lastClientMessageAt = DateTime.now();

    _sendToSocket(
      socket,
      ProtocolMessage.welcome(
        seq: _nextSeq(),
        ts: DateTime.now().millisecondsSinceEpoch,
        pcName: _snapshot.pcName,
      ),
    );
    onClientConnected?.call();

    _updateSnapshot(
      _snapshot.copyWith(
        phase: DesktopServerPhase.connected,
        connectedDeviceName: deviceName,
        connectedAddress: remoteAddress,
        clearError: true,
        clearDisconnectReason: true,
      ),
    );
  }

  void _processAuthenticatedMessage(WebSocket socket, ProtocolMessage message) {
    if (message.type == MessageType.ping) {
      _sendToSocket(
        socket,
        ProtocolMessage.pong(
          seq: _nextSeq(),
          ts: DateTime.now().millisecondsSinceEpoch,
          echoTs: message.ts,
        ),
      );
      return;
    }

    onAuthenticatedMessage?.call(message);
  }

  Future<void> _rejectSocket(
    WebSocket socket, {
    required String code,
    required String message,
    required int wsCode,
    required bool countAsUnauthorized,
  }) async {
    _sendToSocket(
      socket,
      ProtocolMessage.error(
        seq: _nextSeq(),
        ts: DateTime.now().millisecondsSinceEpoch,
        code: code,
        message: message,
      ),
    );
    if (countAsUnauthorized) {
      _updateSnapshot(
        _snapshot.copyWith(rejectedCount: _snapshot.rejectedCount + 1),
      );
    }
    try {
      await socket.close(wsCode, code);
    } on Object {
      // Socket may already be closed by peer.
    }
  }

  void _checkHeartbeat() {
    final socket = _activeSocket;
    final lastSeen = _lastClientMessageAt;
    if (socket == null || lastSeen == null) {
      return;
    }
    if (DateTime.now().difference(lastSeen) > _heartbeatTimeout) {
      unawaited(
        _closeActiveClient(
          reasonCode: 'HEARTBEAT_TIMEOUT',
          reasonMessage: 'Heartbeat timed out.',
          uiReason: 'Connection lost (heartbeat timeout).',
          wsCode: WebSocketStatus.goingAway,
        ),
      );
    }
  }

  Future<void> _closeActiveClient({
    required String reasonCode,
    required String reasonMessage,
    required String uiReason,
    required int wsCode,
  }) async {
    final socket = _activeSocket;
    if (socket == null) {
      return;
    }
    _activeSocket = null;
    _lastClientMessageAt = null;
    final subscription = _socketSubscriptions.remove(socket);
    if (subscription != null) {
      await subscription.cancel();
    }
    _sendToSocket(
      socket,
      ProtocolMessage.error(
        seq: _nextSeq(),
        ts: DateTime.now().millisecondsSinceEpoch,
        code: reasonCode,
        message: reasonMessage,
      ),
    );
    try {
      await socket.close(wsCode, reasonCode);
    } on Object {
      // Ignore already-closed sockets.
    }
    onClientDisconnected?.call();
    _updateSnapshot(
      _snapshot.copyWith(
        phase: _httpServer != null
            ? DesktopServerPhase.waitingForPhone
            : DesktopServerPhase.error,
        clearConnectedDevice: true,
        clearConnectedAddress: true,
        clearLatency: true,
        lastDisconnectReason: uiReason,
      ),
    );
  }

  void _onActiveSocketClosed(String reason) {
    _activeSocket = null;
    _lastClientMessageAt = null;
    onClientDisconnected?.call();
    _updateSnapshot(
      _snapshot.copyWith(
        phase: _httpServer != null
            ? DesktopServerPhase.waitingForPhone
            : DesktopServerPhase.error,
        clearConnectedDevice: true,
        clearConnectedAddress: true,
        clearLatency: true,
        lastDisconnectReason: reason,
      ),
    );
  }

  /// Sends current desktop state (pause / YouTube mode / text box guard) to the phone.
  void sendStatus({
    required bool paused,
    bool youtubeMode = false,
    String foregroundTitle = '',
    bool textBoxFocused = false,
  }) {
    final socket = _activeSocket;
    if (socket == null) {
      return;
    }
    _sendToSocket(
      socket,
      ProtocolMessage.status(
        seq: _nextSeq(),
        ts: DateTime.now().millisecondsSinceEpoch,
        paused: paused,
        youtubeMode: youtubeMode,
        foregroundTitle: foregroundTitle,
        textBoxFocused: textBoxFocused,
      ),
    );
  }

  void _sendToSocket(WebSocket socket, ProtocolMessage message) {
    if (socket.readyState != WebSocket.open) {
      return;
    }
    try {
      socket.add(message.encode());
    } on Object {
      // Ignore send errors on closing sockets.
    }
  }

  int _nextSeq() => ++_serverSeq;

  String _stringOrDefault(Object? value, String fallback) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return fallback;
  }

  void _updateSnapshot(DesktopServerSnapshot next) {
    _snapshot = next;
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> _shutdownServer() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    await _closeActiveClient(
      reasonCode: 'SERVER_RESTART',
      reasonMessage: 'Server restarting.',
      uiReason: 'Server restarted.',
      wsCode: WebSocketStatus.goingAway,
    );
    final server = _httpServer;
    _httpServer = null;
    if (server != null) {
      await server.close(force: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    for (final sub in _socketSubscriptions.values.toList()) {
      unawaited(sub.cancel());
    }
    _socketSubscriptions.clear();
    final socket = _activeSocket;
    _activeSocket = null;
    if (socket != null) {
      unawaited(socket.close(WebSocketStatus.goingAway, 'SHUTDOWN'));
    }
    final server = _httpServer;
    _httpServer = null;
    if (server != null) {
      unawaited(server.close(force: true));
    }
    super.dispose();
  }
}
