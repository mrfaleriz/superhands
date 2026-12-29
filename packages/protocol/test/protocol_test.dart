import 'package:superhands_protocol/protocol.dart';
import 'package:test/test.dart';

void main() {
  group('ProtocolMessage', () {
    test('round-trips a versioned command envelope', () {
      const original = ProtocolMessage(
        type: MessageType.cursorMove,
        seq: 12,
        ts: 1767018200123,
        token: 'secret-token-1234',
        payload: <String, Object?>{'dx': 4.5, 'dy': -2.0},
      );

      final decoded = ProtocolMessage.decode(original.encode());

      expect(decoded.version, ProtocolConstants.currentVersion);
      expect(decoded.type, MessageType.cursorMove);
      expect(decoded.seq, 12);
      expect(decoded.ts, 1767018200123);
      expect(decoded.token, 'secret-token-1234');
      expect(decoded.payload['dx'], 4.5);
      expect(decoded.payload['dy'], -2.0);
    });

    test('rejects unsupported protocol version', () {
      expect(
        () => ProtocolMessage.decode('{"v":99,"type":"ping","seq":0,"ts":1}'),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_VERSION',
          ),
        ),
      );
    });

    test('rejects unknown message type', () {
      expect(
        () => ProtocolMessage.decode('{"v":1,"type":"fly_away","seq":1,"ts":1}'),
        throwsA(
          isA<ProtocolException>().having(
            (e) => e.code,
            'code',
            'UNKNOWN_TYPE',
          ),
        ),
      );
    });
  });

  group('PairingPayload', () {
    test('round-trips valid pairing data', () {
      const original = PairingPayload(
        ips: <String>['192.168.1.10', '192.168.137.1'],
        port: ProtocolConstants.defaultPort,
        token: 'abcDEF1234567890',
        pcName: 'WORKSTATION',
      );

      final decoded = PairingPayload.decode(original.encode());

      expect(decoded.version, ProtocolConstants.currentVersion);
      expect(decoded.ips, <String>['192.168.1.10', '192.168.137.1']);
      expect(decoded.port, ProtocolConstants.defaultPort);
      expect(decoded.token, 'abcDEF1234567890');
      expect(decoded.pcName, 'WORKSTATION');
    });

    test('rejects empty IP list and invalid port', () {
      expect(
        () => PairingPayload.decode(
          '{"v":1,"ips":[],"port":48921,"token":"abcDEF1234567890","pcName":"PC"}',
        ),
        throwsA(
          isA<ProtocolException>().having((e) => e.code, 'code', 'INVALID_IPS'),
        ),
      );

      expect(
        () => PairingPayload.decode(
          '{"v":1,"ips":["192.168.1.10"],"port":70000,"token":"abcDEF1234567890","pcName":"PC"}',
        ),
        throwsA(
          isA<ProtocolException>().having((e) => e.code, 'code', 'INVALID_PORT'),
        ),
      );
    });
  });

  group('TokenSecurity', () {
    test('generates unique URL-safe tokens of expected length', () {
      final first = TokenSecurity.generateToken();
      final second = TokenSecurity.generateToken();

      expect(first.length, greaterThanOrEqualTo(40));
      expect(first.contains('='), isFalse);
      expect(first, isNot(second));
    });

    test('compares tokens accurately in constant time', () {
      expect(TokenSecurity.constantTimeEquals('token-abc', 'token-abc'), isTrue);
      expect(TokenSecurity.constantTimeEquals('token-abc', 'token-abd'), isFalse);
      expect(TokenSecurity.constantTimeEquals('short', 'much-longer'), isFalse);
    });
  });

  group('Session message builders', () {
    test('encodes hello, welcome, ping, pong, and error payloads', () {
      final hello = ProtocolMessage.decode(
        ProtocolMessage.hello(
          seq: 1,
          ts: 100,
          token: 'secret-token-1234',
          deviceName: 'Pixel',
        ).encode(),
      );
      expect(hello.type, MessageType.hello);
      expect(hello.payload['deviceName'], 'Pixel');

      final welcome = ProtocolMessage.decode(
        ProtocolMessage.welcome(seq: 1, ts: 101, pcName: 'HOME-PC').encode(),
      );
      expect(welcome.type, MessageType.welcome);
      expect(welcome.payload['pcName'], 'HOME-PC');

      final pong = ProtocolMessage.decode(
        ProtocolMessage.pong(seq: 2, ts: 105, echoTs: 100).encode(),
      );
      expect(pong.type, MessageType.pong);
      expect(pong.payload['echoTs'], 100);

      final err = ProtocolMessage.decode(
        ProtocolMessage.error(
          seq: 3,
          ts: 106,
          code: 'UNAUTHORIZED',
          message: 'Bad token',
        ).encode(),
      );
      expect(err.type, MessageType.error);
      expect(err.payload['code'], 'UNAUTHORIZED');
    });
  });
}
