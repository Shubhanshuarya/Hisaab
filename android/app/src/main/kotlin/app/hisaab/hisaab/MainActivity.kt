package app.hisaab.hisaab

import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Reads the SMS inbox for the Flutter side. Nothing is sent anywhere. */
class MainActivity : FlutterActivity() {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hisaab/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "inbox" -> {
                    val since = (call.argument<Number>("since") ?: 0).toLong()
                    io.execute {
                        try {
                            val out = readInbox(since)
                            main.post { result.success(out) }
                        } catch (e: Exception) {
                            main.post { result.error("sms", e.message, null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readInbox(since: Long): List<Map<String, Any?>> {
        val list = ArrayList<Map<String, Any?>>()
        val cursor = contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("_id", "address", "body", "date"),
            "date > ?",
            arrayOf(since.toString()),
            "date ASC"
        ) ?: return list
        cursor.use { c ->
            val iId = c.getColumnIndexOrThrow("_id")
            val iAddr = c.getColumnIndexOrThrow("address")
            val iBody = c.getColumnIndexOrThrow("body")
            val iDate = c.getColumnIndexOrThrow("date")
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getLong(iId),
                        "address" to c.getString(iAddr),
                        "body" to c.getString(iBody),
                        "date" to c.getLong(iDate)
                    )
                )
            }
        }
        return list
    }
}
