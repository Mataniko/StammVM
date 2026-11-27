package com.stammvm.stammvm_mobile

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Environment
import android.provider.DocumentsContract
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.stammvm.stammvm_mobile/platform"
        private const val REQ_PICK_DIRECTORY = 4102
    }

    private var pendingDirectoryResult: MethodChannel.Result? = null

    private fun applyImmersiveMode() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyImmersiveMode()
    }

    override fun onResume() {
        super.onResume()
        applyImmersiveMode()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            applyImmersiveMode()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickDirectory" -> {
                        if (pendingDirectoryResult != null) {
                            result.error("BUSY", "Folder picker already active", null)
                            return@setMethodCallHandler
                        }
                        pendingDirectoryResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                        }
                        try {
                            startActivityForResult(intent, REQ_PICK_DIRECTORY)
                        } catch (e: Exception) {
                            pendingDirectoryResult = null
                            result.error("PICKER_ERROR", e.message, null)
                        }
                    }

                    "getDefaultGamesDirectory" -> {
                        val gamesDir = getExternalFilesDir("games")
                            ?: File(filesDir, "games")
                        if (!gamesDir.exists()) {
                            gamesDir.mkdirs()
                        }
                        result.success(gamesDir.absolutePath)
                    }

                    "getConfigFilePath" -> {
                        result.success(File(filesDir, "stammvm.ini").absolutePath)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == REQ_PICK_DIRECTORY) {
            val callback = pendingDirectoryResult
            pendingDirectoryResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val treeUri = data.data!!
                try {
                    contentResolver.takePersistableUriPermission(
                        treeUri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION
                    )
                } catch (_: Exception) {
                    // Best-effort persistence
                }
                callback?.success(resolveTreeUriToPath(treeUri))
            } else {
                callback?.success(null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun resolveTreeUriToPath(treeUri: Uri): String? {
        return try {
            val docId = DocumentsContract.getTreeDocumentId(treeUri)
            val parts = docId.split(":", limit = 2)
            if (parts.isEmpty()) return null
            val volume = parts[0]
            val relPath = if (parts.size > 1) parts[1].trimStart('/') else ""
            if (volume.equals("primary", ignoreCase = true)) {
                val root = Environment.getExternalStorageDirectory().absolutePath
                if (relPath.isEmpty()) root else "$root/$relPath"
            } else if (volume.equals("home", ignoreCase = true)) {
                val root = Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_DOCUMENTS
                ).absolutePath
                if (relPath.isEmpty()) root else "$root/$relPath"
            } else {
                val base = "/storage/$volume"
                if (relPath.isEmpty()) base else "$base/$relPath"
            }
        } catch (_: Exception) {
            null
        }
    }
}
