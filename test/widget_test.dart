import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ait_desktopmode/app.dart';

void main() {
  testWidgets('AitApp renders and transitions across screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const AitApp(enableNativeServices: false));
    await tester.pump();

    expect(find.text('A I T'), findsOneWidget);
    expect(find.text('New Chat'), findsOneWidget);

    // Switch to Floating Mode (uses pump because AnimatedEnergyOrb repeats continuously)
    await tester.tap(find.text('Float Mode'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Speak'), findsOneWidget);

    // Switch back to Expanded Chat
    await tester.tap(find.byTooltip('Expand Chat (Ctrl+M)'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('New Chat'), findsOneWidget);

    // Open Settings
    await tester.tap(find.text('Settings & Voice'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('1. AI CONFIGURATION'), findsOneWidget);
  });
}
