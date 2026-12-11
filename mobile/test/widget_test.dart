import 'package:aangan/app.dart';
import 'package:aangan/data/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpApp(WidgetTester tester, Map<String, Object> prefsValues) async {
  SharedPreferences.setMockInitialValues(prefsValues);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const AanganApp(),
  ));
  // Splash waits 1.2 s, then the router redirects.
  await tester.pump(const Duration(milliseconds: 1300));
  await tester.pumpAndSettle();
}

/// Lets mock-repository timers finish so no timer is left pending.
Future<void> flush(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pumpAndSettle();
}

const _onboardedUser =
    '{"id":"u_demo","phone":"+923001234567","name":"Ali Khan","city":"Lahore",'
    '"interest":"both","onboardingDone":true,"locationAllowed":false}';

void main() {
  testWidgets('new user lands on welcome and can reach phone entry', (tester) async {
    await pumpApp(tester, {});
    expect(find.text('Welcome to Aangan'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to Aangan'), findsOneWidget);

    // Invalid number shows a validation error.
    await tester.enterText(find.byType(TextFormField), '12345');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('valid Pakistani mobile number'), findsOneWidget);
    await flush(tester);
  });

  testWidgets('signed-in user goes to Home with bottom navigation', (tester) async {
    await pumpApp(tester, {'session.lang': 'en', 'session.user': _onboardedUser});
    expect(find.text('Ali'), findsOneWidget);
    expect(find.text('Ask Aangan AI'), findsOneWidget);
    expect(find.byKey(const Key('bottom_tabs')), findsOneWidget);

    await tester.tap(find.text('Market').last);
    await tester.pumpAndSettle();
    expect(find.text('Search animal, breed or city'), findsOneWidget);
    await flush(tester);
  });

  testWidgets('Urdu renders right-to-left', (tester) async {
    await pumpApp(tester, {'session.lang': 'ur', 'session.user': _onboardedUser});
    final dir = Directionality.of(tester.element(find.byKey(const Key('bottom_tabs'))));
    expect(dir, TextDirection.rtl);
    expect(find.text('منڈی'), findsWidgets);
    await flush(tester);
  });
}
