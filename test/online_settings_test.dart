import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/app.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/auth/sign_in_screen.dart';
import 'package:testapp/features/family/family_controller.dart';
import 'package:testapp/features/home/home_screen.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/settings/settings_screen.dart';
import 'package:testapp/services/auth_service.dart';
import 'package:testapp/services/family_api.dart';
import 'package:testapp/services/reminder_service.dart';
import 'package:testapp/sync/sync_store.dart';

class _Auth extends AuthService {
  _Auth(this.email) : super(baseUrl: '');

  final String? email;

  @override
  Future<AuthSession?> currentSession({DateTime? now}) async => email == null
      ? null
      : AuthSession(email: email!, expiresAt: DateTime(2099));
}

class _Reminders extends ReminderService {
  _Reminders(super.repository);

  @override
  Future<void> rescheduleAll() async {}
  @override
  Future<void> ensurePermission() async {}
  @override
  Future<bool> notificationsAllowed() async => true;
}

class _CountingApi implements FamilyApi {
  int calls = 0;

  @override
  Future<Map<String, dynamic>> call(String action, Map<String, Object?> body) {
    calls++;
    throw const FamilyFailure('offline');
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;
  late _CountingApi api;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    String? email,
    Future<void> Function(PantryRepository repo)? seed,
  }) async {
    tester.view.physicalSize = const Size(400 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final database = db = AppDatabase.forTesting(NativeDatabase.memory());
    if (seed != null) await tester.runAsync(() => seed(PantryRepository(db)));
    api = _CountingApi();
    final c = container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        authServiceProvider.overrideWithValue(_Auth(email)),
        familyApiProvider.overrideWithValue(api),
        reminderServiceProvider.overrideWith(
          (ref) => _Reminders(ref.watch(repositoryProvider)),
        ),
      ],
    );
    addTearDown(() async {
      c.dispose();
      await database.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: child),
    );
    await settle(tester);
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  AppSetting settings() => container.read(settingsProvider).value!;

  testWidgets('off by default: no server entries, nothing to sign in to', (
    tester,
  ) async {
    await pump(tester, const MaterialApp(home: SettingsScreen()));
    expect(find.text('Sign-in & family sharing'), findsOneWidget);
    expect(find.textContaining('no server is used'), findsOneWidget);
    expect(find.text('Server address'), findsNothing);
    expect(find.text('Family sharing'), findsNothing);
    expect(find.text('Sign out'), findsNothing);
    await finish(tester);
  });

  testWidgets('turning it on shows the server, test and family entries', (
    tester,
  ) async {
    await pump(tester, const MaterialApp(home: SettingsScreen()));
    await tester.tap(find.text('Sign-in & family sharing'));
    await settle(tester);
    expect(settings().onlineEnabled, isTrue);
    expect(find.text('Server address'), findsOneWidget);
    expect(find.text('Not set'), findsOneWidget); // no AUTH_BASE_URL in tests
    expect(find.text('Test connection'), findsOneWidget);
    expect(find.text('Family sharing'), findsOneWidget);

    // Only https addresses are saved.
    await tester.tap(find.text('Server address'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'http://insecure.test/api');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.textContaining('Use an https:// address'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' https://pantry.test/api ');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(settings().serverUrl, 'https://pantry.test/api');
    expect(container.read(serverUrlProvider), 'https://pantry.test/api');
    expect(container.read(familyServerUrlProvider), 'https://pantry.test/api');
    expect(find.text('https://pantry.test/api'), findsOneWidget);

    // Signed out: sign-in can't be required yet.
    await tester.tap(find.text('Require sign-in to open the app'));
    await settle(tester);
    expect(find.textContaining('Sign in first'), findsOneWidget);
    expect(settings().requireSignIn, isFalse);

    // Off again: the family server address is withheld.
    await tester.tap(find.text('Sign-in & family sharing'));
    await settle(tester);
    expect(container.read(familyServerUrlProvider), '');
    await finish(tester);
  });

  testWidgets('signed in: sign-in can be required, and sign out is shown', (
    tester,
  ) async {
    await pump(
      tester,
      const MaterialApp(home: SettingsScreen()),
      email: 'me@x.com',
      seed: (repo) => repo.updateSettings(onlineEnabled: true),
    );
    expect(find.text('me@x.com'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    await tester.tap(find.text('Require sign-in to open the app'));
    await settle(tester);
    expect(settings().requireSignIn, isTrue);
    expect(container.read(requireSignInProvider), isTrue);
    await finish(tester);
  });

  testWidgets('the app opens on sign-in only when it is required', (
    tester,
  ) async {
    await pump(tester, const PantryApp());
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
    await finish(tester);

    await pump(
      tester,
      const PantryApp(),
      seed: (repo) =>
          repo.updateSettings(onlineEnabled: true, requireSignIn: true),
    );
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await finish(tester);

    // Required but online switched off: the app just opens.
    await pump(
      tester,
      const PantryApp(),
      seed: (repo) =>
          repo.updateSettings(onlineEnabled: false, requireSignIn: true),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    await finish(tester);
  });

  testWidgets('switched off, a family phone makes no server calls', (
    tester,
  ) async {
    await pump(
      tester,
      const MaterialApp(home: SettingsScreen()),
      seed: (repo) async {
        await SyncStore(db).enable(
          'f1',
          '{"id":"f1","owner":"me@x.com","members":["me@x.com"],"isOwner":true}',
          0,
        );
      },
    );
    final status = (await tester.runAsync(
      () => container.read(familyProvider.future),
    ))!;
    expect(status.inFamily, isTrue);
    expect(status.online, isFalse);
    await tester.runAsync(
      () => container.read(familyProvider.notifier).syncNow(),
    );
    expect(api.calls, 0);
    await finish(tester);
  });
}
