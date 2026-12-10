import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/domain/monthly_stats.dart';
import 'package:testapp/features/empty_art.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/stats/stats_screen.dart';

Widget _host(Widget child, {bool disableAnimations = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  for (final (name, art) in [
    ('AllGoodCheck', const AllGoodCheck(color: Colors.green)),
    ('EmptyMonthArt', const EmptyMonthArt(color: Colors.grey)),
  ]) {
    testWidgets('$name draws once in 400 ms and stops', (tester) async {
      await tester.pumpWidget(_host(art));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 220));
      expect(tester.hasRunningAnimations, isFalse);

      // Rebuilding does not replay it.
      await tester.pumpWidget(_host(art));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('$name is complete at once with reduced motion', (
      tester,
    ) async {
      await tester.pumpWidget(_host(art, disableAnimations: true));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('$name is hidden from screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(art));
      expect(
        find.descendant(
          of: find.byWidget(art),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  }

  testWidgets('a month with no data shows the empty calendar', (tester) async {
    final now = DateTime.now();
    final empty = MonthlyStats.compute(
      month: now,
      products: const [],
      batches: const [],
      events: const [],
      orders: const [],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          monthlyReportProvider.overrideWith((ref, m) => Stream.value(empty)),
        ],
        child: const MaterialApp(home: StatsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(EmptyMonthArt), findsOneWidget);
    expect(find.text('Nothing bought or used this month.'), findsOneWidget);
  });
}
