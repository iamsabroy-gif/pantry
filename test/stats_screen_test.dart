import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/domain/monthly_stats.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/stats/stats_screen.dart';

void main() {
  testWidgets('StatsScreen renders a month at phone width', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final report = MonthlyStats.compute(
      month: now,
      products: const [
        StatsProduct(
          id: 'm',
          name: 'Amul Taaza Homogenised Toned Milk 1 L',
          category: 'dairy',
          defaultUnit: 'l',
        ),
        StatsProduct(
          id: 'r',
          name: 'Rice',
          category: 'staples',
          defaultUnit: 'kg',
        ),
      ],
      batches: [
        StatsBatch(
          productId: 'm',
          quantity: 2,
          remaining: 0,
          unit: 'l',
          pricePaise: 13800,
          purchasedAt: now,
          isActive: false,
        ),
        StatsBatch(
          productId: 'r',
          quantity: 5,
          remaining: 4,
          unit: 'kg',
          pricePaise: 45000,
          purchasedAt: now,
          isActive: true,
        ),
      ],
      events: [
        StatsEvent(
          productId: 'm',
          kind: 'used',
          amount: 1500,
          unit: 'ml',
          valuePaise: 10350,
          occurredAt: now,
        ),
        StatsEvent(
          productId: 'm',
          kind: 'wasted',
          amount: 0.5,
          unit: 'l',
          valuePaise: 3450,
          occurredAt: now,
        ),
        StatsEvent(
          productId: 'r',
          kind: 'used',
          amount: 1,
          unit: 'kg',
          valuePaise: 9000,
          occurredAt: now,
        ),
      ],
      orders: [StatsOrder(orderedAt: now, totalPaise: 61000)],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          monthlyReportProvider.overrideWith(
            (ref, month) => Stream.value(report),
          ),
        ],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Spent on items'), findsOneWidget);
    expect(find.text('₹588'), findsOneWidget);
    expect(find.text('Spending by category'), findsOneWidget);
    expect(find.textContaining('Wasted 1'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('In use 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('In use 1'));
    await tester.pumpAndSettle();
    expect(find.text('Rice'), findsOneWidget);
    expect(find.textContaining('Amul'), findsNothing);
  });
}
