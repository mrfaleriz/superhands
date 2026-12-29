import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superhands_mobile/src/connection/pc_connection_service.dart';
import 'package:superhands_mobile/src/pairing/paired_pc_store.dart';
import 'package:superhands_protocol/protocol.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PairedPcStore persists, loads, and forgets paired PC', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = PairedPcStore(preferences: prefs);

    expect(await store.load(), isNull);

    const payload = PairingPayload(
      ips: <String>['192.168.1.42'],
      port: 48921,
      token: 'pairedSecretToken12345',
      pcName: 'MY-PC',
    );
    await store.save(payload, lastWorkingIp: '192.168.1.42');

    final loaded = await store.load();
    expect(loaded?.pcName, 'MY-PC');
    expect(loaded?.token, 'pairedSecretToken12345');
    expect(await store.loadLastWorkingIp(), '192.168.1.42');

    await store.forget();
    expect(await store.load(), isNull);
    expect(await store.loadLastWorkingIp(), isNull);
  });

  test('PcConnectionService connects, receives pong latency, and reconnects', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = PairedPcStore(preferences: prefs);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    var connectionCount = 0;
    WebSocket? firstSocket;
    server.listen((request) async {
      final ws = await WebSocketTransformer.upgrade(request);
      connectionCount++;
      if (connectionCount == 1) {
        firstSocket = ws;
      }
      ws.listen((Object? raw) {
        final msg = ProtocolMessage.decode(raw! as String);
        if (msg.type == MessageType.hello) {
          ws.add(
            ProtocolMessage.welcome(seq: 1, ts: msg.ts, pcName: 'LAB-PC')
                .encode(),
          );
        } else if (msg.type == MessageType.ping) {
          ws.add(
            ProtocolMessage.pong(
              seq: 2,
              ts: DateTime.now().millisecondsSinceEpoch,
              echoTs: msg.ts,
            ).encode(),
          );
        }
      });
    });

    final service = PcConnectionService(
      store: store,
      heartbeatInterval: const Duration(milliseconds: 60),
      heartbeatTimeout: const Duration(milliseconds: 500),
      initialRetryDelay: const Duration(milliseconds: 80),
      maxRetryDelay: const Duration(milliseconds: 160),
    );
    addTearDown(service.dispose);

    await service.pair(
      PairingPayload(
        ips: const <String>['127.0.0.1'],
        port: server.port,
        token: 'validTokenForTest12345',
        pcName: 'LAB-PC',
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 180));
    expect(service.snapshot.phase, PcConnectionPhase.connected);
    expect(service.snapshot.latencyMs, isNotNull);

    await firstSocket?.close();
    await Future<void>.delayed(const Duration(milliseconds: 350));

    expect(connectionCount, greaterThanOrEqualTo(2));
    expect(service.snapshot.phase, PcConnectionPhase.connected);
  });

  test('PcConnectionService stops retrying on UNAUTHORIZED token error', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = PairedPcStore(preferences: prefs);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));

    server.listen((request) async {
      final ws = await WebSocketTransformer.upgrade(request);
      ws.listen((Object? _) {
        ws.add(
          ProtocolMessage.error(
            seq: 1,
            ts: DateTime.now().millisecondsSinceEpoch,
            code: 'UNAUTHORIZED',
            message: 'Invalid token.',
          ).encode(),
        );
        unawaited(ws.close(WebSocketStatus.policyViolation, 'UNAUTHORIZED'));
      });
    });

    final service = PcConnectionService(
      store: store,
      initialRetryDelay: const Duration(milliseconds: 60),
    );
    addTearDown(service.dispose);

    await service.pair(
      PairingPayload(
        ips: const <String>['127.0.0.1'],
        port: server.port,
        token: 'wrongTokenValue12345',
        pcName: 'LAB-PC',
      ),
    );

    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(service.snapshot.phase, PcConnectionPhase.error);
    expect(service.snapshot.errorMessage, contains('Scan the new QR code'));
  });
}
