import 'package:flutter_test/flutter_test.dart';

import 'package:rescuelink/main.dart';

void main() {
  testWidgets('app renders home screen shell', (WidgetTester tester) async {
    await tester.pumpWidget(const RescueLinkApp());
    await tester.pump();

    expect(find.text('RescueLink Home'), findsOneWidget);
    expect(find.text('DEMO MODE'), findsOneWidget);
  });
}
