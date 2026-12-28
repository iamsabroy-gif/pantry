import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/reorder/reorder_list_state.dart';
import 'package:testapp/features/reorder/reorder_screen.dart';
import 'package:testapp/services/reminder_service.dart';

class _FakeReminderService extends ReminderService {
  _FakeReminderService(super.repository);

  @override
  Future<void> rescheduleAll() async {}
}

OrderDraftItem _item(String name, {bool staple = true}) => OrderDraftItem(
  name: name,
  category: 'dairy',
  shelfLifeDays: 30,
  storage: 'fridge',
  isStaple: staple,
  packSize: 1,
  unit: 'l',
  pricePaise: 6000,
);

/// Adds [names] as staples and uses them up, so they are on the Shop list.
Future<Map<String, String>> _runOut(AppDatabase db, List<String> names) async {
  final repo = PantryRepository(db);
  final ids = <String, String>{};
  for (final n in names) {
    await repo.addManualItem(item: _item(n));
    final p = (await db.select(db.products).get()).firstWhere(
      (p) => p.name == n,
    );
    await repo.closeAllActiveBatches(p.id, 'used');
    ids[n] = p.id;
  }
  return ids;
}

ProviderContainer _container(AppDatabase db) {
  final c = ProviderContainer(
    overrides: [
      databaseProvider.overrideWithValue(db),
      reminderServiceProvider.overrideWith(
        (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
      ),
    ],
  );
  // Keep the list and its pruning alive, as the Shop tab badge does.
  c.listen(reorderCountProvider, (_, _) {});
  return c;
}

/// Lets drift streams, the saved-list load and saves run.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 80));

void main() {
  group('ordered and cleared items', () {
    late AppDatabase db;

    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    test('ordered items leave the to-buy count', () async {
      final ids = await _runOut(db, ['Milk', 'Curd']);
      final c = _container(db);
      addTearDown(c.dispose);
      await _settle();
      expect(c.read(reorderCountProvider), 2);

      c.read(reorderEditsProvider.notifier).markOrdered([ids['Milk']!]);
      expect(c.read(reorderCountProvider), 1);

      c.read(reorderEditsProvider.notifier).markNotOrdered(ids['Milk']!);
      expect(c.read(reorderCountProvider), 2);
    });

    test('the list edits survive a restart', () async {
      final ids = await _runOut(db, ['Milk', 'Curd']);
      final first = _container(db);
      await _settle();
      first.read(reorderEditsProvider.notifier)
        ..markOrdered([ids['Milk']!])
        ..setPacks(ids['Curd']!, 3, isCustom: false)
        ..addCustom('Bread');
      await _settle();
      first.dispose();

      final second = _container(db);
      addTearDown(second.dispose);
      await _settle();
      final edits = second.read(reorderEditsProvider);
      expect(edits.orderedIds, {ids['Milk']});
      expect(edits.packs, {ids['Curd']: 3});
      expect(edits.custom.single.name, 'Bread');
      expect(second.read(reorderCountProvider), 2); // Curd and Bread
    });

    test('restocking an ordered item (the invoice) takes it off the list; '
        'it comes back to buy when it runs out again', () async {
      final ids = await _runOut(db, ['Milk']);
      final c = _container(db);
      addTearDown(c.dispose);
      await _settle();
      c.read(reorderEditsProvider.notifier).markOrdered([ids['Milk']!]);

      final repo = PantryRepository(db);
      await repo.addManualItem(item: _item('Milk')); // Delivered.
      await _settle();
      expect(c.read(reorderEditsProvider).orderedIds, isEmpty);
      expect(c.read(reorderCountProvider), 0);

      await repo.closeAllActiveBatches(ids['Milk']!, 'used');
      await _settle();
      expect(c.read(reorderCountProvider), 1);
      expect(c.read(reorderEditsProvider).orderedIds, isEmpty);
    });

    test('clear list hides suggested items until they are restocked and '
        'deletes items added by hand', () async {
      final ids = await _runOut(db, ['Milk', 'Curd']);
      final c = _container(db);
      addTearDown(c.dispose);
      await _settle();
      final notifier = c.read(reorderEditsProvider.notifier)
        ..addCustom('Bread');
      notifier.markOrdered([ids['Curd']!]);

      notifier.clearAll(ids.values);
      expect(c.read(reorderCountProvider), 0);
      expect(c.read(reorderEditsProvider).custom, isEmpty);
      expect(c.read(reorderEditsProvider).orderedIds, isEmpty);

      // Still out of stock: stays cleared.
      await _settle();
      expect(c.read(reorderCountProvider), 0);

      // Restocked from the invoice, then used up: back on the list.
      final repo = PantryRepository(db);
      await repo.addManualItem(item: _item('Milk'));
      await _settle();
      await repo.closeAllActiveBatches(ids['Milk']!, 'used');
      await _settle();
      expect(c.read(reorderCountProvider), 1);
    });

    test('clear ordered keeps the items still to buy', () async {
      final ids = await _runOut(db, ['Milk', 'Curd']);
      final c = _container(db);
      addTearDown(c.dispose);
      await _settle();
      final notifier = c.read(reorderEditsProvider.notifier)
        ..addCustom('Bread');
      final bread = c.read(reorderEditsProvider).custom.single.id;
      notifier.markOrdered([ids['Milk']!, bread]);

      notifier.clearOrdered();
      final edits = c.read(reorderEditsProvider);
      expect(edits.orderedIds, isEmpty);
      expect(edits.custom, isEmpty);
      expect(edits.removedIds, {ids['Milk']});
      expect(c.read(reorderCountProvider), 1); // Curd
    });

    test('an unreadable saved list starts empty', () async {
      await PantryRepository(db).saveShopListState('not json');
      final c = _container(db);
      addTearDown(c.dispose);
      await _settle();
      expect(c.read(reorderEditsProvider).isEmpty, isTrue);
    });
  });

  test('upgrading a version 8 database adds the Shop list table', () async {
    final dir = await Directory.systemTemp.createTemp('pantry_v8');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    // Build today's schema, then turn it back into version 8.
    final v8 = AppDatabase.forTesting(NativeDatabase(file));
    await v8.customSelect('SELECT 1').get();
    await v8.customStatement('DROP TABLE shop_list_states');
    await v8.customStatement('PRAGMA user_version = 8');
    await v8.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    final repo = PantryRepository(upgraded);
    expect(await repo.getShopListState(), isNull);
    await repo.saveShopListState('{"v":1}');
    expect(await repo.getShopListState(), '{"v":1}');
  });

  group('Shop screen', () {
    late AppDatabase db;
    late ProviderContainer container;

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(400 * 3, 900 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => _runOut(db, ['Milk', 'Curd']));
      container = _container(db);
      addTearDown(() async {
        container.dispose();
        await db.close();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ReorderScreen()),
        ),
      );
      await settle(tester);
    }

    testWidgets('tick, mark as ordered, undo', (tester) async {
      await pump(tester);
      expect(find.textContaining('Ordered ·'), findsNothing);

      await tester.tap(find.text('Milk'));
      await tester.pump();
      await tester.tap(find.text('Mark ticked as ordered (1)'));
      await settle(tester);

      expect(find.text('Ordered · waiting for invoice (1)'), findsOneWidget);
      expect(find.text('Marked 1 item as ordered.'), findsOneWidget);
      expect(container.read(reorderCountProvider), 1);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.textContaining('Ordered ·'), findsNothing);
      expect(container.read(reorderCountProvider), 2);
    });

    testWidgets('mark all as ordered shows the import prompt', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('List options'));
      await settle(tester);
      await tester.tap(find.text('Mark all as ordered'));
      await settle(tester);

      expect(find.text('Everything on your list is ordered'), findsOneWidget);
      expect(find.text('Ordered · waiting for invoice (2)'), findsOneWidget);
      expect(container.read(reorderCountProvider), 0);

      // An item can go back to the list.
      await tester.tap(find.byTooltip('Not ordered').first);
      await settle(tester);
      expect(find.text('Ordered · waiting for invoice (1)'), findsOneWidget);
      expect(container.read(reorderCountProvider), 1);
    });

    testWidgets('clear list asks first, then offers undo', (tester) async {
      await pump(tester);
      await tester.tap(find.byTooltip('List options'));
      await settle(tester);
      await tester.tap(find.text('Clear list'));
      await settle(tester);
      expect(find.text('Clear the Shop list?'), findsOneWidget);

      // Cancel keeps everything.
      await tester.tap(find.text('Cancel'));
      await settle(tester);
      expect(container.read(reorderCountProvider), 2);

      await tester.tap(find.byTooltip('List options'));
      await settle(tester);
      await tester.tap(find.text('Clear list'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Clear list'));
      await settle(tester);
      expect(find.textContaining('Nothing to re-order.'), findsOneWidget);
      expect(container.read(reorderCountProvider), 0);

      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(find.text('Milk'), findsOneWidget);
      expect(container.read(reorderCountProvider), 2);
    });

    testWidgets('clear in the Ordered section', (tester) async {
      await pump(tester);
      await tester.tap(find.text('Curd'));
      await tester.pump();
      await tester.tap(find.text('Mark ticked as ordered (1)'));
      await settle(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Clear'));
      await settle(tester);

      expect(find.textContaining('Ordered ·'), findsNothing);
      expect(find.text('Curd'), findsNothing);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Cleared 1 ordered item.'), findsOneWidget);
    });
  });
}
