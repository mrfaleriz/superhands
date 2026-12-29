import 'dart:async';

import 'package:flutter/material.dart';
import 'package:superhands_theme/superhands_theme.dart';

import '../settings/control_settings_store.dart';
import 'animated_hand_card.dart';
import 'gesture_guide_data.dart';
import 'practice_mode_page.dart';

/// First-launch & help carousel with one animated Hinglish card per gesture and Skip.
class GestureGuidePage extends StatefulWidget {
  const GestureGuidePage({
    this.isFirstLaunch = false,
    super.key,
  });

  final bool isFirstLaunch;

  @override
  State<GestureGuidePage> createState() => _GestureGuidePageState();
}

class _GestureGuidePageState extends State<GestureGuidePage> {
  final PageController _pageController = PageController();
  final ControlSettingsStore _settingsStore = ControlSettingsStore();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishGuide() async {
    await _settingsStore.saveGuideSeen(true);
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _openPractice() async {
    await _settingsStore.saveGuideSeen(true);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => const PracticeModePage(),
      ),
    );
  }

  void _nextPage() {
    if (_currentIndex < kGestureGuideItems.length - 1) {
      unawaited(
        _pageController.nextPage(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      unawaited(_openPractice());
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isLast = _currentIndex == kGestureGuideItems.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gesture guide'),
        leading: widget.isFirstLaunch
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: _finishGuide,
              ),
        automaticallyImplyLeading: false,
        actions: <Widget>[
          TextButton(
            onPressed: _finishGuide,
            child: Text(widget.isFirstLaunch ? 'Skip' : 'Done'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SuperHandsSpacing.lg),
          child: Column(
            children: <Widget>[
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: kGestureGuideItems.length,
                  onPageChanged: (idx) => setState(() => _currentIndex = idx),
                  itemBuilder: (context, index) {
                    final item = kGestureGuideItems[index];
                    return SingleChildScrollView(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(SuperHandsSpacing.lg),
                        decoration: BoxDecoration(
                          color: SuperHandsColors.card,
                          borderRadius: BorderRadius.circular(
                            SuperHandsSpacing.radiusLarge,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AnimatedHandIllustration(
                              gestureId: item.id,
                              assetPath: item.assetPath,
                              size: 204,
                            ),
                            const SizedBox(height: SuperHandsSpacing.lg),
                            if (item.youtubeOnly) ...<Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: SuperHandsSpacing.sm,
                                  vertical: SuperHandsSpacing.xxs,
                                ),
                                decoration: BoxDecoration(
                                  color: SuperHandsColors.accentSurface,
                                  borderRadius: BorderRadius.circular(
                                    SuperHandsSpacing.radiusPill,
                                  ),
                                ),
                                child: Text(
                                  'YouTube mode only',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: SuperHandsColors.accent,
                                  ),
                                ),
                              ),
                              const SizedBox(height: SuperHandsSpacing.xs),
                            ],
                            Text(
                              item.title,
                              style: textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: SuperHandsSpacing.xs),
                            Text(
                              item.shortGesture,
                              style: textTheme.titleMedium?.copyWith(
                                color: SuperHandsColors.accent,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: SuperHandsSpacing.md),
                            Text(
                              item.hinglishTip,
                              style: textTheme.bodyLarge?.copyWith(
                                color: SuperHandsColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: SuperHandsSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(
                  kGestureGuideItems.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: index == _currentIndex ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: index == _currentIndex
                          ? SuperHandsColors.accent
                          : SuperHandsColors.surfaceElevated,
                      borderRadius: BorderRadius.circular(
                        SuperHandsSpacing.radiusPill,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: SuperHandsSpacing.lg),
              Row(
                children: <Widget>[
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
                  const SizedBox(width: SuperHandsSpacing.sm),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _nextPage,
                      icon: Icon(
                        isLast
                            ? Icons.check_circle_rounded
                            : Icons.arrow_forward_rounded,
                      ),
                      label: Text(isLast ? 'Try Practice' : 'Next'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
