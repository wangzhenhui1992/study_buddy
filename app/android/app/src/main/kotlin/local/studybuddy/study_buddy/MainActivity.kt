package local.studybuddy.study_buddy

import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val documents = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var sizeLimit = 0

    // The offline debug build has no INTERNET permission. Do not attempt to
    // bind a debugging server or publish a discovery service on the tablet.
    override fun getFlutterEngineFlags(): List<String> =
        super.getFlutterEngineFlags() + listOf("--disable-vm-service", "--disable-vm-service-publication")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "pickSbp") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                if (pending != null) {
                    result.error("busy", null, null)
                    return@setMethodCallHandler
                }
                pending = result
                sizeLimit = call.arguments as Int
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                    type = "*/*" // .sbp has no registered MIME type.
                }
                try {
                    startActivityForResult(intent, PICK_SBP)
                } catch (_: Exception) {
                    pending = null
                    result.error("unavailable", null, null)
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_SBP) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val reply = pending ?: return
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pending = null
            reply.success(null)
            return
        }
        documents.execute {
            val copy = runCatching { copyDocument(uri) }
            runOnUiThread {
                if (pending !== reply) {
                    copy.getOrNull()?.delete()
                    return@runOnUiThread
                }
                pending = null
                copy.fold(
                    onSuccess = { reply.success(it.path) },
                    onFailure = {
                        reply.error(if (it is SizeExceeded) "too_large" else "read_failed", null, null)
                    },
                )
            }
        }
    }

    private fun copyDocument(uri: Uri): File {
        require(uri.scheme == "content")
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        requireNotNull(contentResolver.query(uri, columns, null, null, null)).use { cursor ->
            require(cursor.moveToFirst())
            require(cursor.getString(0)?.endsWith(".sbp", ignoreCase = true) == true)
            if (!cursor.isNull(1) && cursor.getLong(1) > sizeLimit) throw SizeExceeded()
        }
        // Do not trust the provider's size estimate. Cap the copy even for streams.
        val scratch = File.createTempFile("import-", ".sbp", cacheDir)
        try {
            requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                scratch.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var count = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        count += read
                        if (count > sizeLimit) throw SizeExceeded()
                        output.write(buffer, 0, read)
                    }
                }
            }
            return scratch
        } catch (failure: Exception) {
            scratch.delete()
            throw failure
        }
    }

    override fun onDestroy() {
        pending?.success(null)
        pending = null
        documents.shutdown()
        super.onDestroy()
    }

    private class SizeExceeded : Exception()

    private companion object {
        const val CHANNEL = "local.studybuddy.study_buddy/pack_picker"
        const val PICK_SBP = 3481
    }
}
