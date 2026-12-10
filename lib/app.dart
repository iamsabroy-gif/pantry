import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'features/auth/sign_in_screen.dart';
import 'features/family/family_controller.dart';
import 'features/import/review_screen.dart';
import 'features/home/home_screen.dart';
import 'features/page_transitions.dart';
import 'features/settings/app_theme_options.dart';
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
        onError: (message) => _messengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(message)),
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

  ThemeData _buildTheme(Brightness brightness, Color seed) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    final isLight = brightness == Brightness.light;
    // Light background with a hint of the chosen colour.
    final lightBackground = Color.alphaBlend(
      scheme.primary.withValues(alpha: 0.05),
      Colors.white,
    );

    final base = ThemeData(colorScheme: scheme, useMaterial3: true).textTheme;
    final textTheme = base.copyWith(
      titleLarge: base.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
      ),
      titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      titleSmall: base.titleSmall?.copyWith(fontWeight: FontWeight.w700),
    );

    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      scaffoldBackgroundColor: isLight ? lightBackground : scheme.surface,
      textTheme: textTheme,
      pageTransitionsTheme: appPageTransitions(
        fillColor: isLight ? lightBackground : scheme.surface,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: isLight ? lightBackground : scheme.surface,
        titleTextStyle: base.headlineSmall?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          color: scheme.onSurface,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: isLight ? Colors.white : scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shadowColor: scheme.primary.withValues(alpha: 0.25),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          textStyle: base.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        labelStyle: base.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        selectedColor: scheme.primaryContainer,
        showCheckmark: false,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide.none,
        ),
        extendedTextStyle: base.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: isLight ? Colors.white : scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => base.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        surfaceTintColor: Colors.transparent,
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.4),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isLight
            ? Colors.white
            : scheme.surfaceContainerHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keeps family sharing alive, so it syncs in the background while open.
    ref.listen(familyProvider, (_, _) {});
    final seed = ref.watch(appColorProvider).seed;
    return MaterialApp(
      title: 'Pantry',
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light, seed),
      darkTheme: _buildTheme(Brightness.dark, seed),
      themeMode: ref.watch(appThemeModeProvider),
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
