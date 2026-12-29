import 'dart:convert';

import 'package:meta/meta.dart';

import 'protocol_constants.dart';
import 'protocol_exception.dart';

/// Data encoded in the desktop pairing QR code and manual entry fallback.
@immutable
class PairingPayload {
  const PairingPayload({
    required this.ips,
    required this.port,
    required this.token,
    required this.pcName,
    this.version = ProtocolConstants.currentVersion,
  });

  final int version;
  final List<String> ips;
  final int port;
  final String token;
  final String pcName;

  Map<String, Object?> toJson() => <String, Object?>{
        'v': version,
        'ips': ips,
        'port': port,
        'token': token,
        'pcName': pcName,
      };

  String encode() => jsonEncode(toJson());

  static PairingPayload decode(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException catch (err) {
      throw ProtocolException('INVALID_PAIRING_JSON', err.message);
    }
    if (decoded is! Map) {
      throw const ProtocolException(
        'INVALID_PAIRING_PAYLOAD',
        'Pairing QR data must be a JSON object.',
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

  static PairingPayload fromJson(Map<String, Object?> json) {
    final version = json['v'];
    if (version is! int || version != ProtocolConstants.currentVersion) {
      throw ProtocolException(
        'UNSUPPORTED_VERSION',
        'Unsupported pairing schema version: $version',
      );
    }

    final rawIps = json['ips'];
    if (rawIps is! List || rawIps.isEmpty) {
      throw const ProtocolException(
        'INVALID_IPS',
        'Pairing data must include at least one PC IP address.',
      );
    }
    final ips = <String>[];
    for (final item in rawIps) {
      if (item is! String || item.trim().isEmpty) {
        throw const ProtocolException('INVALID_IPS', 'IP entries must be non-empty strings.');
      }
      ips.add(item.trim());
    }

    final port = json['port'];
    if (port is! int || port < 1 || port > 65535) {
      throw const ProtocolException('INVALID_PORT', 'Port must be between 1 and 65535.');
    }

    final token = json['token'];
    if (token is! String || token.trim().length < 8) {
      throw const ProtocolException('INVALID_TOKEN', 'Pairing token is missing or too short.');
    }

    final pcName = json['pcName'];
    if (pcName is! String || pcName.trim().isEmpty) {
      throw const ProtocolException('INVALID_PC_NAME', 'PC name must be a non-empty string.');
    }

    return PairingPayload(
      version: version,
      ips: List<String>.unmodifiable(ips),
      port: port,
      token: token.trim(),
      pcName: pcName.trim(),
    );
  }
}
