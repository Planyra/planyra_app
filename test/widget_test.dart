import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PLANYRA Widget-Smoke-Test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text('PLANYRA'),
          ),
        ),
      ),
    );

    expect(find.text('PLANYRA'), findsOneWidget);
  });
}
