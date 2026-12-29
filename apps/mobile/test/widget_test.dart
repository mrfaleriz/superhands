import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_mobile/main.dart';
import 'package:superhands_mobile/src/connection/pc_connection_service.dart';
import 'package:superhands_protocol/protocol.dart';

class _TestMobileController extends PcConnectionController {
  _TestMobileController(this._snapshot);

  final PcConnectionSnapshot _snapshot;

  @override
  PcConnectionSnapshot get snapshot => _snapshot;

  @override
  Future<void> forgetPc() async {}

  @override
  Future<void> initialize() async {}

  @override
  Future<void> onAppResumed() async {}

  @override
  Future<void> pair(PairingPayload payload) async {}

  @override
  Future<void> retryNow() async {}

  @override
  void sendMessage(ProtocolMessage message) {}
}

void main() {
  testWidgets('renders unpaired state, QR scan button, manual form, and help', (tester) async {
    final controller = _TestMobileController(
      const PcConnectionSnapshot(phase: PcConnectionPhase.unpaired),
    );

    await tester.pumpWidget(
      SuperHandsMobileApp(
        controller: controller,
        checkFirstLaunchGuide: false,
      ),
    );

    expect(find.text('SuperHands'), findsOneWidget);
    expect(find.text('Not paired yet'), findsOneWidget);
    expect(find.text('Scan QR code'), findsOneWidget);
    expect(find.text('Manual entry backup'), findsOneWidget);
    expect(find.text('Windows Firewall'), findsOneWidget);
  });
}
