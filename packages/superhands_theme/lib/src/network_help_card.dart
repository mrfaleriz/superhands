import 'package:flutter/material.dart';

import 'superhands_colors.dart';
import 'superhands_spacing.dart';

/// Shared borderless help card explaining Windows Firewall and Wi-Fi isolation fixes.
class NetworkHelpCard extends StatelessWidget {
  const NetworkHelpCard({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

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
                Icons.help_rounded,
                color: SuperHandsColors.accent,
                size: 24,
              ),
              const SizedBox(width: SuperHandsSpacing.sm),
              Expanded(
                child: Text(
                  'Connection help',
                  style: textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          const _HelpRow(
            icon: Icons.security_rounded,
            title: 'Windows Firewall',
            description:
                'Set your Wi-Fi network to Private in Windows Settings. '
                'When Windows Defender Firewall prompts, allow SuperHands on Private networks '
                '(inbound TCP port 48921).',
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          const _HelpRow(
            icon: Icons.wifi_lock_rounded,
            title: 'Wi-Fi blocks phone-to-PC traffic',
            description:
                'Some hostel, college, office, or guest routers enable AP / client isolation. '
                'Turn on your phone hotspot, connect the PC to it, and scan the QR code again.',
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          const _HelpRow(
            icon: Icons.router_rounded,
            title: 'Same network check',
            description:
                'Both devices must share the same Wi-Fi or hotspot. '
                'VPN apps on either device can block local LAN addresses.',
          ),
          const SizedBox(height: SuperHandsSpacing.md),
          const _HelpRow(
            icon: Icons.admin_panel_settings_rounded,
            title: 'Apps running as Administrator',
            description:
                'Windows blocks simulated input to elevated (Admin) apps like Task Manager '
                'or Admin terminals. Use your regular mouse or keyboard on those windows.',
          ),
        ],
      ),
    );
  }
}

class _HelpRow extends StatelessWidget {
  const _HelpRow({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: SuperHandsColors.surfaceElevated,
            borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusSmall),
          ),
          child: Icon(
            icon,
            color: SuperHandsColors.accent,
            size: 20,
          ),
        ),
        const SizedBox(width: SuperHandsSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: textTheme.labelLarge),
              const SizedBox(height: SuperHandsSpacing.xxs),
              Text(description, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
