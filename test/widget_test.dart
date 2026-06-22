import 'package:conviqo/features/splash/presentation/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Splash shows Conviqo branding', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));

    expect(find.text('Conviqo'), findsOneWidget);
    expect(
      find.text('Speeding up the way teams communicate'),
      findsOneWidget,
    );
  });
}
