import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/domain/catalog.dart';
import 'package:testapp/features/import/review_screen.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/services/reminder_service.dart';

class _FakeReminderService extends ReminderService {
  _FakeReminderService(super.repository);

  @override
  Future<void> rescheduleAll() async {}
}

void main() {
  testWidgets(
    'ReviewScreen parses invoice fixture, remembers pack-size edit, saves, and detects duplicate',
    (tester) async {
      final invoiceText = File('test/fixtures/blinkit_invoice_4147929743.txt')
          .readAsStringSync();
      final catalogJson = File('assets/catalog.json').readAsStringSync();
      final catalog = PantryCatalog.fromJsonString(catalogJson);
      final db = AppDatabase.forTesting(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            catalogProvider.overrideWith((_) async => catalog),
            reminderServiceProvider.overrideWith(
              (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ReviewScreen(extractedText: invoiceText),
                        ),
                      );
                    },
                    child: const Text('Open Review'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Review'));
      await tester.pumpAndSettle();

      expect(find.text('Order #4147929743'), findsOneWidget);
      expect(find.text('16 units'), findsOneWidget);
      expect(find.text('₹925'), findsOneWidget);
      expect(find.text('Nov 26, 2026'), findsOneWidget);
      expect(find.text('New Chandramukhi Potato'), findsOneWidget);

      // Edit first item's pack size and verify "Remember for ..." appears
      final packField = find.widgetWithText(TextField, '1').first;
      await tester.enterText(packField, '2');
      await tester.pump();
      expect(find.text('Remember for New Chandramukhi Potato'), findsOneWidget);

      // Save
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('Saved 15 items to Pantry.'), findsOneWidget);
      expect(find.text('Open Review'), findsOneWidget);

      // Re-open the same invoice -> duplicate banner with Open order / Cancel
      await tester.tap(find.text('Open Review'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Already imported on'), findsOneWidget);
      expect(find.text('Open order'), findsOneWidget);

      await db.close();
    },
  );

  testWidgets(
    'ReviewScreen shows self-check banner when invoice units mismatch',
    (tester) async {
      var invoiceText = File('test/fixtures/blinkit_invoice_4147929743.txt')
          .readAsStringSync();
      invoiceText = invoiceText.replaceFirst('(HSN-07011000)', '');

      final catalogJson = File('assets/catalog.json').readAsStringSync();
      final catalog = PantryCatalog.fromJsonString(catalogJson);
      final db = AppDatabase.forTesting(NativeDatabase.memory());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            catalogProvider.overrideWith((_) async => catalog),
            reminderServiceProvider.overrideWith(
              (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
            ),
          ],
          child: MaterialApp(home: ReviewScreen(extractedText: invoiceText)),
        ),
      );

      await tester.pumpAndSettle();

      expect(
        find.text(
          'Invoice C373351T27088138: read 14 of 15 units. Add the rest manually.',
        ),
        findsOneWidget,
      );

      await db.close();
    },
  );

  testWidgets('ReviewScreen shows the store for Zepto and Instamart invoices', (
    tester,
  ) async {
    final catalog = PantryCatalog.fromJsonString(
      File('assets/catalog.json').readAsStringSync(),
    );
    for (final (file, store, order, total) in [
      (
        'zepto_invoice_9A25AKSPC62713',
        'Zepto',
        'Order #9A25AKSPC62713',
        '₹4238.26',
      ),
      (
        'instamart_invoice_248464074982005',
        'Instamart',
        'Order #248464074982005',
        '₹153.62',
      ),
    ]) {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            databaseProvider.overrideWithValue(db),
            catalogProvider.overrideWith((_) async => catalog),
            reminderServiceProvider.overrideWith(
              (ref) => _FakeReminderService(ref.watch(repositoryProvider)),
            ),
          ],
          child: MaterialApp(
            home: ReviewScreen(
              extractedText: File('test/fixtures/$file.txt').readAsStringSync(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(store), findsOneWidget);
      expect(find.text(order), findsOneWidget);
      expect(find.text(total), findsOneWidget);
      expect(find.textContaining('Add the rest manually'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    }
  });
}
