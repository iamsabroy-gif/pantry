import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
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
        StatsProduct(id: 'm', name: 'Amul Taaza Homogenised Toned Milk 1 L',
            category: 'dairy', defaultUnit: 'l'),
        StatsProduct(id: 'r', name: 'Rice', category: 'staples',
            defaultUnit: 'kg'),
      ],
      batches: [
        StatsBatch(productId: 'm', quantity: 2, remaining: 0, unit: 'l',
            pricePaise: 13800, purchasedAt: now, isActive: false),
        StatsBatch(productId: 'r', quantity: 5, remaining: 4, unit: 'kg',
            pricePaise: 45000, purchasedAt: now, isActive: true),
      ],
      events: [
        StatsEvent(productId: 'm', kind: 'used', amount: 1500, unit: 'ml',
            valuePaise: 10350, occurredAt: now),
        StatsEvent(productId: 'm', kind: 'wasted', amount: 0.5, unit: 'l',
            valuePaise: 3450, occurredAt: now),
        StatsEvent(productId: 'r', kind: 'used', amount: 1, unit: 'kg',
            valuePaise: 9000, occurredAt: now),
      ],
      orders: [StatsOrder(orderedAt: now, totalPaise: 61000)],
    );

    await tester.pumpWidget(ProviderScope(
      overrides: [
        monthlyReportProvider.overrideWith((ref, month) => Stream.value(report)),
      ],
      child: const MaterialApp(home: StatsScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Spent on items'), findsOneWidget);
    expect(find.text('₹588'), findsOneWidget);
    expect(find.text('Spending by category'), findsOneWidget);
    // The used vs wasted donut moves the filter chips below the fold.
    await tester.scrollUntilVisible(find.textContaining('Wasted 1'), 200);
    expect(find.textContaining('Wasted 1'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('In use 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('In use 1'));
    await tester.pumpAndSettle();
    expect(find.text('Rice'), findsOneWidget);
    expect(find.textContaining('Amul'), findsNothing);
  });

  MonthlyReport reportFor(DateTime month, {bool consumed = true}) =>
      MonthlyStats.compute(
        month: month,
        products: const [
          StatsProduct(id: 'm', name: 'Milk', category: 'dairy',
              defaultUnit: 'l'),
          StatsProduct(id: 'r', name: 'Rice', category: 'staples',
              defaultUnit: 'kg'),
        ],
        batches: [
          StatsBatch(productId: 'm', quantity: 2, remaining: 0, unit: 'l',
              pricePaise: 13800, purchasedAt: month, isActive: false),
          StatsBatch(productId: 'r', quantity: 5, remaining: 4, unit: 'kg',
              pricePaise: 45000, purchasedAt: month, isActive: true),
        ],
        events: consumed
            ? [
                StatsEvent(productId: 'm', kind: 'used', amount: 1.5,
                    unit: 'l', valuePaise: 10350, occurredAt: month),
                StatsEvent(productId: 'm', kind: 'wasted', amount: 0.5,
                    unit: 'l', valuePaise: 3450, occurredAt: month),
                StatsEvent(productId: 'r', kind: 'used', amount: 1,
                    unit: 'kg', valuePaise: 9000, occurredAt: month),
              ]
            : const [],
        orders: const [],
      );

  Future<void> pumpStats(
    WidgetTester tester,
    Stream<MonthlyReport> Function(DateTime month) reports, {
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        monthlyReportProvider.overrideWith((ref, month) => reports(month)),
      ],
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: const StatsScreen(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('used vs wasted donut shows values and a readable label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpStats(tester, (m) => Stream.value(reportFor(m)));

    expect(find.text('Used vs wasted'), findsOneWidget);
    expect(find.byType(PieChart), findsOneWidget);
    expect(find.text('₹193.50'), findsWidgets);
    expect(find.text('₹34.50'), findsWidgets);
    expect(find.text('15%'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Used ₹193.50, wasted ₹34.50, 15 percent wasted'),
      findsOneWidget,
    );
    // Category bars replace the old progress indicators.
    expect(find.byType(LinearProgressIndicator), findsNothing);
    handle.dispose();
  });

  testWidgets('no donut when nothing was used or wasted', (tester) async {
    await pumpStats(
      tester,
      (m) => Stream.value(reportFor(m, consumed: false)),
    );
    expect(find.text('Spending by category'), findsOneWidget);
    expect(find.byType(PieChart), findsNothing);
  });

  testWidgets('charts animate in 300 ms, or at once with reduced motion', (
    tester,
  ) async {
    await pumpStats(tester, (m) => Stream.value(reportFor(m)));
    var pie = tester.widget<PieChart>(find.byType(PieChart));
    expect(pie.duration, const Duration(milliseconds: 300));

    await pumpStats(
      tester,
      (m) => Stream.value(reportFor(m)),
      disableAnimations: true,
    );
    pie = tester.widget<PieChart>(find.byType(PieChart));
    expect(pie.duration, Duration.zero);
  });

  testWidgets('changing month keeps the charts on screen while loading', (
    tester,
  ) async {
    final current = MonthlyStats.monthStart(DateTime.now());
    final pending = StreamController<MonthlyReport>();
    addTearDown(pending.close);
    await pumpStats(
      tester,
      (m) => m == current ? Stream.value(reportFor(m)) : pending.stream,
    );
    expect(find.byType(PieChart), findsOneWidget);

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(PieChart), findsOneWidget);

    // The new month arrives with nothing consumed: the donut goes away.
    pending.add(reportFor(DateTime(current.year, current.month - 1),
        consumed: false));
    await tester.pumpAndSettle();
    expect(find.byType(PieChart), findsNothing);
    expect(find.text('Spending by category'), findsOneWidget);
  });
}
