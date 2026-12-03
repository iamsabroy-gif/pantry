import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:testapp/data/database.dart';
import 'package:testapp/features/providers.dart';
import 'package:testapp/features/reorder/shop_on_store.dart';
import 'package:testapp/services/store_launcher.dart';

class _Launcher extends StoreLauncher {
  _Launcher(this.saves);

  final int saves;
  List<String>? savedPaths;
  GroceryStore? opened;

  @override
  Future<int> saveImages(List<String> paths) async {
    savedPaths = paths;
    return saves;
  }

  @override
  Future<StoreOpenResult> openHome(GroceryStore store) async {
    opened = store;
    return StoreOpenResult.app;
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<(_Launcher, Future<bool> Function())> pump(
    WidgetTester tester,
    int saves,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final launcher = _Launcher(saves);
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        storeLauncherProvider.overrideWithValue(launcher),
        selectedStoreProvider.overrideWithValue(GroceryStore.bigbasket),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    late BuildContext ctx;
    late WidgetRef wref;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) {
              ctx = context;
              wref = ref;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    return (launcher, () => photoToStore(ctx, wref, ['/a.png', '/b.png']));
  }

  testWidgets('BigBasket: photos saved to the gallery, then the app opens', (
    tester,
  ) async {
    final (launcher, run) = await pump(tester, 2);
    final done = run();
    await tester.pumpAndSettle();
    expect(launcher.savedPaths, ['/a.png', '/b.png']);
    expect(find.text('Saved to your gallery'), findsOneWidget);
    expect(
      find.textContaining('2 list photos are in Pictures'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open BigBasket'));
    await tester.pumpAndSettle();
    expect(await done, isTrue);
    expect(launcher.opened, GroceryStore.bigbasket);
  });

  testWidgets('not saved (old Android): falls back to sharing', (tester) async {
    final (launcher, run) = await pump(tester, 0);
    final done = run();
    await tester.pumpAndSettle();
    expect(await done, isFalse);
    expect(find.text('Saved to your gallery'), findsNothing);
    expect(launcher.opened, isNull);
  });
}
