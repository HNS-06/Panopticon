import 'package:flutter_test/flutter_test.dart';
import 'package:panopticon_ui/main.dart';

void main() {
  testWidgets('Smoke test connect screen', (WidgetTester tester) async {
    await tester.pumpWidget(const PanopticonApp());
    expect(find.text('PANOPTICON v1.0'), findsOneWidget);
  });
}
