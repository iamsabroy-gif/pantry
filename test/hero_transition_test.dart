import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/home/common.dart';
import 'package:testapp/features/home/home_screen.dart';
import 'package:testapp/features/inventory/item_detail_screen.dart';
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

Finder _heroWithPrefix(String prefix) => find.byWidgetPredicate(
  (w) => w is Hero && w.tag is String && (w.tag as String).startsWith(prefix),
  // The tab that is not shown is offstage in the IndexedStack.
  skipOffstage: false,
);

void main() {
  group('ItemIcon', () {
    Widget host(Widget child, {bool disableAnimations = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(body: Center(child: child)),
      ),
    );

    testWidgets('wraps the tile in a Hero when given a tag', (tester) async {
      await tester.pumpWidget(
        host(
          const ItemIcon(category: 'dairy', color: Colors.green, heroTag: 't'),
        ),
      );
      expect(find.byType(Hero), findsOneWidget);
      expect(find.byIcon(Icons.local_drink_outlined), findsOneWidget);
    });

    testWidgets('no Hero without a tag', (tester) async {
      await tester.pumpWidget(
        host(const ItemIcon(category: 'dairy', color: Colors.green)),
      );
      expect(find.byType(Hero), findsNothing);
    });

    testWidgets('no Hero when the platform asks for reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          const ItemIcon(category: 'dairy', color: Colors.green, heroTag: 't'),
          disableAnimations: true,
        ),
      );
      expect(find.byType(Hero), findsNothing);
    });

    testWidgets('keeps the requested size', (tester) async {
      await tester.pumpWidget(
        host(const ItemIcon(category: 'dairy', color: Colors.green, size: 64)),
      );
      expect(tester.getSize(find.byType(ItemIcon)), const Size(64, 64));
    });
  });

  test('hero tags differ per list for the same product', () {
    final tags = {for (final s in HeroSource.values) itemHeroTag(s, 'p1')};
    expect(tags, hasLength(HeroSource.values.length));
  });

  testWidgets('Today and Pantry open item detail with a matching hero', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.runAsync(
      () => PantryRepository(db).addManualItem(
        item: OrderDraftItem(
          name: 'Toned Milk',
          category: 'dairy',
          shelfLifeDays: 1,
          storage: 'fridge',
          isStaple: false,
          packSize: 1,
          unit: 'l',
          pricePaise: 6000,
        ),
      ),
    );
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
        reminderServiceProvider.overrideWith(
          (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
        ),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    await settle();

    // The same product is in both tabs (one route, IndexedStack), each with
    // its own tag prefix.
    expect(_heroWithPrefix('today-'), findsOneWidget);
    expect(_heroWithPrefix('pantry-'), findsOneWidget);
    final todayTag = tester.widget<Hero>(_heroWithPrefix('today-')).tag;

    // Today → detail: the detail header hero has the Today tag.
    await tester.tap(find.text('Toned Milk').first);
    await settle();
    expect(tester.takeException(), isNull);
    final detail = tester.widget<ItemDetailScreen>(
      find.byType(ItemDetailScreen),
    );
    expect(detail.heroTag, todayTag);
    expect(
      find.descendant(
        of: find.byType(ItemDetailScreen),
        matching: find.byWidgetPredicate((w) => w is Hero && w.tag == todayTag),
      ),
      findsOneWidget,
    );

    await tester.pageBack();
    await settle();

    // Pantry → detail: the detail header hero has the Pantry tag.
    await tester.tap(find.text('Pantry'));
    await settle();
    final pantryTag = tester.widget<Hero>(_heroWithPrefix('pantry-')).tag;
    await tester.tap(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text('Toned Milk'),
      ),
    );
    await settle();
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<ItemDetailScreen>(find.byType(ItemDetailScreen)).heroTag,
      pantryTag,
    );
  });
}
