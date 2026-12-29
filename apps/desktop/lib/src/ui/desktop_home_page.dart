import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:superhands_theme/superhands_theme.dart';

import '../input/desktop_control_bridge.dart';
import '../server/desktop_ws_server.dart';

/// Main Windows receiver dashboard for QR pairing, status monitoring, and help.
class DesktopHomePage extends StatefulWidget {
  const DesktopHomePage({
    required this.controller,
    this.controlBridge,
    super.key,
  });

  final DesktopServerController controller;
  final DesktopControlBridge? controlBridge;

  @override
  State<DesktopHomePage> createState() => _DesktopHomePageState();
}

class _DesktopHomePageState extends State<DesktopHomePage> {
  bool _showToken = false;

  Future<void> _copy(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bridge = widget.controlBridge;
    final listenable = bridge == null
        ? widget.controller
        : Listenable.merge(<Listenable>[widget.controller, bridge]);

    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        final snapshot = widget.controller.snapshot;
        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 880;
                final statusColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildHeader(context, snapshot),
                    const SizedBox(height: SuperHandsSpacing.lg),
                    _buildStatusPanel(snapshot),
                    if (bridge != null) ...<Widget>[
                      const SizedBox(height: SuperHandsSpacing.md),
                      _buildControlReadout(context, bridge),
                    ],
                    const SizedBox(height: SuperHandsSpacing.md),
                    _buildManualDetailsCard(context, snapshot),
                    const SizedBox(height: SuperHandsSpacing.md),
                    _buildActions(snapshot),
                  ],
                );

                final pairingColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildQrCard(context, snapshot),
                    const SizedBox(height: SuperHandsSpacing.md),
                    const NetworkHelpCard(),
                  ],
                );

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(SuperHandsSpacing.xl),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: isWide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(child: statusColumn),
                                const SizedBox(width: SuperHandsSpacing.lg),
                                Expanded(child: pairingColumn),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                statusColumn,
                                const SizedBox(height: SuperHandsSpacing.lg),
                                pairingColumn,
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, DesktopServerSnapshot snapshot) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: <Widget>[
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: SuperHandsColors.accentSurface,
            borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          ),
          child: const Icon(
            Icons.pan_tool_rounded,
            color: SuperHandsColors.accent,
            size: 32,
          ),
        ),
        const SizedBox(width: SuperHandsSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('SuperHands', style: textTheme.displaySmall),
              Text(
                '${snapshot.pcName} · Local Wi-Fi receiver',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusPanel(DesktopServerSnapshot snapshot) {
    return switch (snapshot.phase) {
      DesktopServerPhase.starting => const StatePanel(
          kind: ScreenStatusKind.loading,
          title: 'Starting pairing server',
          message: 'Finding local Wi-Fi addresses and opening WebSocket port.',
        ),
      DesktopServerPhase.waitingForPhone => StatePanel(
          kind: ScreenStatusKind.disconnected,
          title: 'Waiting for phone',
          message: snapshot.lastDisconnectReason ??
              'Open SuperHands on your Android phone and scan the QR code.',
        ),
      DesktopServerPhase.connected => StatePanel(
          kind: ScreenStatusKind.success,
          title: 'Phone connected',
          message:
              '${snapshot.connectedDeviceName ?? 'Android Phone'} '
              '(${snapshot.connectedAddress ?? 'local Wi-Fi'}) is paired and active.',
        ),
      DesktopServerPhase.error => StatePanel(
          kind: ScreenStatusKind.error,
          title: 'Server error',
          message: snapshot.lastError ?? 'Could not start the pairing server.',
          actionLabel: 'Retry',
          onAction: widget.controller.start,
        ),
    };
  }

  Widget _buildControlReadout(
    BuildContext context,
    DesktopControlBridge bridge,
  ) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SuperHandsSpacing.md),
      decoration: BoxDecoration(
        color: bridge.isPaused
            ? SuperHandsColors.warningSurface
            : (bridge.youtubeMode
                ? SuperHandsColors.accentSurface
                : SuperHandsColors.card),
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                bridge.isPaused
                    ? Icons.pause_circle_rounded
                    : (bridge.youtubeMode
                        ? Icons.smart_display_rounded
                        : Icons.mouse_rounded),
                color: bridge.isPaused
                    ? SuperHandsColors.warning
                    : SuperHandsColors.accent,
                size: 24,
              ),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(bridge.lastActionLabel, style: textTheme.labelLarge),
                    Text(
                      '${bridge.screenBounds.summary} · Ctrl+Alt+S stops control',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: bridge.isPaused ? 'Resume control' : 'Pause control',
                onPressed: () => bridge.setPausedFromDesktop(!bridge.isPaused),
                icon: Icon(
                  bridge.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  color: SuperHandsColors.accent,
                ),
              ),
              IconButton(
                tooltip: 'Refresh displays',
                onPressed: bridge.refreshDisplayInfo,
                icon: const Icon(Icons.desktop_windows_rounded),
              ),
            ],
          ),
          if (bridge.youtubeMode || bridge.textBoxFocused) ...<Widget>[
            const SizedBox(height: SuperHandsSpacing.xs),
            Wrap(
              spacing: SuperHandsSpacing.xs,
              runSpacing: SuperHandsSpacing.xs,
              children: <Widget>[
                if (bridge.youtubeMode)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SuperHandsSpacing.sm,
                      vertical: SuperHandsSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: SuperHandsColors.card,
                      borderRadius: BorderRadius.circular(
                        SuperHandsSpacing.radiusPill,
                      ),
                    ),
                    child: Text(
                      'YouTube mode active',
                      style: textTheme.labelMedium?.copyWith(
                        color: SuperHandsColors.accent,
                      ),
                    ),
                  ),
                if (bridge.textBoxFocused)
                  ActionChip(
                    avatar: const Icon(
                      Icons.keyboard_rounded,
                      size: 16,
                      color: SuperHandsColors.warning,
                    ),
                    label: const Text('Text box focused · L/J/F paused'),
                    onPressed: bridge.clearTextBoxGuard,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildQrCard(BuildContext context, DesktopServerSnapshot snapshot) {
    final textTheme = Theme.of(context).textTheme;
    final payload = snapshot.pairingPayload;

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
                Icons.qr_code_2_rounded,
                color: SuperHandsColors.accent,
                size: 24,
              ),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Text('Scan with SuperHands mobile', style: textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          if (payload == null)
            StatePanel(
              kind: snapshot.phase == DesktopServerPhase.starting
                  ? ScreenStatusKind.loading
                  : ScreenStatusKind.disconnected,
              title: snapshot.phase == DesktopServerPhase.starting
                  ? 'Generating QR code'
                  : 'No local Wi-Fi IP found',
              message: snapshot.phase == DesktopServerPhase.starting
                  ? 'Reading local network adapters.'
                  : 'Connect this PC to Wi-Fi or your phone hotspot, then tap Refresh IPs.',
              actionLabel: snapshot.phase == DesktopServerPhase.starting
                  ? null
                  : 'Refresh IPs',
              onAction: snapshot.phase == DesktopServerPhase.starting
                  ? null
                  : widget.controller.refreshNetwork,
            )
          else
            Center(
              child: Container(
                padding: const EdgeInsets.all(SuperHandsSpacing.md),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(
                    SuperHandsSpacing.radiusMedium,
                  ),
                ),
                child: QrImageView(
                  data: payload.encode(),
                  size: 220,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Colors.black,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          const SizedBox(height: SuperHandsSpacing.md),
          Text(
            'Camera frames stay on your phone. Only authenticated gesture commands reach this PC.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildManualDetailsCard(
    BuildContext context,
    DesktopServerSnapshot snapshot,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final ipText = snapshot.ips.isEmpty
        ? 'No active IPv4 address'
        : snapshot.ips.join(', ');
    final primaryIp = snapshot.ips.isEmpty ? null : snapshot.ips.first;
    final maskedToken = snapshot.token.isEmpty
        ? 'Not ready'
        : (_showToken || snapshot.token.length <= 6
            ? snapshot.token
            : '${snapshot.token.substring(0, 6)}••••••••••••');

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
          Text('Manual pairing backup', style: textTheme.titleMedium),
          const SizedBox(height: SuperHandsSpacing.md),
          _DetailRow(
            icon: Icons.lan_rounded,
            label: 'IP address',
            value: ipText,
            onCopy: primaryIp == null ? null : () => _copy('IP address', primaryIp),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          _DetailRow(
            icon: Icons.settings_ethernet_rounded,
            label: 'Port',
            value: '${snapshot.port}',
            onCopy: () => _copy('Port', '${snapshot.port}'),
          ),
          const SizedBox(height: SuperHandsSpacing.sm),
          _DetailRow(
            icon: Icons.key_rounded,
            label: 'Pairing code',
            value: maskedToken,
            trailing: IconButton(
              tooltip: _showToken ? 'Hide pairing code' : 'Show pairing code',
              onPressed: snapshot.token.isEmpty
                  ? null
                  : () => setState(() => _showToken = !_showToken),
              icon: Icon(
                _showToken
                    ? Icons.visibility_off_rounded
                    : Icons.visibility_rounded,
              ),
            ),
            onCopy: snapshot.token.isEmpty
                ? null
                : () => _copy('Pairing code', snapshot.token),
          ),
          if (snapshot.rejectedCount > 0) ...<Widget>[
            const SizedBox(height: SuperHandsSpacing.sm),
            Text(
              'Rejected unauthorized messages: ${snapshot.rejectedCount}',
              style: textTheme.bodySmall?.copyWith(
                color: SuperHandsColors.warning,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActions(DesktopServerSnapshot snapshot) {
    final secondaryStyle = FilledButton.styleFrom(
      backgroundColor: SuperHandsColors.surfaceElevated,
      foregroundColor: SuperHandsColors.textPrimary,
    );

    return Wrap(
      spacing: SuperHandsSpacing.sm,
      runSpacing: SuperHandsSpacing.sm,
      children: <Widget>[
        FilledButton.icon(
          onPressed: widget.controller.refreshNetwork,
          icon: const Icon(Icons.wifi_find_rounded),
          label: const Text('Refresh IPs'),
        ),
        FilledButton.icon(
          style: secondaryStyle,
          onPressed: widget.controller.regenerateToken,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('New code'),
        ),
        if (snapshot.phase == DesktopServerPhase.connected)
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: SuperHandsColors.errorSurface,
              foregroundColor: SuperHandsColors.error,
            ),
            onPressed: widget.controller.disconnectPhone,
            icon: const Icon(Icons.link_off_rounded),
            label: const Text('Disconnect phone'),
          ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
    this.onCopy,
  });

  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: SuperHandsSpacing.md,
        vertical: SuperHandsSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: SuperHandsColors.surfaceElevated,
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: SuperHandsColors.accent, size: 20),
          const SizedBox(width: SuperHandsSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: textTheme.labelMedium),
                Text(
                  value,
                  style: textTheme.bodyLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
          if (onCopy != null)
            IconButton(
              tooltip: 'Copy $label',
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded),
            ),
        ],
      ),
    );
  }
}
