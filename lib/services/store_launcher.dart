import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Grocery apps the Re-order list can shop on.
enum GroceryStore {
  blinkit(
    label: 'Blinkit',
    // Blinkit's app (formerly Grofers).
    packages: ['com.grofers.customerapp'],
    homeUrl: 'https://blinkit.com/',
  ),
  instamart(
    label: 'Instamart',
    // Standalone Instamart app first, then the main Swiggy app.
    packages: ['in.swiggy.android.instamart', 'in.swiggy.android'],
    homeUrl: 'https://www.swiggy.com/instamart',
  );

  const GroceryStore({
    required this.label,
    required this.packages,
    required this.homeUrl,
  });

  final String label;
  final List<String> packages;
  final String homeUrl;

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
