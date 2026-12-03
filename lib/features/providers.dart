import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/pantry_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/monthly_stats.dart';
import '../../domain/status_rules.dart';
import '../../services/auth_service.dart';
import '../../services/import_service.dart';
import '../../services/pdf_text_extractor.dart';
import '../../services/reminder_service.dart';
import 'auth/auth_controller.dart';

/// Set at build time: --dart-define-from-file=env.json (see env.example.json).
const authBaseUrl = String.fromEnvironment('AUTH_BASE_URL');

/// Sign-in is off for now: the app opens straight to the pantry.
/// Turn it back on with --dart-define=AUTH_ENABLED=true (or "AUTH_ENABLED": true in env.json).
const authEnabled = bool.fromEnvironment('AUTH_ENABLED');

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(baseUrl: authBaseUrl);
});

final authProvider = AsyncNotifierProvider<AuthController, AuthSession?>(
  AuthController.new,
);

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<PantryRepository>((ref) {
  return PantryRepository(ref.watch(databaseProvider));
});

final catalogProvider = FutureProvider<PantryCatalog>((ref) {
  return PantryCatalog.loadAsset();
});

final pdfTextExtractorProvider = Provider<PdfTextExtractor>((ref) {
  return PdfrxTextExtractor();
});

final invoiceImporterProvider = FutureProvider<InvoiceImporter>((ref) async {
  final repo = ref.watch(repositoryProvider);
  final catalog = await ref.watch(catalogProvider.future);
  final extractor = ref.watch(pdfTextExtractorProvider);
  return InvoiceImporter(
    repository: repo,
    catalog: catalog,
    pdfTextExtractor: extractor,
  );
});

final reminderServiceProvider = Provider<ReminderService>((ref) {
  return ReminderService(ref.watch(repositoryProvider));
});

final inventoryProvider = StreamProvider<List<ProductWithBatches>>((ref) {
  return ref.watch(repositoryProvider).watchInventory();
});

final productDetailProvider =
    StreamProvider.family<ProductWithBatches?, String>((ref, productId) {
      return ref.watch(repositoryProvider).watchProduct(productId);
    });

final ordersProvider = StreamProvider<List<Order>>((ref) {
  return ref.watch(repositoryProvider).watchOrders();
});

final orderItemsProvider = StreamProvider.family<List<OrderBatchItem>, String>((
  ref,
  orderId,
) {
  return ref.watch(repositoryProvider).watchOrderItems(orderId);
});

final reorderProvider = StreamProvider<List<ProductWithBatches>>((ref) {
  // The "recently finished" window moves with the date.
  ref.watch(todayProvider);
  return ref.watch(repositoryProvider).watchReorderItems();
});

/// Whether Android lets Pantry show notifications. Refreshed on app resume.
final notificationsAllowedProvider = FutureProvider<bool>((ref) {
  return ref.watch(reminderServiceProvider).notificationsAllowed();
});

final settingsProvider = StreamProvider<AppSetting>((ref) {
  return ref.watch(repositoryProvider).watchSettings();
});

/// Keyed by the first day of the month.
final monthlyReportProvider =
    StreamProvider.family<MonthlyReport, DateTime>((ref, month) {
      return ref.watch(repositoryProvider).watchMonthlyReport(month);
    });

/// Today's local date. Changes at midnight and when the app comes back to the
/// foreground on a new day, so expiry-based lists and counts stay current.
class TodayNotifier extends Notifier<DateTime> {
  Timer? _timer;

  static DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    _schedule();
    return _today();
  }

  void _schedule() {
    _timer?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(next.difference(now) + const Duration(seconds: 1), () {
      refresh();
    });
  }

  /// Re-checks the date (call on app resume).
  void refresh() {
    final today = _today();
    if (today != state) state = today;
    _schedule();
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

/// Number of items on the "Use soon" tab (expired or close to expiry).
final useSoonCountProvider = Provider<int>((ref) {
  ref.watch(todayProvider);
  final items = ref.watch(inventoryProvider).value ?? const [];
  final now = DateTime.now();
  return items.where((i) {
    if (!i.hasActive) return false;
    final s = i.status(now: now);
    return s == ExpiryStatus.expired || s == ExpiryStatus.useSoon;
  }).length;
});
