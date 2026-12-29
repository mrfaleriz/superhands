import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:superhands_theme/superhands_theme.dart';

void main() {
  test('dark theme applies OLED black background, card shade, and zero outline', () {
    final theme = SuperHandsTheme.dark();

    expect(theme.scaffoldBackgroundColor, SuperHandsColors.background);
    expect(theme.cardTheme.color, SuperHandsColors.card);
    expect(theme.colorScheme.primary, SuperHandsColors.accent);
    expect(theme.colorScheme.outline, Colors.transparent);
    expect(theme.textTheme.bodyLarge?.fontSize, 16);
    expect(theme.textTheme.labelLarge?.fontSize, 16);
  });

  testWidgets('StatePanel renders each required status state cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SuperHandsTheme.dark(),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
            children: <Widget>[
              StatePanel(
                kind: ScreenStatusKind.loading,
                title: 'Loading',
                message: 'Starting service.',
              ),
              StatePanel(
                kind: ScreenStatusKind.error,
                title: 'Error',
                message: 'Something went wrong.',
              ),
              StatePanel(
                kind: ScreenStatusKind.disconnected,
                title: 'Disconnected',
                message: 'Waiting for PC.',
              ),
              StatePanel(
                kind: ScreenStatusKind.success,
                title: 'Connected',
                message: 'Ready to control.',
              ),
            ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('Error'), findsOneWidget);
    expect(find.text('Disconnected'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
