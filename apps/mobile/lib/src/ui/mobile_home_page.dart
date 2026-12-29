import 'dart:async';

import 'package:flutter/material.dart';
import 'package:superhands_protocol/protocol.dart';
import 'package:superhands_theme/superhands_theme.dart';

import '../connection/pc_connection_service.dart';
import '../guide/gesture_guide_page.dart';
import '../guide/practice_mode_page.dart';
import '../settings/control_settings_store.dart';
import '../settings/settings_page.dart';
import '../tracking/hand_tracking_page.dart';
import 'qr_scanner_page.dart';

/// Main Android pairing screen with QR scan, manual backup, auto-reconnect, and help.
class MobileHomePage extends StatefulWidget {
  const MobileHomePage({
    required this.controller,
    this.checkFirstLaunchGuide = true,
    super.key,
  });

  final PcConnectionController controller;
  final bool checkFirstLaunchGuide;

  @override
  State<MobileHomePage> createState() => _MobileHomePageState();
}

class _MobileHomePageState extends State<MobileHomePage>
    with WidgetsBindingObserver {
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _portController = TextEditingController(
    text: '${ProtocolConstants.defaultPort}',
  );
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _pcNameController = TextEditingController();

  final ControlSettingsStore _settingsStore = ControlSettingsStore();
  String? _formError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.checkFirstLaunchGuide) {
      unawaited(_maybeShowFirstLaunchGuide());
    }
  }

  Future<void> _maybeShowFirstLaunchGuide() async {
    final seen = await _settingsStore.loadGuideSeen();
    if (!seen && mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const GestureGuidePage(isFirstLaunch: true),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ipController.dispose();
    _portController.dispose();
    _tokenController.dispose();
    _pcNameController.dispose();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push<PairingPayload>(
      MaterialPageRoute<PairingPayload>(
        builder: (_) => const QrScannerPage(),
      ),
    );
    if (result != null && mounted) {
      await widget.controller.pair(result);
    }
  }

  Future<void> _openGuide() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const GestureGuidePage(),
      ),
    );
  }

  Future<void> _openPractice() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const PracticeModePage(),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsPage(connectionController: widget.controller),
      ),
    );
  }

  Future<void> _openHandTracking() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HandTrackingPage(
          connectionController: widget.controller,
        ),
      ),
    );
  }

  Future<void> _submitManualEntry() async {
    final ip = _ipController.text.trim();
    final port = int.tryParse(_portController.text.trim());
    final token = _tokenController.text.trim();
    final pcName = _pcNameController.text.trim().isEmpty
        ? 'Windows PC'
        : _pcNameController.text.trim();

    if (ip.isEmpty) {
      setState(() => _formError = 'Enter the PC IP address shown on your desktop.');
      return;
    }
    if (port == null || port < 1 || port > 65535) {
      setState(() => _formError = 'Enter a valid port between 1 and 65535.');
      return;
    }
    if (token.length < 8) {
      setState(() => _formError = 'Enter the full pairing code shown on your PC.');
      return;
    }

    setState(() => _formError = null);
    FocusScope.of(context).unfocus();

    await widget.controller.pair(
      PairingPayload(
        ips: <String>[ip],
        port: port,
        token: token,
        pcName: pcName,
      ),
    );
  }

  Future<void> _confirmForgetPc() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Forget this PC?'),
          content: const Text(
            'Auto-reconnect will stop and you will need to scan the QR code or enter the code again.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: SuperHandsColors.errorSurface,
                foregroundColor: SuperHandsColors.error,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Forget'),
            ),
          ],
        );
      },
    );
    if (confirmed == true) {
      await widget.controller.forgetPc();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final snapshot = widget.controller.snapshot;

        return Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SuperHandsSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _buildHeader(textTheme),
                  const SizedBox(height: SuperHandsSpacing.lg),
                  _buildStatusPanel(snapshot),
                  const SizedBox(height: SuperHandsSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openScanner,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      label: Text(
                        snapshot.pairedPc == null
                            ? 'Scan QR code'
                            : 'Scan new QR code',
                      ),
                    ),
                  ),
                  const SizedBox(height: SuperHandsSpacing.sm),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SuperHandsColors.surfaceElevated,
                            foregroundColor: SuperHandsColors.textPrimary,
                          ),
                          onPressed: _openHandTracking,
                          icon: const Icon(Icons.videocam_rounded),
                          label: const Text('Camera'),
                        ),
                      ),
                      const SizedBox(width: SuperHandsSpacing.sm),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SuperHandsColors.surfaceElevated,
                            foregroundColor: SuperHandsColors.textPrimary,
                          ),
                          onPressed: _openPractice,
                          icon: const Icon(Icons.school_rounded),
                          label: const Text('Practice'),
                        ),
                      ),
                    ],
                  ),
                  if (snapshot.pairedPc != null) ...<Widget>[
                    const SizedBox(height: SuperHandsSpacing.sm),
                    _buildPairedActions(snapshot),
                  ],
                  const SizedBox(height: SuperHandsSpacing.lg),
                  _buildManualCard(textTheme),
                  const SizedBox(height: SuperHandsSpacing.lg),
                  const NetworkHelpCard(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(TextTheme textTheme) {
    return Row(
      children: <Widget>[
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: SuperHandsColors.accentSurface,
            borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          ),
          child: const Icon(
            Icons.pan_tool_rounded,
            color: SuperHandsColors.accent,
            size: 28,
          ),
        ),
        const SizedBox(width: SuperHandsSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('SuperHands', style: textTheme.headlineSmall),
              Text(
                'Pair with your Windows PC over Wi-Fi',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Gesture guide',
          icon: const Icon(Icons.help_rounded),
          onPressed: _openGuide,
        ),
        IconButton(
          tooltip: 'Settings',
          icon: const Icon(Icons.settings_rounded),
          onPressed: _openSettings,
        ),
      ],
    );
  }

  Widget _buildStatusPanel(PcConnectionSnapshot snapshot) {
    final pc = snapshot.pairedPc;

    return switch (snapshot.phase) {
      PcConnectionPhase.unpaired => const StatePanel(
          kind: ScreenStatusKind.disconnected,
          title: 'Not paired yet',
          message: 'Open SuperHands on your PC and scan the QR code to connect.',
        ),
      PcConnectionPhase.connecting => StatePanel(
          kind: ScreenStatusKind.loading,
          title: 'Connecting to ${pc?.pcName ?? 'PC'}',
          message: snapshot.activeIp != null
              ? 'Trying ${snapshot.activeIp}:${pc?.port ?? ProtocolConstants.defaultPort}…'
              : 'Looking for your PC on local Wi-Fi…',
        ),
      PcConnectionPhase.reconnecting => StatePanel(
          kind: ScreenStatusKind.loading,
          title: 'Reconnecting to ${pc?.pcName ?? 'PC'}',
          message:
              '${snapshot.errorMessage ?? 'Connection lost.'} '
              'Attempt ${snapshot.retryAttempt} — turn Wi-Fi back on or tap Retry.',
          actionLabel: 'Retry now',
          onAction: widget.controller.retryNow,
        ),
      PcConnectionPhase.connected => StatePanel(
          kind: ScreenStatusKind.success,
          title: 'Connected to ${pc?.pcName ?? 'PC'}',
          message:
              '${snapshot.activeIp ?? pc?.ips.first ?? 'local Wi-Fi'}:${pc?.port ?? ProtocolConstants.defaultPort}'
              '${snapshot.latencyMs != null ? ' · ${snapshot.latencyMs} ms ping' : ''}',
        ),
      PcConnectionPhase.error => StatePanel(
          kind: ScreenStatusKind.error,
          title: 'Connection error',
          message: snapshot.errorMessage ?? 'Could not pair with this PC.',
          actionLabel: 'Retry',
          onAction: widget.controller.retryNow,
        ),
    };
  }

  Widget _buildPairedActions(PcConnectionSnapshot snapshot) {
    return Row(
      children: <Widget>[
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SuperHandsColors.surfaceElevated,
              foregroundColor: SuperHandsColors.textPrimary,
            ),
            onPressed: widget.controller.retryNow,
            icon: const Icon(Icons.sync_rounded),
            label: const Text('Reconnect'),
          ),
        ),
        const SizedBox(width: SuperHandsSpacing.sm),
        Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SuperHandsColors.errorSurface,
              foregroundColor: SuperHandsColors.error,
            ),
            onPressed: _confirmForgetPc,
            icon: const Icon(Icons.link_off_rounded),
            label: const Text('Forget PC'),
          ),
        ),
      ],
    );
  }

  Widget _buildManualCard(TextTheme textTheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SuperHandsSpacing.lg),
      decoration: BoxDecoration(
        color: SuperHandsColors.card,
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.keyboard_rounded,
                color: SuperHandsColors.accent,
                size: 24,
              ),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Text('Manual entry backup', style: textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          TextField(
            controller: _ipController,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'PC IP address',
              hintText: '192.168.1.42',
              prefixIcon: Icon(Icons.lan_rounded),
            ),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          TextField(
            controller: _portController,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Port',
              hintText: '48921',
              prefixIcon: Icon(Icons.settings_ethernet_rounded),
            ),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          TextField(
            controller: _tokenController,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Pairing code',
              hintText: 'Paste code from PC dashboard',
              prefixIcon: Icon(Icons.key_rounded),
            ),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          TextField(
            controller: _pcNameController,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submitManualEntry(),
            decoration: const InputDecoration(
              labelText: 'PC name (optional)',
              hintText: 'My Laptop',
              prefixIcon: Icon(Icons.desktop_windows_rounded),
            ),
          ),
          if (_formError != null) ...<Widget>[
            const SizedBox(height: SuperHandsSpacing.sm),
            Text(
              _formError!,
              style: textTheme.bodySmall?.copyWith(color: SuperHandsColors.error),
            ),
          ],
          const SizedBox(height: SuperHandsSpacing.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: SuperHandsColors.surfaceElevated,
                foregroundColor: SuperHandsColors.accent,
              ),
              onPressed: _submitManualEntry,
              icon: const Icon(Icons.link_rounded),
              label: const Text('Connect manually'),
            ),
          ),
        ],
      ),
    );
  }
}
