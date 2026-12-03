import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/app.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/new_layout/new_layout_home.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/services/reminder_service.dart';

class _FixedToday extends TodayNotifier {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}

class _FakeReminderService extends ReminderService {
  _FakeReminderService(super.repository);

  @override
  Future<void> rescheduleAll() async {}
}

OrderDraftItem _item(
  String name, {
  bool staple = false,
  int shelf = 30,
  String category = 'dairy',
}) =>
    OrderDraftItem(
      name: name,
      category: category,
      shelfLifeDays: shelf,
      storage: 'fridge',
      isStaple: staple,
      packSize: 1,
      unit: 'l',
      pricePaise: 6000,
    );

void main() {
  late AppDatabase db;
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester,
    Widget app, {
    Future<void> Function(PantryRepository repo)? seed,
  }) async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    if (seed != null) {
      await tester.runAsync(() => seed(PantryRepository(db)));
    }
    container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      todayProvider.overrideWith(_FixedToday.new),
      reminderServiceProvider.overrideWith(
        (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
      ),
    ]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: app),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('New layout switch toggles between classic and new tabs',
      (tester) async {
    await pump(tester, const PantryApp());
    await settle(tester);

    // Classic layout by default.
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Stats'), findsOneWidget);
    expect(find.byType(NewLayoutHome), findsNothing);

    await tester.tap(find.text('Settings'));
    await settle(tester);
    await tester.tap(find.text('New layout'));
    await settle(tester);

    expect(find.byType(NewLayoutHome), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Inventory'), findsNothing);

    // Settings is under the gear on Today; switching off restores classic.
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.text('New layout'));
    await settle(tester);
    await tester.pageBack();
    await settle(tester);
    expect(find.byType(NewLayoutHome), findsNothing);
    expect(find.text('Inventory'), findsOneWidget);
  });

  testWidgets('Today: use-first item, Used with Undo, running out, Shop tab',
      (tester) async {
    await pump(
      tester,
      const MaterialApp(home: NewLayoutHome()),
      seed: (repo) async {
        await repo.addManualItem(item: _item('Toned Milk', shelf: 1));
        await repo.addManualItem(item: _item('Basmati Rice', shelf: 300));
        await repo.addManualItem(item: _item('Sugar', staple: true));
        final sugar = (await repo.watchInventory().first)
            .firstWhere((i) => i.product.name == 'Sugar');
        await repo.closeAllActiveBatches(sugar.product.id, 'used');
      },
    );
    await settle(tester);

    expect(find.text('1 item needs using soon.'), findsOneWidget);
    expect(find.text('Toned Milk'), findsOneWidget);
    expect(find.text('Basmati Rice'), findsNothing);
    expect(find.text('RUNNING OUT (1)'), findsOneWidget);

    await tester.tap(find.text('Used').first);
    await settle(tester);
    expect(find.text('Toned Milk marked as used up.'), findsOneWidget);
    expect(find.text('All caught up'), findsOneWidget);
    expect(container.read(useSoonCountProvider), 0);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Toned Milk'), findsOneWidget);

    await tester.tap(find.text('Shop →'));
    await settle(tester);
    expect(find.text('Sugar'), findsOneWidget);
    expect(find.textContaining('Find all on Blinkit (1)'), findsOneWidget);
  });

  testWidgets('Pantry: search, category filter and item menu', (tester) async {
    await pump(
      tester,
      const MaterialApp(home: NewLayoutHome()),
      seed: (repo) async {
        await repo.addManualItem(item: _item('Toned Milk', shelf: 5));
        await repo.addManualItem(
          item: _item('Basmati Rice', shelf: 300, category: 'staples'),
        );
      },
    );
    await settle(tester);
    await tester.tap(find.text('Pantry'));
    await settle(tester);

    expect(find.text('Pantry (2)'), findsOneWidget);
    expect(find.text('Toned Milk'), findsOneWidget);
    expect(find.text('Basmati Rice'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Staples'));
    await settle(tester);
    expect(find.text('Toned Milk'), findsNothing);
    expect(find.text('Basmati Rice'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.enterText(find.byType(TextField), 'milk');
    await settle(tester);
    expect(find.text('Basmati Rice'), findsNothing);

    await tester.tap(find.byTooltip('Actions'));
    await settle(tester);
    await tester.tap(find.text('Wasted'));
    await settle(tester);
    expect(find.text('Toned Milk marked as wasted.'), findsOneWidget);
    expect(find.text('Finished items (1)'), findsOneWidget);
  });
}
