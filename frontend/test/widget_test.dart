import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:azhagutamil/app.dart';
import 'package:azhagutamil/core/storage/session_storage.dart';
import 'package:azhagutamil/features/auth/models/user.dart';

/// In-memory session so tests do not need the platform keystore.
class FakeSessionStorage extends SessionStorage {
  FakeSessionStorage([this.user]);
  AppUser? user;

  @override
  Future<AppUser?> restore() async => user;

  @override
  Future<void> clear() async => user = null;
}

/// Opens the app signed out and waits until the bundled fonts have loaded,
/// so no font-change frame is left pending when the test ends.
Future<void> openLogin(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionStorageProvider.overrideWithValue(FakeSessionStorage())],
      child: const AzhaguTamilApp(),
    ),
  );
  await tester.pump();
  await tester.pump();
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pumpAndSettle();
}

FilledButton signInButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in'));

void main() {
  testWidgets('signed-out user lands on a plain English login screen', (tester) async {
    await openLogin(tester);

    expect(find.text('Sign in to Azhagu Tamil'), findsOneWidget);
    expect(find.text('Username or Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('sign in stays disabled until username has 3 and password 4 characters', (tester) async {
    await openLogin(tester);
    final fields = find.byType(TextField);

    expect(signInButton(tester).onPressed, isNull);

    await tester.enterText(fields.at(0), 'ab');
    await tester.enterText(fields.at(1), '1234');
    await tester.pump();
    expect(signInButton(tester).onPressed, isNull);

    await tester.enterText(fields.at(0), 'abc');
    await tester.pump();
    expect(signInButton(tester).onPressed, isNotNull);
  });

  testWidgets('a field shows its error only after it has been left', (tester) async {
    await openLogin(tester);
    final fields = find.byType(TextField);

    await tester.tap(fields.at(0));
    await tester.enterText(fields.at(0), 'ab');
    await tester.pump();
    expect(find.text('Username or Email is required (min 3 chars).'), findsNothing);

    await tester.tap(fields.at(1)); // leave the username field
    await tester.pump();
    expect(find.text('Username or Email is required (min 3 chars).'), findsOneWidget);
  });

  testWidgets('tablet and small phone layouts render without overflow', (tester) async {
    for (final size in const [Size(800, 1280), Size(320, 568)]) {
      await openLogin(tester, size: size);
      expect(tester.takeException(), isNull, reason: 'at $size');
      expect(find.text('Sign in to Azhagu Tamil'), findsOneWidget);
    }
  });
}
