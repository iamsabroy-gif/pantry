import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/sign_in_screen.dart';
import 'features/family/family_controller.dart';
import 'features/import/review_screen.dart';
import 'features/home/home_screen.dart';
import 'features/providers.dart';
import 'services/shared_pdf_receiver.dart';

class PantryApp extends ConsumerStatefulWidget {
  const PantryApp({super.key});

  @override
  ConsumerState<PantryApp> createState() => _PantryAppState();
}

class _PantryAppState extends ConsumerState<PantryApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      final reminders = ref.read(reminderServiceProvider);
      await reminders.rescheduleAll();
      await reminders.ensurePermission();
      ref.invalidate(notificationsAllowedProvider);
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
      // The user may have changed notification access in Android settings.
      ref.invalidate(notificationsAllowedProvider);
      ref.read(familyProvider.notifier).syncNow(quiet: true); // family sharing
    }
  }

  // shortcut: with sign-in enabled, a share while signed out opens review over
  // the sign-in screen; hold it until sign-in if auth is switched back on.
  void _openSharedPdf(Uint8List bytes) {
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
    // Keeps family sharing alive, so it syncs in the background while open.
    ref.listen(familyProvider, (_, _) {});
    return MaterialApp(
      title: 'Pantry',
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: switch (ref.watch(requireSignInProvider)) {
        null => const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
        false => const HomeScreen(),
        true =>
          ref
              .watch(authProvider)
              .when(
                loading: () => const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
                // Unreadable stored session: treat as signed out.
                error: (_, _) => const SignInScreen(),
                data: (session) =>
                    session == null ? const SignInScreen() : const HomeScreen(),
              ),
      },
    );
  }
}
