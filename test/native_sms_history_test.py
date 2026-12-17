#!/usr/bin/env python3
"""Exercise read-only history channel against synthetic provider data, no device."""
from pathlib import Path
import os
import runpy
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
base = runpy.run_path(str(root / 'test/native_sms_capability_test.py'))
stubs = dict(base['STUBS'])
del stubs['history.kt']
stubs['manifest.kt'] = stubs['manifest.kt'].replace('const val SEND_SMS', 'const val READ_SMS = "android.permission.READ_SMS"; const val SEND_SMS')
stubs['content.kt'] = stubs['content.kt'].replace('    var permissionRequests = 0', '''    var permissionRequests = 0
    var allowed = false
    val contentResolver = ContentResolver()''').replace('fun checkSelfPermission(p: String) = PackageManager.PERMISSION_DENIED', 'fun checkSelfPermission(p: String) = if (allowed) PackageManager.PERMISSION_GRANTED else PackageManager.PERMISSION_DENIED')
stubs['content.kt'] += '''
class ContentResolver {
    var queries = 0
    var fail = false
    fun query(uri: Any, projection: Array<String>, selection: String, args: Array<String>, sort: String): android.database.Cursor? {
        queries++
        check(selection == "type IN (?, ?)")
        check(args.toList() == listOf("1", "2"))
        if (fail) throw IllegalStateException("private detail")
        return android.database.Cursor()
    }
}
'''
stubs['database.kt'] = '''package android.database
class Cursor : AutoCloseable {
    private var index = -1
    fun moveToNext() = ++index == 0
    fun getLong(i: Int): Long = when(i) { 0 -> 42L; 3 -> 1234L; else -> 0L }
    fun getInt(i: Int) = 1
    fun getString(i: Int) = if (i == 1) "synthetic" else "fixture"
    override fun close() = Unit
}
'''
stubs['provider.kt'] = '''package android.provider
object Telephony { object Sms {
    val CONTENT_URI = Any()
    const val THREAD_ID = "thread_id"; const val ADDRESS = "address"; const val BODY = "body"
    const val DATE = "date"; const val TYPE = "type"
} }
'''
stubs['test.kt'] = '''package com.example.sms_forwarder
import android.content.pm.PackageManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
class Result : MethodChannel.Result {
    var value: Any? = null; var code: String? = null
    override fun error(code: String, message: String?, details: Any?) { this.code = code }
    override fun success(value: Any?) { this.value = value }
    override fun notImplemented() { error("unexpected") }
}
fun main() {
    val activity = MainActivity()
    val history = HistoryHandler(activity)
    history.register(FlutterEngine())
    fun call(method: String): Result { val result = Result(); MethodChannel.handler(MethodCall(method, mapOf()), result); return result }
    check(call("permissionStatus").value == false && activity.permissionRequests == 0)
    check(call("readHistory").code == "permission_denied" && activity.contentResolver.queries == 0)
    val request = call("requestPermission")
    check(activity.permissionRequests == 1)
    history.deliverPermissionResult(202, intArrayOf(PackageManager.PERMISSION_DENIED))
    check(request.value == false && activity.contentResolver.queries == 0)
    activity.allowed = true
    val records = call("readHistory").value as List<*>
    val record = records.single() as Map<*, *>
    check(record["threadId"] == 42L && record["body"] == "fixture" && record["type"] == 1)
    activity.contentResolver.fail = true
    check(call("readHistory").code == "provider_error")
    println("PASS: history permission, denial, read-only query, mapping and provider error")
}
'''
with tempfile.TemporaryDirectory(prefix='sms-history-', dir=os.environ.get('TMPDIR')) as tmp:
    paths = []
    for name, content in stubs.items():
        path = Path(tmp) / name
        path.write_text(content)
        paths.append(str(path))
    jar = Path(tmp) / 'test.jar'
    native = root / 'android/app/src/main/kotlin/com/example/sms_forwarder'
    subprocess.run([base['KOTLINC'], '-nowarn', str(native / 'MainActivity.kt'), str(native / 'HistoryHandler.kt'), *paths, '-include-runtime', '-d', str(jar)], check=True)
    subprocess.run(['java', '-jar', str(jar)], check=True)
