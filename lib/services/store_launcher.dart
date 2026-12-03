import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How a store's app takes the whole Re-order list at once.
enum ListHandoff {
  /// A shared PDF of the names (Blinkit: "Sharing 1 file with blinkit >
  /// Find items").
  pdfFile,

  /// The names pasted into the app's own list screen (BigBasket: "Shopping
  /// List > Write or paste a list", one product per line).
  pastedText,
}

/// Grocery apps the Re-order list can shop on. Swiggy Instamart was removed
/// after sharing to it failed on a real phone.
enum GroceryStore {
  blinkit(
    label: 'Blinkit',
    // Blinkit's app (formerly Grofers).
    packages: ['com.grofers.customerapp'],
    homeUrl: 'https://blinkit.com/',
    listHandoff: ListHandoff.pdfFile,
  ),
  bigbasket(
    label: 'BigBasket',
    // Main app first, then BigBasket's quick-delivery app.
    packages: ['com.bigbasket.mobileapp', 'com.bigbasket.bbinstant'],
    homeUrl: 'https://www.bigbasket.com/',
    listHandoff: ListHandoff.pastedText,
  );

  const GroceryStore({
    required this.label,
    required this.packages,
    required this.homeUrl,
    required this.listHandoff,
  });

  final String label;
  final List<String> packages;
  final String homeUrl;
  final ListHandoff listHandoff;

  /// Whether Pantry can import this store's invoice PDF afterwards.
  /// BigBasket invoices aren't supported yet.
  bool get importsInvoices => this == GroceryStore.blinkit;

  /// Whether a photo of the list helps on this store. BigBasket can search
  /// by photo, so the photo export is enabled there and shown disabled for
  /// the others.
  bool get usesListPhoto => this == GroceryStore.bigbasket;

  /// The store's web search page for [query].
  Uri searchUri(String query) => switch (this) {
    GroceryStore.blinkit => Uri.https('blinkit.com', '/s/', {'q': query}),
    GroceryStore.bigbasket => Uri.https('www.bigbasket.com', '/ps/', {
      'q': query,
    }),
  };
}

/// How the store was opened.
enum StoreOpenResult {
  /// The store's app opened on the search results.
  search,

  /// The store's app opened on its home screen.
  app,

  /// The app isn't installed; the website opened in the browser.
  web,

  /// Nothing could be opened.
  none,
}

/// How a shared file was delivered.
enum ShareFileResult {
  /// Sent straight to the store's app.
  app,

  /// The store app didn't take it; the system share sheet opened.
  chooser,

  /// Nothing could be opened.
  none,
}

class StoreLauncher {
  const StoreLauncher();

  static const _channel = MethodChannel('pantry/store');

  /// Opens [store]'s search for [query], falling back as [StoreOpenResult]
  /// describes.
  Future<StoreOpenResult> search(GroceryStore store, String query) =>
      _open(store, store.searchUri(query).toString());

  /// Opens [store]'s home screen.
  Future<StoreOpenResult> openHome(GroceryStore store) =>
      _open(store, store.homeUrl);

  /// Sends the file at [path] to [store]'s app (e.g. Blinkit's "Find items"),
  /// falling back to the share sheet.
  Future<ShareFileResult> shareFile(
    GroceryStore store,
    String path, {
    String mimeType = 'application/pdf',
  }) async {
    try {
      final r = await _channel.invokeMethod<String>('shareFile', {
        'packages': store.packages,
        'path': path,
        'mimeType': mimeType,
        'chooserTitle': 'Find items with',
      });
      return ShareFileResult.values.asNameMap()[r] ?? ShareFileResult.none;
    } on PlatformException catch (e) {
      debugPrint('StoreLauncher: $e');
      return ShareFileResult.none;
    } on MissingPluginException {
      return ShareFileResult.none;
    }
  }

  /// Saves the PNGs at [paths] to the phone's gallery (Pictures/Pantry), so a
  /// store's in-app photo search can pick them. Returns how many were saved;
  /// 0 if not possible (Android 9 and older, or not Android).
  Future<int> saveImages(List<String> paths) async {
    try {
      return await _channel.invokeMethod<int>('saveImages', {'paths': paths}) ??
          0;
    } on PlatformException catch (e) {
      debugPrint('StoreLauncher: $e');
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  /// Opens [url] in the first of [packages] that can (e.g. WhatsApp), else
  /// that app's home screen, else the browser.
  Future<StoreOpenResult> openInApp(List<String> packages, String url) =>
      _openUrl(packages, url);

  Future<StoreOpenResult> _open(GroceryStore store, String url) =>
      _openUrl(store.packages, url);

  Future<StoreOpenResult> _openUrl(List<String> packages, String url) async {
    try {
      final r = await _channel.invokeMethod<String>('open', {
        'packages': packages,
        'url': url,
      });
      return StoreOpenResult.values.asNameMap()[r] ?? StoreOpenResult.none;
    } on PlatformException catch (e) {
      debugPrint('StoreLauncher: $e');
      return StoreOpenResult.none;
    } on MissingPluginException {
      return StoreOpenResult.none;
    }
  }
}
