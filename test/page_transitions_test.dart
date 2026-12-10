import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/features/page_transitions.dart';

Widget _app({TargetPlatform? platform, bool disableAnimations = false}) =>
    MaterialApp(
      theme: ThemeData(
        platform: platform,
        pageTransitionsTheme: appPageTransitions(fillColor: Colors.white),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Second')),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );

Future<void> _openAndPauseMidway(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('Android: screens slide on a shared horizontal axis', (
    tester,
  ) async {
    await tester.pumpWidget(_app(platform: TargetPlatform.android));
    await _openAndPauseMidway(tester);

    final transition = tester.widget<SharedAxisTransition>(
      find
          .ancestor(
            of: find.text('Second'),
            matching: find.byType(SharedAxisTransition),
          )
          .first,
    );
    expect(transition.transitionType, SharedAxisTransitionType.horizontal);
    expect(transition.fillColor, Colors.white);

    await tester.pumpAndSettle();
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('Android with reduced motion: the screen appears at once', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(platform: TargetPlatform.android, disableAnimations: true),
    );
    await _openAndPauseMidway(tester);
    expect(find.byType(SharedAxisTransition), findsNothing);
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('iOS keeps the Cupertino slide', (tester) async {
    await tester.pumpWidget(_app(platform: TargetPlatform.iOS));
    await _openAndPauseMidway(tester);
    expect(find.byType(SharedAxisTransition), findsNothing);
    final theme = appPageTransitions(fillColor: Colors.white);
    expect(
      theme.builders[TargetPlatform.iOS].runtimeType.toString(),
      'CupertinoPageTransitionsBuilder',
    );
  });
}
