import 'dart:convert';

import 'package:meta/meta.dart';

import 'protocol_constants.dart';
import 'protocol_exception.dart';

/// All versioned message types supported in protocol v1.
enum MessageType {
  hello('hello'),
  welcome('welcome'),
  ping('ping'),
  pong('pong'),
  error('error'),
  status('status'),
  cursorMove('cursor_move'),
  click('click'),
  dragStart('drag_start'),
  dragMove('drag_move'),
  dragEnd('drag_end'),
  scroll('scroll'),
  playPause('play_pause'),
  closeActive('close_active'),
  controlPause('control_pause'),
  controlResume('control_resume'),
  safetyRelease('safety_release'),
  ytVolume('yt_volume'),
  ytSeek('yt_seek'),
  ytFullscreen('yt_fullscreen');

  const MessageType(this.wireName);

  final String wireName;

  static MessageType fromWireName(String raw) {
    for (final value in MessageType.values) {
      if (value.wireName == raw) {
        return value;
      }
    }
    throw ProtocolException(
      'UNKNOWN_TYPE',
      'Unsupported message type: $raw',
    );
  }
}

/// Versioned envelope sent over WebSocket as UTF-8 JSON.
@immutable
class ProtocolMessage {
  const ProtocolMessage({
    required this.type,
    required this.seq,
    required this.ts,
    this.version = ProtocolConstants.currentVersion,
    this.token,
    this.payload = const <String, Object?>{},
  });

  factory ProtocolMessage.hello({
    required int seq,
    required int ts,
    required String token,
    required String deviceName,
    String platform = 'android',
  }) {
    return ProtocolMessage(
      type: MessageType.hello,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{
        'deviceName': deviceName,
        'platform': platform,
      },
    );
  }

  factory ProtocolMessage.welcome({
    required int seq,
    required int ts,
    required String pcName,
    String serverVersion = '0.1.0',
  }) {
    return ProtocolMessage(
      type: MessageType.welcome,
      seq: seq,
      ts: ts,
      payload: <String, Object?>{
        'pcName': pcName,
        'serverVersion': serverVersion,
      },
    );
  }

  factory ProtocolMessage.ping({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.ping,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.pong({
    required int seq,
    required int ts,
    required int echoTs,
  }) {
    return ProtocolMessage(
      type: MessageType.pong,
      seq: seq,
      ts: ts,
      payload: <String, Object?>{'echoTs': echoTs},
    );
  }

  factory ProtocolMessage.error({
    required int seq,
    required int ts,
    required String code,
    required String message,
  }) {
    return ProtocolMessage(
      type: MessageType.error,
      seq: seq,
      ts: ts,
      payload: <String, Object?>{
        'code': code,
        'message': message,
      },
    );
  }

  factory ProtocolMessage.cursorMove({
    required int seq,
    required int ts,
    required String token,
    required double dx,
    required double dy,
  }) {
    return ProtocolMessage(
      type: MessageType.cursorMove,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'dx': dx, 'dy': dy},
    );
  }

  factory ProtocolMessage.click({
    required int seq,
    required int ts,
    required String token,
    String button = 'left',
  }) {
    return ProtocolMessage(
      type: MessageType.click,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'button': button},
    );
  }

