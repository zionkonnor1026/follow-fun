// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:followfun/main.dart';

void main() {
  testWidgets('app renders login route on startup', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const FollowFunApp());
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('登录'), findsWidgets);
    expect(find.text('欢迎回来，开启有趣的旅程'), findsOneWidget);
  });
}
