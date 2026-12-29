import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:superhands_gesture_engine/gesture_engine.dart';
import 'package:superhands_mobile/src/guide/gesture_guide_data.dart';
import 'package:superhands_mobile/src/guide/gesture_guide_page.dart';
import 'package:superhands_mobile/src/guide/practice_mode_page.dart';
import 'package:superhands_mobile/src/settings/control_settings_store.dart';
import 'package:superhands_theme/superhands_theme.dart';

void main() {
  test('contains all 10 gesture guide cards with easy Hinglish tips', () {
    expect(kGestureGuideItems.length, 10);
    expect(
      kGestureGuideItems.where((item) => item.youtubeOnly).length,
      3,
    );
    for (final item in kGestureGuideItems) {
      expect(item.title.trim(), isNotEmpty);
      expect(item.shortGesture.trim(), isNotEmpty);
      expect(item.hinglishTip.trim(), isNotEmpty);
    }
  });

  test('matchesPracticeTarget awards tick for corresponding gesture event', () {
    const clickOutput = GestureOutput(
      pose: HandPose.pinch,
      label: 'Click',
      isPinching: false,
      isDragging: false,
      isCursorFrozen: false,
      isPaused: false,
      events: <GestureEvent>[ClickEvent()],
    );

    expect(matchesPracticeTarget(GestureGuideId.click, clickOutput), isTrue);
    expect(matchesPracticeTarget(GestureGuideId.scroll, clickOutput), isFalse);

    const ytFsOutput = GestureOutput(
      pose: HandPose.thumbsUp,
      label: 'Fullscreen',
      isPinching: false,
      isDragging: false,
      isCursorFrozen: false,
      isPaused: false,
      events: <GestureEvent>[YtFullscreenEvent()],
    );
    expect(
      matchesPracticeTarget(GestureGuideId.ytFullscreen, ytFsOutput),
      isTrue,
    );
  });

  test('ControlSettingsStore persists sensitivity, scroll speed, camera, and guide flag', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = ControlSettingsStore(preferences: prefs);

    await store.saveSensitivity(1.8);
    await store.saveScrollSpeed(1.4);
    await store.saveDefaultFrontCamera(false);
    await store.saveGuideSeen(true);

    expect(await store.loadSensitivity(), closeTo(1.8, 0.001));
    expect(await store.loadScrollSpeed(), closeTo(1.4, 0.001));
    expect(await store.loadDefaultFrontCamera(), isFalse);
    expect(await store.loadGuideSeen(), isTrue);
  });

  testWidgets('GestureGuidePage displays Skip on first launch and first Hinglish card', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(
      MaterialApp(
        theme: SuperHandsTheme.dark(),
        home: const GestureGuidePage(isFirstLaunch: true),
      ),
    );

    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Cursor move karo'), findsOneWidget);
    expect(find.text('1 ungli (thumb chhod ke)'), findsOneWidget);
  });
}
