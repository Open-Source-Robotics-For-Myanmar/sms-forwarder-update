package com.example.sms_forwarder

import android.Manifest
import android.content.pm.PackageManager
import android.content.ContentUris
import android.provider.Telephony
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Local, read-only access to the Android SMS provider. */
class HistoryHandler(private val activity: MainActivity) {
    private val requestCode = 202
    private var pending: MethodChannel.Result? = null

    fun register(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "sms_forwarder/history")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "permissionStatus" -> result.success(hasPermission())
                    "requestPermission" -> {
                        if (hasPermission()) result.success(true)
                        else if (pending != null) result.error("busy", "Permission request already in progress.", null)
                        else {
                            pending = result
                            try {
                                activity.requestPermissions(arrayOf(Manifest.permission.READ_SMS), requestCode)
                            } catch (_: Exception) {
                                pending = null
                                result.error("permission_error", "Cannot request SMS permission.", null)
                            }
                        }
                    }
                    "readHistory" -> read(result)
                    "deleteHistory" -> delete(call.arguments, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasPermission() = activity.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    fun deliverPermissionResult(code: Int, results: IntArray) {
        if (code != requestCode) return
        val result = pending ?: return
        pending = null
        result.success(results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED)
    }

    fun dispose() {
        pending?.error("interrupted", "Permission request interrupted.", null)
        pending = null
    }

    private fun read(result: MethodChannel.Result) {
        if (!hasPermission()) {
            result.error("permission_denied", "SMS history permission denied.", null)
            return
        }
        try {
            val columns = arrayOf(Telephony.Sms._ID, Telephony.Sms.THREAD_ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE, Telephony.Sms.TYPE)
            val cursor = activity.contentResolver.query(Telephony.Sms.CONTENT_URI, columns, "type IN (?, ?)", arrayOf("1", "2"), "date DESC")
                ?: throw IllegalStateException("SMS provider unavailable")
            val records = mutableListOf<Map<String, Any?>>()
            cursor.use {
                while (it.moveToNext()) {
                    records.add(mapOf("_id" to it.getLong(0), "threadId" to it.getLong(1), "address" to it.getString(2), "body" to it.getString(3), "date" to it.getLong(4), "type" to it.getInt(5)))
                }
            }
            result.success(records)
        } catch (_: SecurityException) {
            result.error("permission_denied", "SMS history permission denied.", null)
        } catch (_: Exception) {
            result.error("provider_error", "Unable to read SMS history.", null)
        }
    }

    private fun delete(arguments: Any?, result: MethodChannel.Result) {
        if (!hasPermission()) {
            result.error("permission_denied", "SMS history permission denied.", null)
            return
        }
        try {
            val args = arguments as? Map<*, *>
            val ids = (args?.get("ids") as? List<*>)
                ?.mapNotNull { (it as? Number)?.toLong() }
                ?: listOfNotNull((args?.get("_id") as? Number)?.toLong())
            if (ids.isEmpty()) {
                result.error("invalid_id", "Invalid SMS history id.", null)
                return
            }
            var deleted = 0
            for (smsId in ids) {
                val uri = ContentUris.withAppendedId(Telephony.Sms.CONTENT_URI, smsId)
                deleted += activity.contentResolver.delete(uri, null, null)
            }
            result.success(deleted > 0)
        } catch (_: SecurityException) {
            result.error("permission_denied", "SMS history permission denied.", null)
        } catch (_: Exception) {
            result.error("provider_error", "Unable to delete SMS history.", null)
        }
    }
}
