package com.example.sms_forwarder

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.SmsManager
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val historyHandler by lazy { HistoryHandler(this) }
    private val handler = Handler(Looper.getMainLooper())
    private var pendingResult: MethodChannel.Result? = null
    private var pendingPhone: String? = null
    private var pendingMessage: String? = null
    private var receiver: BroadcastReceiver? = null
    private var timeout: Runnable? = null
    private val permissionRequest = 201

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        historyHandler.register(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sms_forwarder/sms")
            .setMethodCallHandler { call, result ->
                if (call.method != "send") {
                    result.notImplemented()
                } else if (pendingResult != null) {
                    result.error("busy", "An SMS is already in progress.", null)
                } else {
                    val phone = call.argument<String>("phone")?.trim()
                    val message = call.argument<String>("message")
                    if (phone == null || !phone.matches(Regex("^\\+?[0-9]{7,15}$")) || message.isNullOrBlank()) {
                        result.error("invalid_input", "Invalid phone number or empty message.", null)
                    } else if (!supportsSms()) {
                        result.error("unsupported", "This device does not support SMS messaging.", null)
                    } else {
                        pendingResult = result
                        pendingPhone = phone
                        pendingMessage = message
                        if (checkSelfPermission(Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.SEND_SMS), permissionRequest)
                        } else {
                            sendPending()
                        }
                    }
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun supportsSms(): Boolean = try {
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)) {
            false
        } else {
            val manager = getSystemService(TelephonyManager::class.java)
            if (Build.VERSION.SDK_INT >= 35) manager?.isDeviceSmsCapable == true
            else manager?.isSmsCapable == true
        }
    } catch (_: Exception) {
        false
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        historyHandler.deliverPermissionResult(requestCode, grantResults)
        if (requestCode != permissionRequest || pendingResult == null) return
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            sendPending()
        } else {
            fail("permission_denied", "SMS permission denied. No message was sent.")
        }
    }

    @Suppress("DEPRECATION")
    private fun sendPending() {
        try {
            // Android's default SMS subscription is used; a multi-SIM device must
            // have a default SMS SIM selected in system settings.
            val manager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(SmsManager::class.java)
            } else {
                SmsManager.getDefault()
            }
            val parts = manager.divideMessage(pendingMessage!!)
            val action = "$packageName.SMS_SENT.${UUID.randomUUID()}"
            val seen = BooleanArray(parts.size)
            var received = 0
            var failures = 0
            var firstError = 0
            val localReceiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    val index = intent.getIntExtra("part", -1)
                    if (index !in seen.indices || seen[index]) return
                    seen[index] = true
                    received++
                    if (resultCode != Activity.RESULT_OK) {
                        failures++
                        if (failures == 1) firstError = resultCode
                    }
                    if (received == parts.size) {
                        if (failures == 0) {
                            finish(mapOf("status" to "sent", "detail" to "Sent: Android reported all ${parts.size} part(s) sent. Delivery is not confirmed."))
                        } else {
                            finish(mapOf("status" to "failed", "detail" to "Send failed for $failures of ${parts.size} part(s) (Android result $firstError); other parts may have been sent. Delivery is not confirmed."))
                        }
                    }
                }
            }
            receiver = localReceiver
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(localReceiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(localReceiver, IntentFilter(action))
            }
            val sentIntents = ArrayList<PendingIntent>()
            for (index in parts.indices) {
                val intent = Intent(action).setPackage(packageName).putExtra("part", index)
                sentIntents.add(PendingIntent.getBroadcast(this, index, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            }
            val timer = Runnable {
                finish(mapOf("status" to "unknown", "detail" to "Send status unknown: Android did not report all parts in time. Some parts may have been sent; check before retrying. Delivery is not confirmed."))
            }
            timeout = timer
            handler.postDelayed(timer, 90000)
            manager.sendMultipartTextMessage(pendingPhone, null, parts, sentIntents, null)
        } catch (e: SecurityException) {
            fail("permission_denied", "SMS permission denied: ${e.message}")
        } catch (e: Exception) {
            fail("send_error", "Could not submit SMS: ${e.message ?: e.javaClass.simpleName}. Check the default SMS SIM and mobile service. Some parts may have been sent; check before retrying.")
        }
    }

    private fun cleanup() {
        timeout?.let { handler.removeCallbacks(it) }
        timeout = null
        receiver?.let { unregisterReceiver(it) }
        receiver = null
        pendingPhone = null
        pendingMessage = null
    }

    private fun finish(value: Map<String, String>) {
        val result = pendingResult ?: return
        pendingResult = null
        cleanup()
        result.success(value)
    }

    private fun fail(code: String, message: String) {
        val result = pendingResult ?: return
        pendingResult = null
        cleanup()
        result.error(code, message, null)
    }

    override fun onDestroy() {
        historyHandler.dispose()
        if (pendingResult != null) fail("interrupted", "SMS status unknown: app closed before confirmation. Check before retrying.")
        super.onDestroy()
    }
}
