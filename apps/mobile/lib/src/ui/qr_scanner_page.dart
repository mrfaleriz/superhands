import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:superhands_protocol/protocol.dart';
import 'package:superhands_theme/superhands_theme.dart';

/// Full-screen QR pairing scanner with a live front/back camera switcher.
class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with WidgetsBindingObserver {
  final MobileScannerController _scannerController = MobileScannerController(
    formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
  );

  bool _handledScan = false;
  DateTime? _lastInvalidWarning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_scannerController.value.isInitialized) {
      return;
    }
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_scannerController.start());
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        unawaited(_scannerController.stop());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_scannerController.dispose());
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handledScan) {
      return;
    }
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.trim().isEmpty) {
        continue;
      }
      try {
        final payload = PairingPayload.decode(raw);
        _handledScan = true;
        Navigator.of(context).pop(payload);
        return;
      } on ProtocolException {
        _showInvalidQrMessage();
      }
    }
  }

  void _showInvalidQrMessage() {
    final now = DateTime.now();
    final last = _lastInvalidWarning;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      return;
    }
    _lastInvalidWarning = now;
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Not a SuperHands QR code. Scan the code on your PC.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan PC QR code'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Switch front/back camera',
            icon: const Icon(Icons.flip_camera_android_rounded),
            onPressed: _scannerController.switchCamera,
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            MobileScanner(
              controller: _scannerController,
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                return Padding(
                  padding: const EdgeInsets.all(SuperHandsSpacing.lg),
                  child: Center(
                    child: StatePanel(
                      kind: ScreenStatusKind.error,
                      title: 'Camera unavailable',
                      message: error.errorDetails?.message ??
                          'Allow camera permission in Android Settings, '
                              'or use manual IP and pairing code entry.',
                      actionLabel: 'Use manual entry',
                      onAction: () => Navigator.of(context).pop(),
                    ),
                  ),
                );
              },
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(SuperHandsSpacing.lg),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(SuperHandsSpacing.md),
                  decoration: BoxDecoration(
                    color: SuperHandsColors.card.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(
                      SuperHandsSpacing.radiusLarge,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: SuperHandsColors.accent,
                        size: 28,
                      ),
                      const SizedBox(width: SuperHandsSpacing.sm),
                      Expanded(
                        child: Text(
                          'Point your camera at the QR code shown in SuperHands on your PC.',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
