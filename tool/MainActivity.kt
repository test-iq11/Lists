package com.school.exam_lists

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingBytes: ByteArray? = null
    private val requestCodeSave = 4182

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "exam_lists/approved-studio",
            StudioViewFactory(this, flutterEngine.dartExecutor.binaryMessenger)
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "exam_lists/files")
            .setMethodCallHandler { call, result ->
                if (call.method != "save") { result.notImplemented(); return@setMethodCallHandler }
                if (pending != null) { result.error("BUSY", "Save already pending", null); return@setMethodCallHandler }
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null) { result.error("EMPTY", "File data missing", null); return@setMethodCallHandler }
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = call.argument<String>("mime") ?: "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "exam-list.pdf")
                }
                pending = result
                pendingBytes = bytes
                try { startActivityForResult(intent, requestCodeSave) }
                catch (e: Exception) { pending = null; pendingBytes = null; result.error("SAVE", e.message, null) }
            }
    }

    @Deprecated("Uses the Storage Access Framework activity result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != requestCodeSave) return
        val result = pending
        val bytes = pendingBytes
        pending = null
        pendingBytes = null
        if (result == null) return
        if (resultCode != Activity.RESULT_OK || data?.data == null || bytes == null) {
            result.success(false); return
        }
        try {
            val stream = contentResolver.openOutputStream(data.data!!)
                ?: throw IllegalStateException("Cannot open selected file")
            stream.use { it.write(bytes) }
            result.success(true)
        } catch (e: Exception) { result.error("SAVE", e.message, null) }
    }
}
