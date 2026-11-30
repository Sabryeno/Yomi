package app.yomi.yomi

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Telephony
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Whitelist of bank sender IDs. Anything else is dropped immediately and
 * never written anywhere. Matching is case-insensitive.
 */
object BankSenders {
    private const val PREFS = "yomi_bank_senders"
    private val defaults = setOf("ADCBALERT", "ADCB")

    fun all(ctx: Context): Set<String> {
        val extra = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getStringSet("extra", emptySet()) ?: emptySet()
        return defaults + extra.map { it.uppercase() }
    }

    fun setExtra(ctx: Context, senders: List<String>) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putStringSet("extra", senders.map { it.trim().uppercase() }.filter { it.isNotEmpty() }.toSet())
            .apply()
    }

    fun isBank(ctx: Context, sender: String?): Boolean =
        sender != null && all(ctx).contains(sender.trim().uppercase())
}

/**
 * Small queue for bank messages that arrive while Yomi is closed. It lives
 * in the app's private no-backup folder and is emptied as soon as the app
 * opens and moves the messages into the encrypted database.
 */
object SmsQueue {
    private fun file(ctx: Context) = File(ctx.noBackupFilesDir, "bank_sms_queue.jsonl")

    @Synchronized
    fun add(ctx: Context, sender: String, body: String, timestamp: Long) {
        val line = JSONObject().put("sender", sender).put("body", body).put("ts", timestamp).toString()
        file(ctx).appendText(line + "\n")
    }

    @Synchronized
    fun drain(ctx: Context): List<Map<String, Any>> {
        val f = file(ctx)
        if (!f.exists()) return emptyList()
        val out = f.readLines().filter { it.isNotBlank() }.mapNotNull { line ->
            try {
                val o = JSONObject(line)
                mapOf<String, Any>("sender" to o.getString("sender"), "body" to o.getString("body"), "ts" to o.getLong("ts"))
            } catch (e: Exception) {
                null
            }
        }
        f.delete()
        return out
    }
}

class BankSmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        if (parts.isEmpty()) return
        val sender = parts[0].originatingAddress
        // Drop non-bank messages before reading or storing anything else.
        if (!BankSenders.isBank(context, sender)) return
        val body = parts.joinToString("") { it.messageBody ?: "" }
        SmsQueue.add(context, sender!!, body, parts[0].timestampMillis)
    }
}

/** Reads past bank messages from the inbox, only from whitelisted senders. */
object SmsHistory {
    fun read(ctx: Context, sinceMillis: Long): List<Map<String, Any>> {
        val senders = BankSenders.all(ctx)
        val out = mutableListOf<Map<String, Any>>()
        val cursor = ctx.contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body", "date"),
            "date >= ?",
            arrayOf(sinceMillis.toString()),
            "date DESC",
        ) ?: return out
        cursor.use {
            while (it.moveToNext()) {
                val address = it.getString(0) ?: continue
                if (!senders.contains(address.trim().uppercase())) continue
                out.add(mapOf("sender" to address, "body" to (it.getString(1) ?: ""), "ts" to it.getLong(2)))
            }
        }
        return out
    }

    fun toJson(list: List<Map<String, Any>>): String = JSONArray(list.map { JSONObject(it) }).toString()
}
