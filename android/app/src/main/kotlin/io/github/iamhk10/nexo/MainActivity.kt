package io.github.iamhk10.nexo

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.WindowManager
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/** Own FileProvider class so it never clashes with a plugin's provider. */
class NexoFileProvider : FileProvider()

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private val worker = Executors.newSingleThreadExecutor()
    private var sharedText: String? = null
    private val sharedFiles = mutableListOf<Map<String, String>>()
    private val permissionCallbacks = mutableMapOf<Int, () -> Unit>()

    private val sharedDir: File get() = File(cacheDir, "nexo_shared")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val fromHistory =
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null) {
            sharedDir.deleteRecursively()
            if (!fromHistory) handleShare(intent)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleShare(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nexo/native")
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeShared" -> {
                    result.success(mapOf("text" to sharedText, "files" to sharedFiles.toList()))
                    sharedText = null
                    sharedFiles.clear()
                }
                // Android 17 (API 37) guards the local network behind a permission.
                "requestLocalNetwork" -> withPermission(
                    "android.permission.ACCESS_LOCAL_NETWORK",
                    Build.VERSION.SDK_INT >= 37,
                    71,
                ) { result.success(true) }
                "publicDownloads" -> withPermission(
                    Manifest.permission.WRITE_EXTERNAL_STORAGE,
                    Build.VERSION.SDK_INT <= Build.VERSION_CODES.Q,
                    72,
                ) {
                    @Suppress("DEPRECATION")
                    val dir = Environment.getExternalStoragePublicDirectory(
                        Environment.DIRECTORY_DOWNLOADS,
                    )
                    result.success(dir.absolutePath)
                }
                "keepScreenOn" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                // Apps may not switch these on themselves, only open the screen.
                "openWifi" -> {
                    openSettings(
                        if (Build.VERSION.SDK_INT >= 29) Settings.Panel.ACTION_WIFI
                        else Settings.ACTION_WIFI_SETTINGS,
                        Settings.ACTION_WIFI_SETTINGS,
                    )
                    result.success(null)
                }
                "openHotspot" -> {
                    openSettings("android.settings.TETHER_SETTINGS", Settings.ACTION_WIRELESS_SETTINGS)
                    result.success(null)
                }
                "openFile" -> result.success(openFile(call.arguments as String))
                else -> result.notImplemented()
            }
        }
    }

    private fun openSettings(vararg actions: String) {
        for (action in actions) {
            try {
                startActivity(Intent(action))
                return
            } catch (e: ActivityNotFoundException) {
                // Try the next screen.
            } catch (e: SecurityException) {
                // Some phones lock this screen.
            }
        }
    }

    private fun withPermission(
        permission: String,
        needed: Boolean,
        code: Int,
        then: () -> Unit,
    ) {
        if (!needed || checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED) {
            then()
            return
        }
        permissionCallbacks[code] = then
        requestPermissions(arrayOf(permission), code)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        // Continue either way: Dart falls back when access was refused.
        permissionCallbacks.remove(requestCode)?.invoke()
    }

    private fun openFile(path: String): Boolean = try {
        val file = File(path)
        val uri = FileProvider.getUriForFile(this, "$packageName.nexofiles", file)
        val mime = MimeTypeMap.getSingleton()
            .getMimeTypeFromExtension(file.extension.lowercase()) ?: "*/*"
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(uri, mime)
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
        )
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: IllegalArgumentException) {
        false
    }

    @Suppress("DEPRECATION")
    private fun handleShare(intent: Intent) {
        val uris: List<Uri> = when (intent.action) {
            Intent.ACTION_SEND ->
                listOfNotNull(intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri)
            Intent.ACTION_SEND_MULTIPLE ->
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty()
            else -> return
        }
        val text = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
        worker.execute {
            val copied = uris.mapNotNull { copyToCache(it) }
            runOnUiThread {
                if (copied.isNotEmpty()) {
                    sharedFiles.clear()
                    sharedFiles.addAll(copied)
                } else if (!text.isNullOrEmpty()) {
                    sharedText = text
                }
                channel?.invokeMethod("sharedArrived", null)
            }
        }
    }

    /** Only `content://` is accepted, so no app can make Nexo send its own private files. */
    private fun copyToCache(uri: Uri): Map<String, String>? {
        if (uri.scheme != "content" || uri.authority == "$packageName.nexofiles") return null
        return try {
            var name: String? = null
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { if (it.moveToFirst()) name = it.getString(0) }
            val safe = File(name ?: "shared-file").name.ifBlank { "shared-file" }
            val dir = File(sharedDir, UUID.randomUUID().toString()).apply { mkdirs() }
            val target = File(dir, safe)
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { input.copyTo(it) }
            } ?: return null
            mapOf("path" to target.absolutePath, "name" to safe)
        } catch (e: Exception) {
            null
        }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }
}
