import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:donya_setare/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows the empty offline library for a new install',
      (WidgetTester tester) async {
    await tester.pumpWidget(const DonyaSetareApp());
    await tester.pumpAndSettle();
    expect(find.text('دنیای رنگی ستاره ✨'), findsOneWidget);
  });
}
