#!/usr/bin/env python3
"""Exercise the real native method-channel handler with isolated Android stubs.

Run with: python3 test/native_sms_capability_test.py
No Android device, permission grant, database or SMS is used.
"""
from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
KOTLINC = '/home/mr_robot/.android-studio/plugins/Kotlin/kotlinc/bin/kotlinc'
STUBS = {
    'history.kt': '''package com.example.sms_forwarder
import io.flutter.embedding.engine.FlutterEngine
class HistoryHandler(activity: MainActivity) {
    fun register(engine: FlutterEngine) = Unit
    fun deliverPermissionResult(code: Int, results: IntArray) = Unit
    fun dispose() = Unit
}
''',
    'manifest.kt': '''package android
object Manifest { object permission { const val SEND_SMS = "android.permission.SEND_SMS" } }
''',
    'app.kt': '''package android.app
import android.content.Context
import android.content.Intent
open class Activity : Context() { companion object { const val RESULT_OK = -1 } }
class PendingIntent { companion object {
    const val FLAG_UPDATE_CURRENT = 1; const val FLAG_IMMUTABLE = 2
    fun getBroadcast(c: Context, n: Int, i: Intent, flags: Int) = PendingIntent()
} }
''',
    'content.kt': '''package android.content
import android.content.pm.PackageManager
import android.telephony.TelephonyManager
open class Context {
    val packageManager = PackageManager()
    val telephony = TelephonyManager()
    var permissionRequests = 0
    val packageName = "com.example.sms_forwarder"
    fun <T> getSystemService(c: Class<T>): T = if (c == TelephonyManager::class.java) c.cast(telephony)!! else error("unexpected service")
    fun checkSelfPermission(p: String) = PackageManager.PERMISSION_DENIED
    fun requestPermissions(p: Array<String>, code: Int) { permissionRequests++ }
    fun registerReceiver(r: BroadcastReceiver, f: IntentFilter) = Unit
    fun registerReceiver(r: BroadcastReceiver, f: IntentFilter, flags: Int) = Unit
    fun unregisterReceiver(r: BroadcastReceiver) = Unit
    companion object { const val RECEIVER_NOT_EXPORTED = 1 }
}
abstract class BroadcastReceiver { val resultCode = -1; abstract fun onReceive(context: Context, intent: Intent) }
class Intent(action: String) { fun getIntExtra(key: String, default: Int) = default; fun setPackage(s: String) = this; fun putExtra(key: String, value: Int) = this }
class IntentFilter(s: String)
''',
    'pm.kt': '''package android.content.pm
class PackageManager {
    var features = setOf<String>()
    fun hasSystemFeature(f: String) = features.contains(f)
    companion object {
        const val FEATURE_TELEPHONY = "android.hardware.telephony"
        const val FEATURE_TELEPHONY_MESSAGING = "android.hardware.telephony.messaging"
        const val PERMISSION_GRANTED = 0; const val PERMISSION_DENIED = -1
    }
}
''',
    'os.kt': '''package android.os
object Build { object VERSION { var SDK_INT = 34 }; object VERSION_CODES { const val S = 31; const val TIRAMISU = 33; const val VANILLA_ICE_CREAM = 35 } }
class Looper { companion object { fun getMainLooper() = Looper() } }
class Handler(l: Looper) { fun removeCallbacks(r: Runnable) = Unit; fun postDelayed(r: Runnable, delay: Long) = true }
''',
    'telephony.kt': '''package android.telephony
import android.app.PendingIntent
class TelephonyManager {
    var capable = true; var broken = false
    val isSmsCapable get(): Boolean { if (broken) throw IllegalStateException("unavailable"); return capable }
    val isDeviceSmsCapable get(): Boolean { if (broken) throw IllegalStateException("unavailable"); return capable }
}
class SmsManager {
    fun divideMessage(m: String) = arrayListOf(m)
    fun sendMultipartTextMessage(p: String?, s: String?, parts: ArrayList<String>, intents: ArrayList<PendingIntent>, d: Any?) { error("SMS send must not be called") }
    companion object { fun getDefault() = SmsManager() }
}
''',
    'flutter.kt': '''package io.flutter.embedding.android
import android.app.Activity
import io.flutter.embedding.engine.FlutterEngine
open class FlutterActivity : Activity() {
    open fun configureFlutterEngine(flutterEngine: FlutterEngine) = Unit
    open fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) = Unit
    open fun onDestroy() = Unit
}
''',
    'engine.kt': '''package io.flutter.embedding.engine
class FlutterEngine { val dartExecutor = Executor(); class Executor { val binaryMessenger = Any() } }
''',
    'channel.kt': '''package io.flutter.plugin.common
class MethodCall(val method: String, val args: Map<String, String>) { @Suppress("UNCHECKED_CAST") fun <T> argument(s: String): T? = args[s] as T? }
class MethodChannel(m: Any, n: String) {
    interface Result { fun error(code: String, message: String?, details: Any?); fun success(value: Any?); fun notImplemented() }
    fun setMethodCallHandler(h: (MethodCall, Result) -> Unit) { handler = h }
    companion object { lateinit var handler: (MethodCall, Result) -> Unit }
}
''',
    'test.kt': '''package com.example.sms_forwarder
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
class Result : MethodChannel.Result {
    var code: String? = null
    override fun error(code: String, message: String?, details: Any?) { this.code = code }
    override fun success(value: Any?) { error("unexpected success") }
    override fun notImplemented() { error("unexpected notImplemented") }
}
fun main() {
    Build.VERSION.SDK_INT = 34
    val activity = MainActivity()
    activity.packageManager.features = setOf(PackageManager.FEATURE_TELEPHONY, "android.hardware.telephony.gsm")
    activity.telephony.capable = true
    activity.configureFlutterEngine(FlutterEngine())
    val result = Result()
    MethodChannel.handler(MethodCall("send", mapOf("phone" to "1234567890", "message" to "test")), result)
    check(result.code == null && activity.permissionRequests == 1) {
        "API 34 with telephony+gsm, no messaging feature and SMS capability should request permission; got error=${result.code}, requests=${activity.permissionRequests}"
    }
    activity.onRequestPermissionsResult(201, arrayOf("android.permission.SEND_SMS"), intArrayOf(PackageManager.PERMISSION_DENIED))
    check(result.code == "permission_denied") { "permission denial must not send SMS" }
    for (sdk in listOf(24, 34, 35)) {
        Build.VERSION.SDK_INT = sdk
        val unsupported = MainActivity()
        unsupported.packageManager.features = setOf(PackageManager.FEATURE_TELEPHONY)
        unsupported.telephony.capable = false
        unsupported.configureFlutterEngine(FlutterEngine())
        val unsupportedResult = Result()
        MethodChannel.handler(MethodCall("send", mapOf("phone" to "1234567890", "message" to "test")), unsupportedResult)
        check(unsupportedResult.code == "unsupported" && unsupported.permissionRequests == 0) { "SMS-incapable API $sdk must be rejected" }
    }
    val noTelephony = MainActivity()
    noTelephony.configureFlutterEngine(FlutterEngine())
    val noTelephonyResult = Result()
    MethodChannel.handler(MethodCall("send", mapOf("phone" to "1234567890", "message" to "test")), noTelephonyResult)
    check(noTelephonyResult.code == "unsupported" && noTelephony.permissionRequests == 0) { "No telephony must be rejected" }
    val broken = MainActivity()
    broken.packageManager.features = setOf(PackageManager.FEATURE_TELEPHONY)
    broken.telephony.broken = true
    broken.configureFlutterEngine(FlutterEngine())
    val brokenResult = Result()
    MethodChannel.handler(MethodCall("send", mapOf("phone" to "1234567890", "message" to "test")), brokenResult)
    check(brokenResult.code == "unsupported" && broken.permissionRequests == 0) { "Capability errors must fail closed" }
    println("PASS: missing messaging feature reaches permission; denial does not send; unsupported and capability failure paths reject")
}
''',
}
with tempfile.TemporaryDirectory(prefix='sms-capability-', dir=os.environ.get('TMPDIR')) as tmp:
    directory = Path(tmp)
    paths = []
    for name, content in STUBS.items():
        path = directory / name
        path.write_text(content)
        paths.append(str(path))
    jar = directory / 'test.jar'
    source = ROOT / 'android/app/src/main/kotlin/com/example/sms_forwarder/MainActivity.kt'
    subprocess.run([KOTLINC, '-nowarn', str(source), *paths, '-include-runtime', '-d', str(jar)], check=True)
    subprocess.run(['java', '-jar', str(jar)], check=True)
