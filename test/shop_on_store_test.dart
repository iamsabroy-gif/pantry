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
      GroceryStore.bigbasket.searchUri('Amul Taaza Milk').toString(),
      'https://www.bigbasket.com/ps/?q=Amul+Taaza+Milk',
    );
  });

  test('BigBasket list text: one product per line, no commas inside', () {
    expect(
      pastedListText([
        'Amul Taaza Homogenised Toned Milk',
        'Mint - Cleaned, without roots 100 g',
        '  ',
        'Desi Tomato',
      ]),
      'Amul Taaza Homogenised Toned Milk\n'
      'Mint - Cleaned without roots 100 g\n'
      'Desi Tomato',
    );
  });

  group('Re-order screen', () {
    late AppDatabase db;
    final calls = <Map<String, Object?>>[];
    final shareCalls = <Map<String, Object?>>[];
    var channelResult = 'search';
    var shareResult = 'app';
    String? clipboard;
    late Directory shareDir;

    setUp(() {
      calls.clear();
      shareCalls.clear();
      clipboard = null;
      channelResult = 'search';
      shareResult = 'app';
      shareDir = Directory.systemTemp.createTempSync('pantry_share');
      addTearDown(() => shareDir.deleteSync(recursive: true));
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('pantry/store'), (
            call,
          ) async {
            final args = Map<String, Object?>.from(call.arguments as Map);
            if (call.method == 'shareFile') {
              shareCalls.add(args);
              return shareResult;
            }
            calls.add(args);
            return channelResult;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboard = (call.arguments as Map)['text'] as String?;
            }
            return null;
          });
    });

    Future<void> pump(
      WidgetTester tester, {
      bool enabled = true,
      bool compact = false,
    }) async {
      tester.view.physicalSize = Size((compact ? 480 : 360) * 3, 760 * 3);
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
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          todayProvider.overrideWith(_FixedToday.new),
          shareDirProvider.overrideWithValue(Future.value(shareDir)),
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
          child: MaterialApp(home: ReorderScreen(compact: compact)),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    Checkbox checkbox(WidgetTester tester) =>
        tester.widget<Checkbox>(find.byType(Checkbox));

    testWidgets('store button searches the cleaned name and ticks the item', (
      tester,
    ) async {
      await pump(tester);
      expect(checkbox(tester).value, isFalse);

      await tester.tap(find.widgetWithText(FilledButton, 'Blinkit'));
      await tester.pumpAndSettle();
      expect(calls.single['packages'], ['com.grofers.customerapp']);
      expect(
        calls.single['url'],
        'https://blinkit.com/s/?q=Amul+Taaza+Toned+Milk',
      );
      expect(checkbox(tester).value, isTrue);
    });

    testWidgets('app-home fallback shows a paste hint', (tester) async {
      await pump(tester);
      channelResult = 'app';
      await tester.tap(find.widgetWithText(FilledButton, 'Blinkit'));
      await tester.pumpAndSettle();
      expect(find.textContaining('paste it in search'), findsOneWidget);
    });

    testWidgets('store picker: Blinkit by default, BigBasket saved', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Shop on'), findsOneWidget);
      expect(find.text('Instamart'), findsNothing);
      expect(find.textContaining('Tap Blinkit on an item'), findsOneWidget);

      await tester.tap(find.text('BigBasket'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Tap BigBasket on an item'), findsOneWidget);
      final settings = await tester.runAsync(
        () => db.select(db.appSettings).getSingle(),
      );
      expect(settings!.shopStore, 'bigbasket');
    });

    Future<void> pickBigBasket(WidgetTester tester) async {
      await tester.tap(find.text('BigBasket'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('BigBasket item button opens BigBasket search and ticks', (
      tester,
    ) async {
      await pump(tester);
      await pickBigBasket(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'BigBasket'));
      await tester.pumpAndSettle();
      expect(calls.single['packages'], [
        'com.bigbasket.mobileapp',
        'com.bigbasket.bbinstant',
      ]);
      expect(
        calls.single['url'],
        'https://www.bigbasket.com/ps/?q=Amul+Taaza+Toned+Milk',
      );
      expect(checkbox(tester).value, isTrue);
    });

    testWidgets('Find items on BigBasket copies the list and opens the app', (
      tester,
    ) async {
      await pump(tester);
      await pickBigBasket(tester);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(
        find.text('Copies the list to paste in Shopping List'),
        findsOneWidget,
      );
      await tester.tap(find.text('Find items on BigBasket'));
      await tester.pumpAndSettle();

      expect(clipboard, 'Amul Taaza Toned Milk');
      expect(find.text('List copied for BigBasket'), findsOneWidget);
      expect(
        find.textContaining('open Shopping List and paste'),
        findsOneWidget,
      );
      expect(calls, isEmpty);

      await tester.tap(find.text('Open BigBasket'));
      await tester.pumpAndSettle();
      expect(shareCalls, isEmpty); // no PDF for BigBasket
      expect(calls.single['url'], 'https://www.bigbasket.com/');
      expect(calls.single['packages'], [
        'com.bigbasket.mobileapp',
        'com.bigbasket.bbinstant',
      ]);
      expect(find.byType(SnackBar), findsNothing);
      expect(checkbox(tester).value, isFalse); // nothing bought yet
    });

    testWidgets('BigBasket not installed: website opens, list still copied', (
      tester,
    ) async {
      await pump(tester);
      await pickBigBasket(tester);
      channelResult = 'web';

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find items on BigBasket'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open BigBasket'));
      await tester.pumpAndSettle();
      expect(find.textContaining('BigBasket app not found'), findsOneWidget);
    });

    PopupMenuItem<Object?> photoItem(WidgetTester tester) =>
        tester.widget<PopupMenuItem<Object?>>(
          find.ancestor(
            of: find.text('Export as photo (.png)'),
            matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
          ),
        );

    testWidgets('photo export: enabled for Blinkit, disabled for BigBasket', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(photoItem(tester).enabled, isTrue);
      expect(find.textContaining('Not used by'), findsNothing);
      await tester.tapAt(const Offset(10, 700)); // close the menu
      await tester.pumpAndSettle();

      await pickBigBasket(tester);
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(photoItem(tester).enabled, isFalse);
      expect(find.textContaining('Not used by BigBasket'), findsOneWidget);
      // Text and copy stay available.
      expect(find.text('Export as text file (.txt)'), findsOneWidget);
      await tester.tap(find.text('Export as photo (.png)'));
      await tester.pumpAndSettle();
      expect(shareCalls, isEmpty);
    });

    testWidgets('Shop tab: Photo link disabled for BigBasket only', (
      tester,
    ) async {
      TextButton photo() => tester.widget<TextButton>(
        find.ancestor(
          of: find.text('Photo'),
          matching: find.byWidgetPredicate((w) => w is TextButton),
        ),
      );
      await pump(tester, compact: true);
      expect(photo().onPressed, isNotNull);

      await pickBigBasket(tester);
      expect(photo().onPressed, isNull);
      expect(
        find.byTooltip(
          'Not used by BigBasket: it takes the list as pasted text',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextButton>(
              find.ancestor(
                of: find.text('Text'),
                matching: find.byWidgetPredicate((w) => w is TextButton),
              ),
            )
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('switched off: photo export stays enabled', (tester) async {
      await pump(tester, enabled: false);
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(photoItem(tester).enabled, isTrue);
    });

    testWidgets('nothing opened: item stays unticked', (tester) async {
      await pump(tester);
      channelResult = 'none';
      await tester.tap(find.widgetWithText(FilledButton, 'Blinkit'));
      await tester.pumpAndSettle();
      expect(checkbox(tester).value, isFalse);
      expect(find.textContaining("Couldn't open Blinkit"), findsOneWidget);
    });

    testWidgets(
      'Export > Find items sends a PDF of unticked names to Blinkit',
      (tester) async {
        await pump(tester);
        await tester.tap(find.text('Export'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Find items on Blinkit'));
        // Real file IO: let it run between frames.
        for (var i = 0; i < 20 && shareCalls.isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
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
      },
    );

    testWidgets('Find items falls back to the share sheet with a hint', (
      tester,
    ) async {
      await pump(tester);
      shareResult = 'chooser';
      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find items on Blinkit'));
      // Real file IO: let it run between frames.
      for (var i = 0; i < 20 && shareCalls.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(find.textContaining("didn't take the file"), findsOneWidget);
    });

    testWidgets('switched off in Settings: original Re-order screen', (
      tester,
    ) async {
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
    final bytes = await ShoppingListPdf.build([
      'Amul Taaza Toned Milk',
      'Green Chilli',
      'Desi Tomato',
    ]);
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
    final executor = NativeDatabase.memory(
      setup: (raw) {
        raw.execute('''
        CREATE TABLE app_settings (id INTEGER NOT NULL DEFAULT 1 PRIMARY KEY,
          notifications_enabled INTEGER NOT NULL DEFAULT 1,
          reminder_hour INTEGER NOT NULL DEFAULT 9,
          reminder_minute INTEGER NOT NULL DEFAULT 0);
        INSERT INTO app_settings (id, reminder_hour) VALUES (1, 7);
      ''');
        raw.execute('PRAGMA user_version = 3;');
      },
    );
    final db = AppDatabase.forTesting(executor);
    addTearDown(db.close);
    final s = await PantryRepository(db).getSettings();
    expect(s.reminderHour, 7);
    expect(s.shopEnabled, isTrue);
  });
}
