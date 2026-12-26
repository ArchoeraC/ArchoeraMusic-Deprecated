import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:archoera_music/main.dart';

void main() {
  testWidgets('App renders MaterialApp', (WidgetTester tester) async {
    await tester.pumpWidget(const ArchoeraMusicApp());
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}
