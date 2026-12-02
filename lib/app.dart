import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'domain/status_rules.dart';
import 'features/auth/sign_in_screen.dart';
import 'features/import/review_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/providers.dart';
import 'features/reorder/reorder_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/stats/stats_screen.dart';
import 'services/shared_pdf_receiver.dart';

class PantryApp extends ConsumerStatefulWidget {
  const PantryApp({super.key});

  @override
  ConsumerState<PantryApp> createState() => _PantryAppState();
}

class _PantryAppState extends ConsumerState<PantryApp> {
  int _selectedIndex = 0;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      await ref.read(reminderServiceProvider).rescheduleAll();
    });
    // After the first frame, so the navigator exists for a cold-start share.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SharedPdfReceiver.listen(
        onPdf: _openSharedPdf,
        onError: () => _messengerKey.currentState?.showSnackBar(
          const SnackBar(content: Text("Couldn't read the shared PDF.")),
        ),
      );
    });
  }

  // shortcut: with sign-in enabled, a share while signed out opens review over
  // the sign-in screen; hold it until sign-in if auth is switched back on.
  void _openSharedPdf(Uint8List bytes) {
    setState(() => _selectedIndex = 0);
    _navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => ReviewScreen(pdfBytes: bytes)),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF1B7A5A),
      brightness: brightness,
    );
    final isLight = brightness == Brightness.light;

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: isLight
          ? const Color(0xFFF6F8F7)
          : scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: isLight ? const Color(0xFFF6F8F7) : scheme.surface,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isLight ? Colors.white : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerHigh,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const pages = [
      InventoryScreen(),
      ReorderScreen(),
      OrdersScreen(),
      StatsScreen(),
      SettingsScreen(),
    ];

    final inventoryAsync = ref.watch(inventoryProvider);
    final reorderAsync = ref.watch(reorderProvider);

    final useSoonCount = inventoryAsync.maybeWhen(
      data: (items) {
        final now = DateTime.now();
        return items.where((i) {
          if (!i.hasActive) return false;
          final s = i.status(now: now);
          return s == ExpiryStatus.expired || s == ExpiryStatus.useSoon;
        }).length;
      },
      orElse: () => 0,
    );

    final reorderCount = reorderAsync.maybeWhen(
      data: (items) => items.length,
      orElse: () => 0,
    );

    if (authEnabled) {
      // Signing out returns to the Inventory tab after the next sign-in.
      ref.listen(authProvider, (_, next) {
        if (next.value == null && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      });
    }

    return MaterialApp(
      title: 'Pantry',
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: !authEnabled
          ? _home(pages, useSoonCount, reorderCount)
          : ref
                .watch(authProvider)
                .when(
                  loading: () => const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  ),
                  // Unreadable stored session: treat as signed out.
                  error: (_, _) => const SignInScreen(),
                  data: (session) => session == null
                      ? const SignInScreen()
                      : _home(pages, useSoonCount, reorderCount),
                ),
    );
  }

  Widget _home(List<Widget> pages, int useSoonCount, int reorderCount) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
        },
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: useSoonCount > 0,
              label: Text('$useSoonCount'),
              child: const Icon(Icons.kitchen_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: useSoonCount > 0,
              label: Text('$useSoonCount'),
              child: const Icon(Icons.kitchen),
            ),
            label: 'Inventory',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: reorderCount > 0,
              label: Text('$reorderCount'),
              child: const Icon(Icons.shopping_cart_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: reorderCount > 0,
              label: Text('$reorderCount'),
              child: const Icon(Icons.shopping_cart),
            ),
            label: 'Re-order',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Orders',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Stats',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
