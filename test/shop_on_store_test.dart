import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/data/pantry_repository.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/reorder/reorder_screen.dart';
import 'package:testapp/features/reorder/shop_on_store.dart';
import 'package:testapp/services/pdf_text_extractor.dart';
import 'package:testapp/services/reminder_service.dart';
import 'package:testapp/services/shopping_list_pdf.dart';
import 'package:testapp/services/store_launcher.dart';

class _FakeReminderService extends ReminderService {
  _FakeReminderService(super.repository);

  @override
  Future<void> rescheduleAll() async {}
}

class _FixedToday extends TodayNotifier {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}

void main() {
  test('store search links', () {
    expect(
      GroceryStore.blinkit.searchUri('Amul Taaza Milk').toString(),
      'https://blinkit.com/s/?q=Amul+Taaza+Milk',
    );
    expect(
      GroceryStore.instamart.searchUri('Curd & Paneer').toString(),
      'https://www.swiggy.com/instamart/search?custom_back=true&query=Curd+%26+Paneer',
    );
    expect(GroceryStore.instamart.packages.first, 'in.swiggy.android.instamart');
  });

  group('Re-order screen', () {
    late AppDatabase db;
    final calls = <Map<String, Object?>>[];
    final shareCalls = <Map<String, Object?>>[];
    var channelResult = 'search';
    var shareResult = 'app';
    late Directory shareDir;

    setUp(() {
      calls.clear();
      shareCalls.clear();
      channelResult = 'search';
      shareResult = 'app';
      shareDir = Directory.systemTemp.createTempSync('pantry_share');
      addTearDown(() => shareDir.deleteSync(recursive: true));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('pantry/store'),
              (call) async {
        final args = Map<String, Object?>.from(call.arguments as Map);
        if (call.method == 'shareFile') {
          shareCalls.add(args);
          return shareResult;
        }
        calls.add(args);
        return channelResult;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
    });

    Future<void> pump(WidgetTester tester, {bool enabled = true}) async {
      tester.view.physicalSize = const Size(360 * 3, 760 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() async {
        final repo = PantryRepository(db);
        await repo.updateSettings(shopEnabled: enabled);
        await repo.addManualItem(
          item: const OrderDraftItem(
            name: 'Amul Taaza Toned Milk (Pouch)',
            category: 'dairy',
            shelfLifeDays: 2,
            storage: 'fridge',
            isStaple: true,
            packSize: 1,
            unit: 'l',
          ),
        );
        final p = (await db.select(db.products).get()).single;
        await repo.closeAllActiveBatches(p.id, 'used');
      });
      final container = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        todayProvider.overrideWith(_FixedToday.new),
        shareDirProvider.overrideWithValue(Future.value(shareDir)),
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
        child: const MaterialApp(home: ReorderScreen()),
      ));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    Checkbox checkbox(WidgetTester tester) =>
        tester.widget<Checkbox>(find.byType(Checkbox));

    testWidgets('store button searches the cleaned name and ticks the item',
        (tester) async {
      await pump(tester);
      expect(find.text('Shop on'), findsOneWidget);
      expect(checkbox(tester).value, isFalse);

      await tester.tap(find.widgetWithText(FilledButton, 'Blinkit'));
      await tester.pumpAndSettle();
      expect(calls.single['packages'], ['com.grofers.customerapp']);
      expect(calls.single['url'],
          'https://blinkit.com/s/?q=Amul+Taaza+Toned+Milk');
      expect(checkbox(tester).value, isTrue);
    });

    testWidgets('switching to Instamart; app-home fallback shows a hint',
        (tester) async {
      await pump(tester);
      await tester.tap(find.text('Instamart').first);
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.widgetWithText(FilledButton, 'Instamart'), findsOneWidget);

      channelResult = 'app';
      await tester.tap(find.widgetWithText(FilledButton, 'Instamart'));
      await tester.pumpAndSettle();
      expect(calls.single['packages'],
          ['in.swiggy.android.instamart', 'in.swiggy.android']);
      expect(find.textContaining('paste it in search'), findsOneWidget);

      // Instamart doesn't take list files: no "Find items" export.
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Find items on'), findsNothing);
      expect(find.text('Copy text'), findsOneWidget);

      final saved = await tester
          .runAsync(() => db.select(db.appSettings).getSingle());
      expect(saved!.shopStore, 'instamart');
    });

    testWidgets('nothing opened: item stays unticked', (tester) async {
      await pump(tester);
      channelResult = 'none';
      await tester.tap(find.widgetWithText(FilledButton, 'Blinkit'));
      await tester.pumpAndSettle();
      expect(checkbox(tester).value, isFalse);
      expect(find.textContaining("Couldn't open Blinkit"), findsOneWidget);
    });

    testWidgets('Export > Find items sends a PDF of unticked names to Blinkit',
        (tester) async {
      await pump(tester);
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find items on Blinkit'));
      // Real file IO: let it run between frames.
      for (var i = 0; i < 20 && shareCalls.isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(shareCalls, hasLength(1));
      expect(shareCalls.single['packages'], ['com.grofers.customerapp']);
      expect(shareCalls.single['mimeType'], 'application/pdf');
      final path = shareCalls.single['path'] as String;
      expect(path, startsWith(shareDir.path));
      expect(File(path).existsSync(), isTrue);
      expect(find.byType(SnackBar), findsNothing);
      // Ticks untouched (nothing bought yet).
      expect(checkbox(tester).value, isFalse);
    });

    testWidgets('Find items falls back to the share sheet with a hint',
        (tester) async {
      await pump(tester);
      shareResult = 'chooser';
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find items on Blinkit'));
      // Real file IO: let it run between frames.
      for (var i = 0; i < 20 && shareCalls.isEmpty; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining("didn't take the file"), findsOneWidget);
    });

    testWidgets('switched off in Settings: original Re-order screen',
        (tester) async {
      await pump(tester, enabled: false);
      expect(find.text('Shop on'), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Blinkit'), findsNothing);
      expect(find.textContaining('Tap an item to copy'), findsOneWidget);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Find items on'), findsNothing);
    });
  });

  test('list PDF holds one cleaned name per line and nothing else', () async {
    final bytes = await ShoppingListPdf.build(
      ['Amul Taaza Toned Milk', 'Green Chilli', 'Desi Tomato'],
    );
    final dir = Directory.systemTemp.createTempSync('pantry_pdf');
    addTearDown(() => dir.deleteSync(recursive: true));
    final f = File('${dir.path}/list.pdf')..writeAsBytesSync(bytes);
    final text = await PdfrxTextExtractor(useFlutterInit: false)
        .extractText(f.readAsBytesSync());
    final lines = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    expect(lines, ['Amul Taaza Toned Milk', 'Green Chilli', 'Desi Tomato']);
  });

  test('v3 to v4 migration adds shop settings with defaults', () async {
    final executor = NativeDatabase.memory(setup: (raw) {
      raw.execute('''
        CREATE TABLE app_settings (id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY,
          notifications_enabled INTEGER NOT NULL DEFAULT 1,
          reminder_hour INTEGER NOT NULL DEFAULT 9,
          reminder_minute INTEGER NOT NULL DEFAULT 0);
        INSERT INTO app_settings (id, reminder_hour) VALUES (1, 7);
      ''');
      raw.execute('PRAGMA user_version = 3;');
    });
    final db = AppDatabase.forTesting(executor);
    addTearDown(db.close);
    final s = await PantryRepository(db).getSettings();
    expect(s.reminderHour, 7);
    expect(s.shopEnabled, isTrue);
    expect(s.shopStore, 'blinkit');
  });
}
