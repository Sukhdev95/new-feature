
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:testkosh/main.dart';
import 'package:testkosh/screens/splash_screen.dart';
import 'package:testkosh/widgets/testkosh_logo.dart';

void main() {
  testWidgets('TestKosh Splash Screen loads successfully', (
    WidgetTester tester,
  ) async {
    // TestKosh App को शुरू करें
    await tester.pumpWidget(const TestKoshApp());

    // Splash Screen, logo और loading indicator की जाँच करें।
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(TestKoshLogo), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Splash Screen का navigation पूरा होने से पहले Widget हटाएँ।
    // इससे Test के दौरान Supabase authentication call नहीं होगी।
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
