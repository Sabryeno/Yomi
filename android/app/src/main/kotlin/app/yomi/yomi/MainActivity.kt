package app.yomi.yomi

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is required by local_auth (fingerprint / face).
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yomi/sms").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "drain" -> result.success(SmsHistory.toJson(SmsQueue.drain(this)))
                    "history" -> {
                        val since = (call.argument<Number>("sinceMillis") ?: 0).toLong()
                        result.success(SmsHistory.toJson(SmsHistory.read(this, since)))
                    }
                    "setSenders" -> {
                        BankSenders.setExtra(this, call.argument<List<String>>("senders") ?: emptyList())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: SecurityException) {
                result.error("permission", e.message, null)
            } catch (e: Exception) {
                result.error("failed", e.message, null)
            }
        }
    }
}
