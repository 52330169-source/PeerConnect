import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerconnect/main.dart';
import 'package:peerconnect/services/session_store.dart';

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('welcome screen opens login and registration', (tester) async {
    await tester.pumpWidget(PeerConnectApp(sessionStore: MemorySessionStore()));
    await tester.pumpAndSettle();

    await _tapText(tester, 'Log in');
    expect(find.text('Welcome back'), findsOneWidget);

    await _tapText(tester, 'New here? Create an account');
    expect(find.text('Create your account'), findsOneWidget);
  });

  testWidgets('empty login form shows errors', (tester) async {
    await tester.pumpWidget(PeerConnectApp(sessionStore: MemorySessionStore()));
    await tester.pumpAndSettle();
    await _tapText(tester, 'Log in');
    await _tapText(tester, 'Log in');

    expect(find.text('Enter your email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(find.text('Login is not available yet.'), findsNothing);
  });

  testWidgets('registration rejects a mismatched password', (tester) async {
    await tester.pumpWidget(PeerConnectApp(sessionStore: MemorySessionStore()));
    await tester.pumpAndSettle();
    await _tapText(tester, 'Create account');

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), 'abcd1234');
    await tester.enterText(fields.at(3), 'abcd1235');
    await tester.pumpAndSettle();

    expect(find.text('Passwords do not match'), findsOneWidget);
  });

  // Small phone with large text: any layout overflow fails the test.
  testWidgets('screens fit a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(PeerConnectApp(sessionStore: MemorySessionStore()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await _tapText(tester, 'Create account');
    expect(tester.takeException(), isNull);

    await _tapText(tester, 'Already registered? Log in');
    expect(tester.takeException(), isNull);
  });
}
