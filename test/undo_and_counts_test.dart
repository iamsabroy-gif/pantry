import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/inventory/inventory_screen.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/reorder/reorder_list_state.dart';
import 'package:testapp/features/reorder/reorder_screen.dart';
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

OrderDraftItem _item(String name, {bool staple = false, int shelf = 30}) =>
    OrderDraftItem(
      name: name,
      category: 'dairy',
      shelfLifeDays: shelf,
      storage: 'fridge',
      isStaple: staple,
      packSize: 1,
      unit: 'l',
      pricePaise: 6000,
    );

void main() {
  group('repository undo', () {
    late AppDatabase db;
    late PantryRepository repo;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = PantryRepository(db);
    });
    tearDown(() => db.close());

    Future<List<StockBatch>> batches() => db.select(db.stockBatches).get();

    test('undo restores swipe-closed batches and drops their usage', () async {
      await repo.addManualItem(item: _item('Milk'));
      await repo.addManualItem(item: _item('Milk'));
      final before = await batches();
      final change =
          await repo.closeAllActiveBatches(before.first.productId, 'wasted');
      expect((await batches()).every((b) => b.state == 'wasted'), isTrue);
      expect(await db.select(db.consumptionEvents).get(), hasLength(2));

      await repo.undo(change);
      final after = await batches();
      expect(after.every((b) => b.state == 'active' && b.remaining == 1),
          isTrue);
      expect(after.every((b) => b.closedAt == null), isTrue);
      expect(await db.select(db.consumptionEvents).get(), isEmpty);
    });

    test('undo restores partial use, quantity edit and expiry edit', () async {
      await repo.addManualItem(item: _item('Milk'));
      final b = (await batches()).single;

      final used = await repo.consumeProductFifo(b.productId, 250, 'ml');
      expect((await batches()).single.remaining, closeTo(0.75, 1e-9));
      await repo.undo(used);
      expect((await batches()).single.remaining, 1);

      final edited = await repo.updateBatch(b.id, remaining: 0.2);
      await repo.undo(edited);
      expect((await batches()).single.remaining, 1);

      final expiry =
          await repo.updateBatch(b.id, expiresAt: DateTime(2030, 1, 1));
      await repo.undo(expiry);
      expect((await batches()).single.expiresAt, b.expiresAt);
      expect(await db.select(db.consumptionEvents).get(), isEmpty);
    });
  });

  group('screens', () {
    late AppDatabase db;
    late ProviderContainer container;

    Future<void> pump(
      WidgetTester tester,
      Widget home, {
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
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: home),
      ));
    }

    // Drift streams need real async time to deliver.
    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('swipe used shows Undo; Undo brings the item back',
        (tester) async {
      await pump(tester, const InventoryScreen());
      await tester.runAsync(() => PantryRepository(db)
          .addManualItem(item: _item('Toned Milk', shelf: 1)));
      await settle(tester);

      expect(find.text('Use soon (1)'), findsOneWidget);
      expect(find.text('Toned Milk'), findsOneWidget);
      expect(container.read(useSoonCountProvider), 1);

      await tester.drag(find.text('Toned Milk'), const Offset(600, 0));
      await settle(tester);
      expect(find.text('Toned Milk marked as used up.'), findsOneWidget);
      expect(find.text('Use soon (0)'), findsOneWidget);
      expect(find.text('Finished (1)'), findsOneWidget);
      expect(container.read(useSoonCountProvider), 0);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Use soon (1)'), findsOneWidget);
      expect(find.text('Toned Milk'), findsOneWidget);
      expect(container.read(useSoonCountProvider), 1);
      expect(await tester.runAsync(() => db.select(db.consumptionEvents).get()),
          isEmpty);
    });

    testWidgets('re-order badge count follows removals and added items',
        timeout: const Timeout(Duration(seconds: 30)), (tester) async {
      await pump(tester, const ReorderScreen(), seed: (repo) async {
        for (final n in ['Milk', 'Curd']) {
          await repo.addManualItem(item: _item(n, staple: true));
          final p = (await db.select(db.products).get())
              .firstWhere((p) => p.name == n);
          await repo.closeAllActiveBatches(p.id, 'used');
        }
      });
      await settle(tester);
      expect(container.read(reorderCountProvider), 2);

      await tester.tap(find.byTooltip('Remove from list').first);
      await settle(tester);
      expect(container.read(reorderCountProvider), 1);

      container.read(reorderEditsProvider.notifier).addCustom('Bread');
      await settle(tester);
      expect(find.text('Bread'), findsOneWidget);
      expect(container.read(reorderCountProvider), 2);
    });
  });
}
