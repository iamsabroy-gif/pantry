import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Grocery apps the Re-order list can shop on.
enum GroceryStore {
  blinkit(
    label: 'Blinkit',
    // Blinkit's app (formerly Grofers).
    packages: ['com.grofers.customerapp'],
    homeUrl: 'https://blinkit.com/',
    acceptsListFile: true,
  ),
  instamart(
    label: 'Instamart',
    // Standalone Instamart app first, then the main Swiggy app.
    packages: ['in.swiggy.android.instamart', 'in.swiggy.android'],
    homeUrl: 'https://www.swiggy.com/instamart',
    // Sharing the list PDF to Instamart failed on a real phone.
    acceptsListFile: false,
  );

  const GroceryStore({
    required this.label,
    required this.packages,
    required this.homeUrl,
    required this.acceptsListFile,
  });

  final String label;
  final List<String> packages;
  final String homeUrl;

  /// Whether the app takes a shared list file and finds the items in it
  /// (Blinkit: "Sharing 1 file with blinkit > Find items").
  final bool acceptsListFile;

  /// The store's web search page for [query].
  Uri searchUri(String query) => switch (this) {
    GroceryStore.blinkit => Uri.https('blinkit.com', '/s/', {'q': query}),
    GroceryStore.instamart => Uri.https('www.swiggy.com', '/instamart/search', {
      'custom_back': 'true',
      'query': query,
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

  Future<StoreOpenResult> _open(GroceryStore store, String url) async {
    try {
      final r = await _channel.invokeMethod<String>('open', {
        'packages': store.packages,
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
