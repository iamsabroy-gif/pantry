import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/features/staggered_entry.dart';

double _opacityOf(WidgetTester tester, String text) => tester
    .widget<Opacity>(
      find
          .ancestor(
            of: find.text(text, skipOffstage: false),
            matching: find.byType(Opacity),
          )
          .first,
    )
    .opacity;

Widget _list(
  List<String> items, {
  bool disableAnimations = false,
  bool visible = true,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: TickerMode(
      enabled: visible,
      child: Scaffold(
        body: EntryGate(
          child: ListView(
            children: [
              for (final (i, s) in items.indexed)
                StaggeredEntry(index: i, child: Text(s)),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('items fade in one after the other on first show', (
    tester,
  ) async {
    await tester.pumpWidget(_list(['a', 'b', 'c', 'd', 'e']));
    expect(_opacityOf(tester, 'a'), 0);

    await tester.pump(const Duration(milliseconds: 100));
    // 'a' starts at once; 'd' waits 120 ms.
    expect(_opacityOf(tester, 'a'), greaterThan(0));
    expect(_opacityOf(tester, 'd'), 0);
    // Rows past the fourth share the 120 ms maximum delay.
    expect(_opacityOf(tester, 'e'), _opacityOf(tester, 'd'));

    // The longest entry is 370 ms: everything is visible by then.
    await tester.pump(const Duration(milliseconds: 270));
    for (final s in ['a', 'b', 'c', 'd', 'e']) {
      expect(_opacityOf(tester, s), 1, reason: s);
    }
    // The controllers stop on the next frame and never repeat.
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('items added after the first show appear at once', (
    tester,
  ) async {
    await tester.pumpWidget(_list(['a']));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_list(['a', 'b']));
    expect(_opacityOf(tester, 'b'), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('no animation when the platform asks for reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(_list(['a', 'b'], disableAnimations: true));
    expect(_opacityOf(tester, 'a'), 1);
    expect(_opacityOf(tester, 'b'), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a hidden list waits and animates when first shown', (
    tester,
  ) async {
    await tester.pumpWidget(_list(['a'], visible: false));
    await tester.pump(const Duration(seconds: 1));
    expect(_opacityOf(tester, 'a'), 0);

    await tester.pumpWidget(_list(['a']));
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacityOf(tester, 'a'), allOf(greaterThan(0), lessThan(1)));
    await tester.pumpAndSettle();
    expect(_opacityOf(tester, 'a'), 1);
  });

  testWidgets('without an EntryGate, items do not animate', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: StaggeredEntry(index: 0, child: Text('a'))),
    );
    expect(_opacityOf(tester, 'a'), 1);
  });
}
