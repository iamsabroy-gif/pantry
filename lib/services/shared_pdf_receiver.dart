import 'package:flutter/services.dart';

/// Receives invoice PDFs shared to the app (or opened with it) on Android.
/// The native side is in android/.../MainActivity.kt (channel "pantry/share").
class SharedPdfReceiver {
  static const _channel = MethodChannel('pantry/share');

  /// Calls [onPdf] for the PDF that launched the app, and again for every PDF
  /// shared while it is running. [onError] runs when a shared file can't be read.
  static void listen({
    required void Function(Uint8List bytes) onPdf,
    required void Function() onError,
  }) {
    Future<void> take() async {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>('takeSharedPdf');
        if (bytes != null && bytes.isNotEmpty) onPdf(bytes);
      } on PlatformException {
        onError();
      } on MissingPluginException {
        // Not Android (tests, desktop): nothing is ever shared.
      }
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'sharedPdfAvailable') await take();
    });
    take();
  }
}
