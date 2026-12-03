package com.example.testapp

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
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

        // feature: shop-on-store
        MethodChannel(messenger, "pantry/store").setMethodCallHandler { call, result ->
            if (call.method == "shareFile") {
                val path = call.argument<String>("path")
                val mime = call.argument<String>("mimeType") ?: "application/pdf"
                if (path == null) {
                    result.error("bad_args", "path is required", null)
                } else {
                    result.success(
                        shareFile(
                            call.argument<List<String>>("packages").orEmpty(),
                            File(path),
                            mime,
                            call.argument<String>("chooserTitle") ?: "Share list",
                        ),
                    )
                }
                return@setMethodCallHandler
            }
            if (call.method == "saveImages") {
                val paths = call.argument<List<String>>("paths").orEmpty()
                Thread {
                    val saved = saveImagesToGallery(paths)
                    runOnUiThread { result.success(saved) }
                }.start()
                return@setMethodCallHandler
            }
            if (call.method != "open") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val packages = call.argument<List<String>>("packages").orEmpty()
            val url = call.argument<String>("url")
            if (url == null) {
                result.error("bad_args", "url is required", null)
                return@setMethodCallHandler
            }
            result.success(openStore(packages, url))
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
                        when {
                            bytes == null ->
                                result.error("read_failed", "Couldn't read the shared PDF.", null)
                            !isPdf(bytes) ->
                                result.error("not_pdf", "The shared file isn't a PDF.", null)
                            else -> result.success(bytes)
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

    // feature: shop-on-store
    /**
     * Opens [url] in the first installed app from [packages] that handles it
     * ("search"); else launches that app's home screen ("app"); else opens the
     * URL in a browser ("web"). Returns "none" if nothing could be opened.
     */
    private fun openStore(packages: List<String>, url: String): String {
        val uri = Uri.parse(url)
        for (pkg in packages) {
            val view = Intent(Intent.ACTION_VIEW, uri)
                .setPackage(pkg)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (view.resolveActivity(packageManager) != null && tryStart(view)) {
                return "search"
            }
        }
        for (pkg in packages) {
            val launch = packageManager.getLaunchIntentForPackage(pkg) ?: continue
            if (tryStart(launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))) return "app"
        }
        val browser = Intent(Intent.ACTION_VIEW, uri)
            .addCategory(Intent.CATEGORY_BROWSABLE)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return if (tryStart(browser)) "web" else "none"
    }

    /**
     * Sends [file] to the first app in [packages] that accepts it ("app");
     * else opens the system share sheet ("chooser"); "none" on failure.
     */
    private fun shareFile(
        packages: List<String>,
        file: File,
        mimeType: String,
        chooserTitle: String,
    ): String {
        val uri = try {
            FileProvider.getUriForFile(this, "$packageName.pantry.fileprovider", file)
        } catch (e: IllegalArgumentException) {
            return "none"
        }
        fun sendIntent() = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri(file.name, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        for (pkg in packages) {
            val send = sendIntent().setPackage(pkg).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (send.resolveActivity(packageManager) != null && tryStart(send)) {
                return "app"
            }
        }
        val chooser = Intent.createChooser(sendIntent(), chooserTitle)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return if (tryStart(chooser)) "chooser" else "none"
    }

    // feature: shop-on-store
    /**
     * Copies the PNGs at [paths] into Pictures/Pantry through MediaStore (no
     * storage permission needed on Android 10+). Returns how many were saved;
     * 0 on Android 9 and older.
     */
    private fun saveImagesToGallery(paths: List<String>): Int {
        if (Build.VERSION.SDK_INT < 29) return 0
        val stamp = System.currentTimeMillis()
        var saved = 0
        paths.forEachIndexed { i, path ->
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, "pantry_list_${stamp}_${i + 1}.png")
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Pantry")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values,
            ) ?: return@forEachIndexed
            try {
                contentResolver.openOutputStream(uri).use { out ->
                    requireNotNull(out)
                    File(path).inputStream().use { it.copyTo(out) }
                }
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                saved++
            } catch (e: Exception) {
                contentResolver.delete(uri, null, null)
            }
        }
        return saved
    }

    private fun tryStart(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false
    }

    /** The shared file; for several files at once, the first one. */
    private fun pdfUriFrom(intent: Intent?): Uri? = when (intent?.action) {
        Intent.ACTION_SEND ->
            (if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }) ?: firstClipUri(intent)
        Intent.ACTION_SEND_MULTIPLE ->
            (if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
            })?.firstOrNull() ?: firstClipUri(intent)
        Intent.ACTION_VIEW -> intent.data
        else -> null
    }

    private fun firstClipUri(intent: Intent): Uri? {
        val clip = intent.clipData ?: return null
        return if (clip.itemCount > 0) clip.getItemAt(0).uri else null
    }

    /** PDFs start with "%PDF-" (allowing a little junk before it). */
    private fun isPdf(bytes: ByteArray): Boolean {
        val head = String(bytes, 0, minOf(bytes.size, 1024), Charsets.ISO_8859_1)
        return head.contains("%PDF-")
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
