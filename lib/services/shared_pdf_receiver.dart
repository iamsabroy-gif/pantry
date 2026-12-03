import 'package:flutter/services.dart';

/// Receives invoice PDFs shared to the app (or opened with it) on Android.
/// The native side is in android/.../MainActivity.kt (channel "pantry/share").
class SharedPdfReceiver {
  static const _channel = MethodChannel('pantry/share');

  /// Calls [onPdf] for the PDF that launched the app, and again for every PDF
  /// shared while it is running. [onError] gets a message when a shared file
  /// can't be read or isn't a PDF.
  static void listen({
    required void Function(Uint8List bytes) onPdf,
    required void Function(String message) onError,
  }) {
    Future<void> take() async {
      try {
        final bytes = await _channel.invokeMethod<Uint8List>('takeSharedPdf');
        if (bytes != null && bytes.isNotEmpty) onPdf(bytes);
      } on PlatformException catch (e) {
        onError(
          e.code == 'not_pdf'
              ? "That file isn't a PDF. Share the invoice PDF."
              : "Couldn't read the shared PDF.",
        );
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
