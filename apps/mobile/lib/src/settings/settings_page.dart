import 'dart:async';

import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:superhands_theme/superhands_theme.dart';

import '../connection/pc_connection_service.dart';
import '../guide/gesture_guide_page.dart';
import '../guide/practice_mode_page.dart';
import 'control_settings_store.dart';

/// Settings screen: sensitivity, scroll speed, default camera, forget PC, and app version.
class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.connectionController,
    this.settingsStore,
    super.key,
  });

  final PcConnectionController connectionController;
  final ControlSettingsStore? settingsStore;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final ControlSettingsStore _store =
      widget.settingsStore ?? ControlSettingsStore();

  double _sensitivity = ControlSettingsStore.defaultSensitivity;
  double _scrollSpeed = ControlSettingsStore.defaultScrollSpeed;
  bool _defaultFrontCamera = true;
  String _versionText = 'Loading…';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final sens = await _store.loadSensitivity();
    final scroll = await _store.loadScrollSpeed();
    final front = await _store.loadDefaultFrontCamera();
    String version = '0.1.0';
    try {
      final info = await PackageInfo.fromPlatform();
      version = info.buildNumber.isNotEmpty
          ? '${info.version} (build ${info.buildNumber})'
          : info.version;
    } on Object {
      version = '0.1.0';
    }
    if (mounted) {
      setState(() {
        _sensitivity = sens;
        _scrollSpeed = scroll;
        _defaultFrontCamera = front;
        _versionText = version;
      });
    }
  }

  Future<void> _confirmForgetPc() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Forget this PC?'),
        content: const Text(
          'Auto-reconnect will stop and you will need to scan the QR code again.',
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
      ),
    );
    if (confirmed == true) {
      await widget.connectionController.forgetPc();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.connectionController,
          builder: (context, _) {
            final pairedPc = widget.connectionController.snapshot.pairedPc;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(SuperHandsSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _SettingsCard(
                    children: <Widget>[
                      _SliderRow(
                        icon: Icons.mouse_rounded,
                        title: 'Cursor sensitivity',
                        valueLabel: '${_sensitivity.toStringAsFixed(1)}×',
                        value: _sensitivity,
                        min: ControlSettingsStore.minSensitivity,
                        max: ControlSettingsStore.maxSensitivity,
                        onChanged: (next) {
                          setState(() => _sensitivity = next);
                          unawaited(_store.saveSensitivity(next));
                        },
                      ),
                      const SizedBox(height: SuperHandsSpacing.md),
                      _SliderRow(
                        icon: Icons.swap_vert_rounded,
                        title: 'Scroll speed',
                        valueLabel: '${_scrollSpeed.toStringAsFixed(1)}×',
                        value: _scrollSpeed,
                        min: ControlSettingsStore.minScrollSpeed,
                        max: ControlSettingsStore.maxScrollSpeed,
                        onChanged: (next) {
                          setState(() => _scrollSpeed = next);
                          unawaited(_store.saveScrollSpeed(next));
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: SuperHandsSpacing.md),
                  _SettingsCard(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.flip_camera_android_rounded,
                            color: SuperHandsColors.accent,
                            size: 24,
                          ),
                          const SizedBox(width: SuperHandsSpacing.sm),
                          Expanded(
                            child: Text(
                              'Default camera',
                              style: textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: SuperHandsSpacing.sm),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _CameraChoiceButton(
                              label: 'Front',
                              selected: _defaultFrontCamera,
                              onTap: () {
                                setState(() => _defaultFrontCamera = true);
                                unawaited(_store.saveDefaultFrontCamera(true));
                              },
                            ),
                          ),
                          const SizedBox(width: SuperHandsSpacing.sm),
                          Expanded(
                            child: _CameraChoiceButton(
                              label: 'Back',
                              selected: !_defaultFrontCamera,
                              onTap: () {
                                setState(() => _defaultFrontCamera = false);
                                unawaited(_store.saveDefaultFrontCamera(false));
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: SuperHandsSpacing.md),
                  _SettingsCard(
                    children: <Widget>[
                      _ActionRow(
                        icon: Icons.help_rounded,
                        title: 'Gesture guide',
                        subtitle: 'Simple Hinglish cards with hand animations',
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const GestureGuidePage(),
                          ),
                        ),
                      ),
                      const SizedBox(height: SuperHandsSpacing.sm),
                      _ActionRow(
                        icon: Icons.school_rounded,
                        title: 'Practice mode',
                        subtitle: 'Try all 10 gestures offline without sending to PC',
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const PracticeModePage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: SuperHandsSpacing.md),
                  _SettingsCard(
                    children: <Widget>[
                      Text('Paired PC', style: textTheme.titleMedium),
                      const SizedBox(height: SuperHandsSpacing.xs),
                      Text(
                        pairedPc != null
                            ? '${pairedPc.pcName} · ${pairedPc.ips.join(', ')}'
                            : 'No PC currently remembered.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: SuperHandsSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: SuperHandsColors.errorSurface,
                            foregroundColor: SuperHandsColors.error,
                          ),
                          onPressed: pairedPc == null ? null : _confirmForgetPc,
                          icon: const Icon(Icons.link_off_rounded),
                          label: const Text('Forget PC'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: SuperHandsSpacing.md),
                  _SettingsCard(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.admin_panel_settings_rounded,
                            color: SuperHandsColors.warning,
                            size: 24,
                          ),
                          const SizedBox(width: SuperHandsSpacing.sm),
                          Expanded(
                            child: Text(
                              'Admin apps on Windows',
                              style: textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: SuperHandsSpacing.xs),
                      Text(
                        'Windows security blocks touchless input to apps running as Administrator '
                        '(such as Task Manager or elevated terminals). Control those windows with '
                        'your normal mouse and keyboard.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: SuperHandsSpacing.md),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(SuperHandsSpacing.md),
                    decoration: BoxDecoration(
                      color: SuperHandsColors.card,
                      borderRadius: BorderRadius.circular(
                        SuperHandsSpacing.radiusLarge,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.info_rounded,
                          color: SuperHandsColors.accent,
                          size: 22,
                        ),
                        const SizedBox(width: SuperHandsSpacing.sm),
                        Expanded(
                          child: Text('App version', style: textTheme.labelLarge),
                        ),
                        Text(_versionText, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SuperHandsSpacing.lg),
      decoration: BoxDecoration(
        color: SuperHandsColors.card,
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, color: SuperHandsColors.accent, size: 22),
            const SizedBox(width: SuperHandsSpacing.sm),
            Expanded(child: Text(title, style: textTheme.titleMedium)),
            Text(
              valueLabel,
              style: textTheme.labelLarge?.copyWith(
                color: SuperHandsColors.accent,
              ),
            ),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          activeColor: SuperHandsColors.accent,
          inactiveColor: SuperHandsColors.surfaceElevated,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _CameraChoiceButton extends StatelessWidget {
  const _CameraChoiceButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: selected
            ? SuperHandsColors.accent
            : SuperHandsColors.surfaceElevated,
        foregroundColor: selected
            ? SuperHandsColors.onAccent
            : SuperHandsColors.textPrimary,
      ),
      onPressed: onTap,
      child: Text(label),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: SuperHandsColors.surfaceElevated,
      borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
      child: InkWell(
        borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(SuperHandsSpacing.md),
          child: Row(
            children: <Widget>[
              Icon(icon, color: SuperHandsColors.accent, size: 24),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: textTheme.labelLarge),
                    Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                color: SuperHandsColors.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
