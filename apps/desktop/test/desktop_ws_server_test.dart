import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superhands_desktop/src/server/desktop_ws_server.dart';
import 'package:superhands_desktop/src/server/pairing_store.dart';
import 'package:superhands_protocol/protocol.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DesktopWsServer server;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    server = DesktopWsServer(
      pairingStore: PairingStore(preferences: prefs),
      bindAddress: InternetAddress.loopbackIPv4,
      preferredPort: 0,
      heartbeatCheckInterval: const Duration(milliseconds: 50),
      heartbeatTimeout: const Duration(milliseconds: 220),
      ipProvider: () async => <String>['127.0.0.1'],
    );
    await server.start();
  });

  tearDown(() {
    server.dispose();
  });

  Future<WebSocket> connectClient() {
    return WebSocket.connect('ws://127.0.0.1:${server.snapshot.port}/ws');
  }

  test('authenticates valid hello, echoes ping/pong, and tracks state', () async {
    final socket = await connectClient();
    addTearDown(socket.close);
    final messages = socket.map((Object? raw) => ProtocolMessage.decode(raw! as String)).asBroadcastStream();

    final welcomeFuture = messages.first;
    socket.add(
      ProtocolMessage.hello(
        seq: 1,
        ts: 1000,
        token: server.snapshot.token,
        deviceName: 'Test Pixel',
      ).encode(),
    );

    final welcome = await welcomeFuture;
    expect(welcome.type, MessageType.welcome);
    expect(server.snapshot.phase, DesktopServerPhase.connected);
    expect(server.snapshot.connectedDeviceName, 'Test Pixel');

    final pongFuture = messages.first;
    socket.add(
      ProtocolMessage.ping(
        seq: 2,
        ts: 1234,
        token: server.snapshot.token,
      ).encode(),
    );

    final pong = await pongFuture;
    expect(pong.type, MessageType.pong);
    expect(pong.payload['echoTs'], 1234);
  });

  test('rejects messages without a matching token', () async {
    final socket = await connectClient();
    final replyFuture = socket.first;
    socket.add(
      const ProtocolMessage(
        type: MessageType.hello,
        seq: 1,
        ts: 100,
        payload: <String, Object?>{'deviceName': 'Rogue Phone'},
      ).encode(),
    );
    final rawReply = await replyFuture;
    final response = ProtocolMessage.decode(rawReply! as String);

    expect(response.type, MessageType.error);
    expect(response.payload['code'], 'UNAUTHORIZED');
    expect(server.snapshot.rejectedCount, 1);
    expect(server.snapshot.phase, DesktopServerPhase.waitingForPhone);
    await socket.close();
  });

  test('accepts only one phone at a time', () async {
    final first = await connectClient();
    addTearDown(first.close);
    final firstWelcome = first.first;
    first.add(
      ProtocolMessage.hello(
        seq: 1,
        ts: 100,
        token: server.snapshot.token,
        deviceName: 'Phone 1',
      ).encode(),
    );
    await firstWelcome;

    final second = await connectClient();
    final secondReply = second.first;
    second.add(
      ProtocolMessage.hello(
        seq: 1,
        ts: 101,
        token: server.snapshot.token,
        deviceName: 'Phone 2',
      ).encode(),
    );
    final busy = ProtocolMessage.decode(await secondReply as String);
    expect(busy.type, MessageType.error);
    expect(busy.payload['code'], 'BUSY');
    expect(server.snapshot.connectedDeviceName, 'Phone 1');
    await second.close();
  });

  test('detects lost link when heartbeat times out', () async {
    var disconnected = false;
    server.dispose();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    server = DesktopWsServer(
      pairingStore: PairingStore(preferences: prefs),
      bindAddress: InternetAddress.loopbackIPv4,
      preferredPort: 0,
      heartbeatCheckInterval: const Duration(milliseconds: 40),
      heartbeatTimeout: const Duration(milliseconds: 160),
      ipProvider: () async => <String>['127.0.0.1'],
      onClientDisconnected: () => disconnected = true,
    );
    await server.start();

    final socket = await connectClient();
    addTearDown(socket.close);
    final welcome = socket.first;
    socket.add(
      ProtocolMessage.hello(
        seq: 1,
        ts: 500,
        token: server.snapshot.token,
        deviceName: 'Silent Phone',
      ).encode(),
    );
    await welcome;
    expect(server.snapshot.phase, DesktopServerPhase.connected);

    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(disconnected, isTrue);
    expect(server.snapshot.phase, DesktopServerPhase.waitingForPhone);
  });

  test('regenerating token disconnects the current phone', () async {
    final socket = await connectClient();
    addTearDown(socket.close);
    final stream = socket.asBroadcastStream();
    final welcome = stream.first;
    socket.add(
      ProtocolMessage.hello(
        seq: 1,
        ts: 10,
        token: server.snapshot.token,
        deviceName: 'Old Phone',
      ).encode(),
    );
    await welcome;

    final oldToken = server.snapshot.token;
    await server.regenerateToken();

    expect(server.snapshot.token, isNot(oldToken));
    expect(server.snapshot.phase, DesktopServerPhase.waitingForPhone);
  });
}
