package com.example.testapp

import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null

    /** A PDF shared to (or opened with) the app that Dart hasn't taken yet. */
    private var pendingPdf: Uri? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "pantry/timezone").setMethodCallHandler { call, result ->
            if (call.method == "getLocalTimezone") {
                result.success(TimeZone.getDefault().id)
            } else {
                result.notImplemented()
            }
        }

        // Cold start: the share that launched the app.
        pendingPdf = pdfUriFrom(intent)
        shareChannel = MethodChannel(messenger, "pantry/share").apply {
            setMethodCallHandler { call, result ->
                if (call.method != "takeSharedPdf") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val uri = pendingPdf
                pendingPdf = null
                if (uri == null) {
                    result.success(null)
                    return@setMethodCallHandler
                }
                Thread {
                    val bytes = try {
                        readPdf(uri)
                    } catch (e: Exception) {
                        null
                    }
                    runOnUiThread {
                        if (bytes == null) {
                            result.error("read_failed", "Couldn't read the shared PDF.", null)
                        } else {
                            result.success(bytes)
                        }
                    }
                }.start()
            }
        }
    }

    // Warm start: launchMode="singleTask" delivers later shares here.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        pdfUriFrom(intent)?.let {
            pendingPdf = it
            shareChannel?.invokeMethod("sharedPdfAvailable", null)
        }
    }

    private fun pdfUriFrom(intent: Intent?): Uri? = when (intent?.action) {
        Intent.ACTION_SEND ->
            if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
        Intent.ACTION_VIEW -> intent.data
        else -> null
    }

    /** Reads the file behind a content:// URI, refusing anything over 25 MB. */
    private fun readPdf(uri: Uri): ByteArray {
        val maxBytes = 25 * 1024 * 1024
        contentResolver.openInputStream(uri).use { input ->
            requireNotNull(input) { "No stream for $uri" }
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                require(out.size() <= maxBytes) { "File too large" }
            }
            return out.toByteArray()
        }
    }
}
