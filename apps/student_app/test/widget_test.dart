import 'package:flutter_test/flutter_test.dart';
import 'package:testkosh/main.dart';
import 'package:testkosh/screens/auth_screen.dart';
import 'package:testkosh/screens/splash_screen.dart';

void main() {
  testWidgets('TestKosh Splash Screen loads AuthScreen when logged out',
      (WidgetTester tester) async {
    await tester.pumpWidget(const TestKoshApp());
    await tester.pump();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(AuthScreen), findsOneWidget);
  });
}