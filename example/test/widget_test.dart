import 'package:example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('renders the example screen', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('QzLog example'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Insert log'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Export'), findsOneWidget);
  });
}
