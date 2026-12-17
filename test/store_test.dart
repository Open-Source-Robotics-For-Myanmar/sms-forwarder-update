import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sms_forwarder/store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  test('version two upgrade preserves user contacts templates and unrelated history', () async {
    final dir = await Directory.systemTemp.createTemp('sms-v2-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/test.db';
    final db = await openDatabase(path, version: 2, onCreate: (db, _) async {
      await db.execute('CREATE TABLE contacts (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)');
      for (final column in SqlStore.columns) { await db.execute("ALTER TABLE contacts ADD COLUMN $column TEXT NOT NULL DEFAULT ''"); }
      await db.execute('CREATE TABLE templates (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)');
      await db.execute('CREATE TABLE unrelated_history (message TEXT NOT NULL)');
      await db.insert('contacts', {'id': 7, 'name': 'Synthetic', 'value': '1234567', 'email': 'a@example.invalid'});
      await db.insert('templates', {'id': 8, 'name': 'Synthetic template', 'value': 'body'});
      await db.insert('unrelated_history', {'message': 'preserve'});
    });
    await db.close();
    final store = await SqlStore.openPath(path);
    expect((await store.list('contacts')).single.email, 'a@example.invalid');
    expect((await store.list('templates')).single.value, 'body');
    expect((await store.db.query('unrelated_history')).single['message'], 'preserve');
    await store.db.close();
  });
  test('version one migration preserves contacts and templates then persists all student fields across reopen', () async {
    final dir = await Directory.systemTemp.createTemp('sms-store-test-');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/test.db';
    var db = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('CREATE TABLE contacts (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)');
      await db.execute('CREATE TABLE templates (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)');
      await db.insert('contacts', {'id': 7, 'name': 'Legacy', 'value': '09123456789'});
      await db.insert('templates', {'id': 8, 'name': 'Template', 'value': 'Hello'});
    });
    await db.close();
    var store = await SqlStore.openPath(path);
    var legacy = (await store.list('contacts')).single;
    expect([legacy.id, legacy.name, legacy.value], [7, 'Legacy', '09123456789']);
    final template = (await store.list('templates')).single;
    expect([template.id, template.name, template.value], [8, 'Template', 'Hello']);
    await store.save('contacts', const Entry(7, 'Student', '09123456789', email: 'student@example.com', phone2: '09876543210', class1: 'One', date1: '2024-01-02', class2: 'Two', date2: '2024-02-03', class3: 'Three', date3: '2024-03-04', country: 'Myanmar', township: 'Yangon'));
    await store.db.close();
    store = await SqlStore.openPath(path);
    legacy = (await store.list('contacts')).single;
    expect([legacy.id, legacy.name, legacy.value, legacy.email, legacy.phone2, legacy.class1, legacy.date1, legacy.class2, legacy.date2, legacy.class3, legacy.date3, legacy.country, legacy.township], [7, 'Student', '09123456789', 'student@example.com', '09876543210', 'One', '2024-01-02', 'Two', '2024-02-03', 'Three', '2024-03-04', 'Myanmar', 'Yangon']);
    expect((await store.list('templates')).single.value, 'Hello');
    await store.db.close();
  });
}
