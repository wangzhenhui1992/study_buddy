package local.studybuddy.study_buddy

import android.content.Intent
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val documents = Executors.newSingleThreadExecutor()
    private var pending: Request? = null
    private var destination: Document? = null

    private data class Request(val code: Int, val limit: Int, val reply: MethodChannel.Result)
    private data class Document(val uri: Uri, val name: String, val cache: File, val limit: Int)
    private class DocumentError(val code: String) : Exception()

    // The offline debug build has no INTERNET permission. Do not attempt to
    // bind a debugging server or publish a discovery service on the tablet.
    override fun getFlutterEngineFlags(): List<String> =
        super.getFlutterEngineFlags() + listOf("--disable-vm-service", "--disable-vm-service-publication")

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // A process kill can interrupt either side of the transfer before its
        // finally block. Purge only our own abandoned staging files on cold boot.
        if (!cacheChecked) {
            cacheChecked = true
            documents.execute {
                cacheDir.listFiles()?.filter {
                    it.name.startsWith(SBK_PREFIX) && it.name.endsWith(".sbk")
                }?.forEach { it.delete() }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler(::handleDocument)
    }

    private fun handleDocument(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "finishSbk") {
            finishSave(call, result)
            return
        }
        val code = when (call.method) {
            "pickSbp" -> PICK_SBP
            "pickSbk" -> PICK_SBK
            "createSbk" -> CREATE_SBK
            else -> return result.notImplemented()
        }
        if (pending != null || destination != null) return result.error("busy", null, null)
        val create = code == CREATE_SBK
        val limit = if (create) call.argument<Int>("limit") else call.arguments as? Int
        if (limit == null || limit <= 0) return result.error("too_large", null, null)
        val intent = Intent(if (create) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            putExtra(Intent.EXTRA_LOCAL_ONLY, true)
            // A custom MIME type preserves .sbk on creation. Some providers
            // expose these files as generic binary, so open by extension.
            type = if (create) "application/vnd.studybuddy.backup" else "*/*"
            if (create) putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
        }
        pending = Request(code, limit, result)
        try {
            startActivityForResult(intent, code)
        } catch (_: Exception) {
            pending = null
            result.error("unavailable", null, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val request = pending
        if (request == null || request.code != requestCode) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            pending = null
            request.reply.success(null)
            return
        }
        documents.execute {
            val prepared = runCatching { prepareDocument(request, uri) }
            runOnUiThread {
                if (pending !== request) {
                    prepared.getOrNull()?.cache?.delete()
                    return@runOnUiThread
                }
                pending = null
                prepared.fold(
                    onSuccess = { document ->
                        if (requestCode == CREATE_SBK) destination = document
                        if (requestCode == PICK_SBP) {
                            request.reply.success(document.cache.path)
                        } else {
                            request.reply.success(mapOf("path" to document.cache.path, "name" to document.name))
                        }
                    },
                    onFailure = { request.reply.error((it as? DocumentError)?.code ?: "read_failed", null, null) },
                )
            }
        }
    }

    private fun prepareDocument(request: Request, uri: Uri): Document {
        require(uri.scheme == "content")
        val extension = if (request.code == PICK_SBP) ".sbp" else ".sbk"
        val creating = request.code == CREATE_SBK
        val columns = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val name = requireNotNull(contentResolver.query(uri, columns, null, null, null)).use { cursor ->
            require(cursor.moveToFirst())
            val displayName = cursor.getString(0)
            if (displayName?.endsWith(extension, ignoreCase = true) != true) throw DocumentError("wrong_type")
            if (!cursor.isNull(1)) {
                val size = cursor.getLong(1)
                if (creating && size > 0) throw DocumentError("exists")
                if (size > request.limit) throw DocumentError("too_large")
            }
            displayName
        }
        val prefix = if (request.code == PICK_SBP) "import-" else SBK_PREFIX
        val scratch = File.createTempFile(prefix, extension, cacheDir)
        try {
            if (!creating) {
                requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    scratch.outputStream().use { copyBounded(input, it, request.limit) }
                }
            }
            return Document(uri, name, scratch, request.limit)
        } catch (failure: Exception) {
            scratch.delete()
            throw failure
        }
    }

    // No persistable URI grant. Only the one pending system-created document
    // may be written after the Dart side rechecks the original parent session.
    private fun finishSave(call: MethodCall, result: MethodChannel.Result) {
        val target = destination
        if (target == null || target.cache.path != call.argument<String>("path")) {
            return result.error("unavailable", null, null)
        }
        destination = null
        val commit = call.argument<Boolean>("commit") == true
        documents.execute {
            val saved = runCatching {
                if (commit) writeBackup(target) else discardEmptyDocument(target)
            }
            target.cache.delete()
            runOnUiThread {
                saved.fold(
                    onSuccess = { result.success(null) },
                    onFailure = { result.error((it as? DocumentError)?.code ?: "write_failed", null, null) },
                )
            }
        }
    }

    private fun writeBackup(target: Document) {
        require(target.cache.length() in 1..target.limit.toLong())
        // Open without truncation and recheck the descriptor, even for a
        // provider reporting stale metadata. Never overwrite an older backup.
        val fd = requireNotNull(contentResolver.openFileDescriptor(target.uri, "rw"))
        ParcelFileDescriptor.AutoCloseOutputStream(fd).use { output ->
            if (fd.statSize != 0L) throw DocumentError("exists")
            target.cache.inputStream().use { copyBounded(it, output, target.limit) }
            output.flush()
            if (fd.statSize != target.cache.length()) throw DocumentError("write_failed")
        }
    }

    private fun discardEmptyDocument(target: Document) {
        // Cancelling an expired session may leave a new, empty SAF placeholder.
        runCatching {
            val empty = contentResolver.openFileDescriptor(target.uri, "r")?.use { it.statSize == 0L }
            if (empty == true) DocumentsContract.deleteDocument(contentResolver, target.uri)
        }
    }

    private fun copyBounded(input: InputStream, output: OutputStream, limit: Int) {
        val buffer = ByteArray(64 * 1024)
        var count = 0L
        while (true) {
            val read = input.read(buffer)
            if (read < 0) break
            count += read
            if (count > limit) throw DocumentError("too_large")
            output.write(buffer, 0, read)
        }
    }

    override fun onDestroy() {
        pending?.reply?.success(null)
        pending = null
        destination?.let { target ->
            target.cache.delete()
            documents.execute { discardEmptyDocument(target) }
        }
        destination = null
        documents.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val CHANNEL = "local.studybuddy.study_buddy/pack_picker"
        const val PICK_SBP = 3481
        const val PICK_SBK = 3482
        const val CREATE_SBK = 3483
        const val SBK_PREFIX = "study-buddy-transfer-"
        var cacheChecked = false
    }
}
