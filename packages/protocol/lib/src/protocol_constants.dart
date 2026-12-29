/// Constants defining the SuperHands wire protocol.
abstract final class ProtocolConstants {
  /// Current JSON message schema version.
  static const int currentVersion = 1;

  /// Default WebSocket endpoint path hosted on the desktop server.
  static const String webSocketPath = '/ws';

  /// Default TCP port for the desktop WebSocket server.
  static const int defaultPort = 48921;

  /// Interval between client heartbeat pings.
  static const Duration heartbeatInterval = Duration(seconds: 2);

  /// Maximum silence duration before the link is considered disconnected.
  static const Duration heartbeatTimeout = Duration(seconds: 6);
}
