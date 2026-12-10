import 'package:drift/native.dart';
import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/app.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/empty_art.dart';
import 'package:testapp/features/home/home_screen.dart';
import 'package:testapp/features/home/pantry_tab.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/staggered_entry.dart';
import 'package:testapp/features/stats/stats_screen.dart';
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
}) => OrderDraftItem(
  name: name,
  category: category,
  shelfLifeDays: shelf,
  storage: 'fridge',
  isStaple: staple,
  packSize: 1,
  unit: 'l',
  pricePaise: 6000,
);

// OpenContainer is generic, so match by `is` rather than exact type.
final _monthCard = find.byWidgetPredicate((w) => w is OpenContainer);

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
    container = ProviderContainer(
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
      UncontrolledProviderScope(container: container, child: app),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('app opens on Today · Pantry · Shop; no layout switch', (
    tester,
  ) async {
    await pump(tester, const PantryApp());
    await settle(tester);

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Pantry'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);
    expect(find.text('Inventory'), findsNothing);

    // Settings is under the gear on Today.
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    expect(find.text('Daily use-soon reminders'), findsOneWidget);
    expect(find.text('New layout'), findsNothing);
  });

  testWidgets('Today: use-first item, Used with Undo, running out, Shop tab', (
    tester,
  ) async {
    await pump(
      tester,
      const MaterialApp(home: HomeScreen()),
      seed: (repo) async {
        await repo.addManualItem(item: _item('Toned Milk', shelf: 1));
        await repo.addManualItem(item: _item('Basmati Rice', shelf: 300));
        await repo.addManualItem(item: _item('Sugar', staple: true));
        final sugar = (await repo.watchInventory().first).firstWhere(
          (i) => i.product.name == 'Sugar',
        );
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
    expect(find.byType(AllGoodCheck), findsOneWidget);
    expect(container.read(useSoonCountProvider), 0);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('Toned Milk'), findsOneWidget);
    expect(container.read(useSoonCountProvider), 1);

    await tester.tap(find.text('Shop →'));
    await settle(tester);
    expect(find.text('Sugar'), findsOneWidget);
    expect(find.textContaining('Find all on Blinkit (1)'), findsOneWidget);
  });

  testWidgets('Pantry: search, category filter and item menu', (tester) async {
    await pump(
      tester,
      const MaterialApp(home: HomeScreen()),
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

  testWidgets('Pantry rows fade in when the tab is first opened, not again', (
    tester,
  ) async {
    await pump(
      tester,
      const MaterialApp(home: HomeScreen()),
      seed: (repo) async {
        await repo.addManualItem(item: _item('Toned Milk', shelf: 5));
        await repo.addManualItem(item: _item('Paneer', shelf: 3));
      },
    );
    await settle(tester);

    double rowOpacity() => tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.descendant(
                  of: find.byType(PantryTab, skipOffstage: false),
                  matching: find.byType(StaggeredEntry, skipOffstage: false),
                ),
                matching: find.byType(Opacity, skipOffstage: false),
              )
              .first,
        )
        .opacity;

    // Built while hidden in the IndexedStack, but not yet played.
    expect(rowOpacity(), 0);

    await tester.tap(find.text('Pantry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(rowOpacity(), allOf(greaterThan(0), lessThan(1)));
    await settle(tester);
    expect(rowOpacity(), 1);

    // Back to Today and to Pantry again: no replay.
    await tester.tap(find.text('Today'));
    await settle(tester);
    await tester.tap(find.text('Pantry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(rowOpacity(), 1);
  });

  testWidgets('Today: the month card expands into Stats and closes back', (
    tester,
  ) async {
    await pump(
      tester,
      const MaterialApp(home: HomeScreen()),
      seed: (repo) => repo.addManualItem(item: _item('Toned Milk', shelf: 5)),
    );
    await settle(tester);
    await tester.scrollUntilVisible(
      _monthCard,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);

    final container = tester.widget<OpenContainer>(_monthCard);
    expect(container.transitionDuration, const Duration(milliseconds: 300));
    expect(container.closedShadows, isNotEmpty);

    await tester.ensureVisible(find.text('Spent'));
    await tester.tap(find.text('Spent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Mid-flight, the Stats screen is already being drawn in the container.
    expect(find.byType(StatsScreen), findsOneWidget);
    await settle(tester);
    expect(find.text('Monthly stats'), findsOneWidget);

    await tester.pageBack();
    await settle(tester);
    expect(find.byType(StatsScreen), findsNothing);
    expect(find.text('Spent'), findsOneWidget);
  });

  testWidgets('Today: no container motion with reduced motion', (tester) async {
    await pump(
      tester,
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const HomeScreen(),
      ),
    );
    await settle(tester);
    await tester.scrollUntilVisible(
      _monthCard,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<OpenContainer>(_monthCard).transitionDuration,
      Duration.zero,
    );
  });
}
