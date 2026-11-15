import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tests_ian/widgets/greeting_card.dart';

void main() {
  group('GreetingCard widget tests', () {
    testWidgets('Displays Hello, Alice! exactly once', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GreetingCard(userName: 'Alice')),
        ),
      );

      expect(find.text('Hello, Alice!'), findsOneWidget);
    });

    testWidgets('Initially displays Likes: 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GreetingCard(userName: 'Alice')),
        ),
      );

      expect(find.text('Likes: 0'), findsOneWidget);
    });

    testWidgets('Tapping Like updates the display to Likes: 1', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GreetingCard(userName: 'Alice')),
        ),
      );

      await tester.tap(find.byKey(const Key('like_button_key')));
      await tester.pump();

      expect(find.text('Likes: 1'), findsOneWidget);
    });
  });
}
