import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/family/family_controller.dart';
import 'package:testapp/features/family/family_screen.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/reorder/shop_on_store.dart';
import 'package:testapp/services/auth_service.dart';
import 'package:testapp/services/store_launcher.dart';
import 'package:testapp/sync/family_sync.dart';

import 'support/fake_family_server.dart';

class _SignedIn extends AuthService {
  _SignedIn(this.email) : super(baseUrl: 'https://example.test/api');

  final String? email;

  @override
  Future<AuthSession?> currentSession({DateTime? now}) async => email == null
      ? null
      : AuthSession(email: email!, expiresAt: DateTime(2099));
}

class _FakeLauncher extends StoreLauncher {
  final opened = <(List<String>, String)>[];

  @override
  Future<StoreOpenResult> openInApp(List<String> packages, String url) async {
    opened.add((packages, url));
    return StoreOpenResult.search;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late ProviderContainer container;
  late FakeFamilyServer server;
  late _FakeLauncher launcher;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> pump(
    WidgetTester tester, {
    String? email = 'owner@x.com',
    String serverUrl = 'https://example.test/api',
  }) async {
    final database = db = AppDatabase.forTesting(NativeDatabase.memory());
    server = FakeFamilyServer();
    launcher = _FakeLauncher();
    final c = container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        onlineEnabledProvider.overrideWithValue(true),
        authServiceProvider.overrideWithValue(_SignedIn(email)),
        familyServerUrlProvider.overrideWithValue(serverUrl),
        familyApiProvider.overrideWithValue(server.client(email ?? '')),
        storeLauncherProvider.overrideWithValue(launcher),
      ],
    );
    addTearDown(() async {
      c.dispose();
      await database.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: FamilyScreen()),
      ),
    );
    await settle(tester);
  }

  /// Ends the test without pending sync timers (the database closes in tearDown).
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  testWidgets('no server address: explains what is missing', (tester) async {
    await pump(tester, serverUrl: '');
    expect(find.textContaining('needs a server address'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('signed out: offers sign-in', (tester) async {
    await pump(tester, email: null);
    expect(find.text('Sign in with email'), findsOneWidget);
    expect(find.text('Start a family'), findsNothing);
    await finish(tester);
  });

  testWidgets('start a family, then invite on WhatsApp', (tester) async {
    await pump(tester);
    expect(find.text('Signed in as owner@x.com'), findsOneWidget);

    await tester.tap(find.text('Start a family'));
    await settle(tester);
    expect(find.text('owner@x.com'), findsOneWidget);
    expect(find.text('Owner · You'), findsOneWidget);
    expect(find.textContaining('Last synced'), findsOneWidget);

    await tester.tap(find.text('Invite on WhatsApp'));
    await settle(tester);
    expect(launcher.opened.single.$1, ['com.whatsapp', 'com.whatsapp.w4b']);
    final url = Uri.parse(launcher.opened.single.$2);
    expect(url.host, 'wa.me');
    final code = server.invites.keys.single;
    expect(url.queryParameters['text'], inviteMessage(code));
    expect(find.text('Invite code'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('joining asks before replacing this phone\'s pantry', (
    tester,
  ) async {
    await pump(tester, email: 'kid@x.com');
    // Someone else's family, with an invite waiting.
    final ownerDb = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(ownerDb.close);
    await tester.runAsync(() async {
      final ownerSync = await _ownerPhone(ownerDb, server);
      final invite = await ownerSync.invite();
      await PantryRepository(db).addManualItem(
        item: const OrderDraftItem(
          name: 'Kid Snack',
          category: 'snacks',
          shelfLifeDays: 30,
          storage: 'pantry',
          isStaple: false,
          packSize: 1,
          unit: 'pc',
        ),
      );
      _code = invite.code;
    });

    await tester.tap(find.text('Join with a code'));
    await settle(tester);
    await tester.enterText(find.byType(TextField), _code!);
    await tester.tap(find.text('Join'));
    await settle(tester);
    expect(find.text('Replace this phone\'s pantry?'), findsOneWidget);
    await tester.tap(find.text('Join and replace'));
    await settle(tester);
    await settle(tester);

    expect(find.text('owner@x.com'), findsOneWidget);
    expect(find.text('kid@x.com'), findsOneWidget);
    final names = await tester.runAsync(
      () async => (await db.select(db.products).get()).map((p) => p.name),
    );
    expect(names, ['Owner Rice']);
    await finish(tester);
  });
}

String? _code;

Future<FamilySync> _ownerPhone(
  AppDatabase ownerDb,
  FakeFamilyServer server,
) async {
  final repo = PantryRepository(ownerDb);
  await repo.addManualItem(
    item: const OrderDraftItem(
      name: 'Owner Rice',
      category: 'staples',
      shelfLifeDays: 300,
      storage: 'pantry',
      isStaple: true,
      packSize: 5,
      unit: 'kg',
    ),
  );
  final container = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(ownerDb),
      familyApiProvider.overrideWithValue(server.client('owner@x.com')),
    ],
  );
  addTearDown(container.dispose);
  final sync = container.read(familySyncProvider);
  await sync.create();
  return sync;
}
