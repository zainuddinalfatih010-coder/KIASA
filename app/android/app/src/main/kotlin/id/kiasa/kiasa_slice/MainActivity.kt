package id.kiasa.kiasa_slice

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: Pair<ByteArray, MethodChannel.Result>? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "id.kiasa/passport")
            .setMethodCallHandler { call, result ->
                val address = call.arguments as? String
                if (call.method == "open" && address?.startsWith("https://") == true) {
                    return@setMethodCallHandler try {
                        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(address)))
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                val bytes = call.arguments as? ByteArray
                if (call.method != "save" || bytes == null || pending != null) {
                    result.notImplemented()
                } else {
                    pending = bytes to result
                    try {
                        startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/pdf"
                            putExtra(Intent.EXTRA_TITLE, "Kiasa-Passport.pdf")
                        }, 7812)
                    } catch (_: Exception) {
                        pending = null
                        result.error("picker", "Penyimpanan tidak tersedia", null)
                    }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 7812) return super.onActivityResult(requestCode, resultCode, data)
        val (bytes, result) = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) return result.success(false)
        Thread {
            try {
                checkNotNull(contentResolver.openOutputStream(uri, "wt")).use { it.write(bytes) }
                runOnUiThread { result.success(true) }
            } catch (_: Exception) {
                runOnUiThread { result.error("write", "Gagal menyimpan", null) }
            }
        }.start()
    }
}
