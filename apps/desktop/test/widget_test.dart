import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_desktop/main.dart';
import 'package:superhands_desktop/src/server/desktop_ws_server.dart';

class _TestDesktopController extends DesktopServerController {
  _TestDesktopController(this._snapshot);

  final DesktopServerSnapshot _snapshot;

  @override
  DesktopServerSnapshot get snapshot => _snapshot;

  @override
  Future<void> disconnectPhone() async {}

  @override
  Future<void> refreshNetwork() async {}

  @override
  Future<void> regenerateToken() async {}

  @override
  Future<void> start() async {}
}

void main() {
  testWidgets('renders QR pairing card, manual backup, and firewall help', (tester) async {
    final controller = _TestDesktopController(
      const DesktopServerSnapshot(
        phase: DesktopServerPhase.waitingForPhone,
        ips: <String>['192.168.1.42'],
        port: 48921,
        token: 'sampleTokenForWidgetTest123456',
        pcName: 'WORKSTATION',
      ),
    );

    await tester.pumpWidget(SuperHandsDesktopApp(controller: controller));

    expect(find.text('SuperHands'), findsOneWidget);
    expect(find.text('Waiting for phone'), findsOneWidget);
    expect(find.text('192.168.1.42'), findsOneWidget);
    expect(find.text('48921'), findsOneWidget);
    expect(find.text('Windows Firewall'), findsOneWidget);
    expect(find.text('Wi-Fi blocks phone-to-PC traffic'), findsOneWidget);
  });
}