  factory ProtocolMessage.dragStart({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.dragStart,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.dragMove({
    required int seq,
    required int ts,
    required String token,
    required double dx,
    required double dy,
  }) {
    return ProtocolMessage(
      type: MessageType.dragMove,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'dx': dx, 'dy': dy},
    );
  }

  factory ProtocolMessage.dragEnd({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.dragEnd,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.safetyRelease({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.safetyRelease,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.scroll({
    required int seq,
    required int ts,
    required String token,
    required double dx,
    required double dy,
  }) {
    return ProtocolMessage(
      type: MessageType.scroll,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'dx': dx, 'dy': dy},
    );
  }

  factory ProtocolMessage.playPause({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.playPause,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.closeActive({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.closeActive,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.controlPause({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.controlPause,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.controlResume({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.controlResume,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  factory ProtocolMessage.status({
    required int seq,
    required int ts,
    required bool paused,
    bool youtubeMode = false,
    String foregroundTitle = '',
    bool textBoxFocused = false,
  }) {
    return ProtocolMessage(
      type: MessageType.status,
      seq: seq,
      ts: ts,
      payload: <String, Object?>{
        'paused': paused,
        'youtubeMode': youtubeMode,
        'foregroundTitle': foregroundTitle,
        'textBoxFocused': textBoxFocused,
      },
    );
  }

  factory ProtocolMessage.ytVolume({
    required int seq,
    required int ts,
    required String token,
    required int delta,
  }) {
    return ProtocolMessage(
      type: MessageType.ytVolume,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'delta': delta},
    );
  }

  factory ProtocolMessage.ytSeek({
    required int seq,
    required int ts,
    required String token,
    required int seconds,
  }) {
    return ProtocolMessage(
      type: MessageType.ytSeek,
      seq: seq,
      ts: ts,
      token: token,
      payload: <String, Object?>{'seconds': seconds},
    );
  }

  factory ProtocolMessage.ytFullscreen({
    required int seq,
    required int ts,
    required String token,
  }) {
    return ProtocolMessage(
      type: MessageType.ytFullscreen,
      seq: seq,
      ts: ts,
      token: token,
    );
  }

  final int version;
  final MessageType type;
  final int seq;
  final int ts;
  final String? token;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => <String, Object?>{
        'v': version,
        'type': type.wireName,
        'seq': seq,
        'ts': ts,
        if (token != null) 'token': token,
        'payload': payload,
      };

  String encode() => jsonEncode(toJson());

  static ProtocolMessage decode(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (err) {
      throw ProtocolException('INVALID_JSON', err.message);
    }
    if (decoded is! Map) {
      throw const ProtocolException(
        'INVALID_ENVELOPE',
        'Message must be a JSON object.',
      );
    }
    final map = <String, Object?>{};
    for (final entry in decoded.entries) {
      final key = entry.key;
      if (key is String) {
        map[key] = entry.value;
      }
    }
    return fromJson(map);
  }

  static ProtocolMessage fromJson(Map<String, Object?> json) {
    final version = json['v'];
    if (version is! int) {
      throw const ProtocolException('INVALID_VERSION', 'Field "v" must be an int.');
    }
    if (version != ProtocolConstants.currentVersion) {
      throw ProtocolException(
        'UNSUPPORTED_VERSION',
        'Protocol v$version is not supported (expected v${ProtocolConstants.currentVersion}).',
      );
    }

    final rawType = json['type'];
    if (rawType is! String || rawType.isEmpty) {
      throw const ProtocolException('INVALID_TYPE', 'Field "type" must be a non-empty string.');
    }

    final seq = json['seq'];
    if (seq is! int || seq < 0) {
      throw const ProtocolException('INVALID_SEQ', 'Field "seq" must be a non-negative int.');
    }

    final ts = json['ts'];
    if (ts is! int || ts < 0) {
      throw const ProtocolException('INVALID_TS', 'Field "ts" must be a non-negative int.');
    }

    final rawToken = json['token'];
    if (rawToken != null && rawToken is! String) {
      throw const ProtocolException('INVALID_TOKEN', 'Field "token" must be a string when present.');
    }

    final rawPayload = json['payload'];
    final payload = <String, Object?>{};
    if (rawPayload != null) {
      if (rawPayload is! Map) {
        throw const ProtocolException('INVALID_PAYLOAD', 'Field "payload" must be a JSON object.');
      }
      for (final entry in rawPayload.entries) {
        final key = entry.key;
        if (key is String) {
          payload[key] = entry.value;
        }
      }
    }

    return ProtocolMessage(
      version: version,
      type: MessageType.fromWireName(rawType),
      seq: seq,
      ts: ts,
      token: rawToken as String?,
      payload: Map<String, Object?>.unmodifiable(payload),
    );
  }
}
