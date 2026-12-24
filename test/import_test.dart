import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sms_forwarder/store.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  test('atomic source-row import is idempotent and preserves user records and edits', () async {
    final store = await SqlStore.openPath(inMemoryDatabasePath);
    addTearDown(store.db.close);
    await store.save('contacts', const Entry(null, 'Manual', '1234567'));
    await store.save('templates', const Entry(null, 'Template', 'Keep'));
    final input = jsonEncode({
      'format': 1,
      'workbook': 'synthetic-workbook',
      'sheet': 'synthetic-sheet',
      'records': [
        {
          'row': 3,
          'name': 'Synthetic',
          'email': 'synthetic@example.invalid',
          'classes': ['A', 'B', 'C', 'D'],
          'operator': 'Foreign',
          'raw': [
            {'column': 5, 'type': 's', 'value': '2024 / 2025'},
            {'column': 18, 'type': 'n', 'value': 123},
            {'column': 24, 'type': 's', 'value': 'Synthetic address'},
            {'column': 25, 'type': 's', 'value': 'Synthetic education'},
          ],
        },
        {
          'row': 4,
          'name': '',
          'email': '',
          'classes': [],
          'operator': '',
          'raw': [],
        },
      ],
    });
    expect(await store.importStudents(input), 2);
    var entries = await store.list('contacts');
    expect(entries.length, 3);
    final imported = entries.singleWhere((e) => e.name == 'Synthetic');
    expect(imported.classes, ['A', 'B', 'C', 'D']);
    expect(imported.operatorLabel, 'Foreign');
    expect(imported.value, '');
    expect(imported.sourcePhone, '123');
    expect(imported.joinDate, '2024 / 2025');
    expect(imported.address, 'Synthetic address');
    expect(imported.sourceRaw, contains('Synthetic education'));
    expect(imported.country, isEmpty);
    await store.save(
      'contacts',
      Entry(imported.id, 'Edited synthetic', '', email: imported.email),
    );
    expect(await store.importStudents(input), 0);
    entries = await store.list('contacts');
    expect(entries.length, 3);
    expect(entries.any((e) => e.name == 'Edited synthetic'), isTrue);
    expect((await store.list('templates')).single.value, 'Keep');
    final audits = await store.db.query('source_audit');
    expect(audits.length, 2);
    expect(jsonDecode(audits.first['raw_json'] as String), isNotNull);
  });
  test('source phone numbers fill only empty valid Phone 1 fields', () async {
    final store = await SqlStore.openPath(inMemoryDatabasePath);
    addTearDown(store.db.close);
    await store.save('contacts', const Entry(null, 'Empty', ''));
    await store.save('contacts', const Entry(null, 'Existing', '0912345678'));
    final empty = (await store.list('contacts'))
        .singleWhere((e) => e.name == 'Empty');
    final existing = (await store.list('contacts'))
        .singleWhere((e) => e.name == 'Existing');

    await store.db.insert('source_audit', {
      'workbook': 'test',
      'sheet': 'sheet',
      'source_row': 1,
      'contact_id': empty.id,
      'raw_json': jsonEncode([
        {'column': 18, 'value': '0912345678'},
      ]),
      'classes_json': '[]',
      'operator_label': '',
    });
    await store.db.insert('source_audit', {
      'workbook': 'test',
      'sheet': 'sheet',
      'source_row': 2,
      'contact_id': existing.id,
      'raw_json': jsonEncode([
        {'column': 18, 'value': '0999999999'},
      ]),
      'classes_json': '[]',
      'operator_label': '',
    });

    expect(await store.populatePhone1FromSourcePhones(), 1);
    final entries = await store.list('contacts');
    expect(entries.singleWhere((e) => e.name == 'Empty').value, '0912345678');
    expect(
      entries.singleWhere((e) => e.name == 'Existing').value,
      '0912345678',
    );
  });
  test('invalid later row rolls back the complete import', () async {
    final store = await SqlStore.openPath(inMemoryDatabasePath);
    addTearDown(store.db.close);
    final row = {
      'row': 3,
      'name': 'Synthetic',
      'email': '',
      'classes': [],
      'operator': '',
      'raw': [],
    };
    final input = jsonEncode({
      'format': 1,
      'workbook': 'synthetic',
      'sheet': 's',
      'records': [row, row],
    });
    await expectLater(store.importStudents(input), throwsFormatException);
    expect(await store.list('contacts'), isEmpty);
    expect(await store.db.query('source_audit'), isEmpty);
  });
  test(
    'email reservations persist and enforce 400 per mailbox in rolling hour',
    () async {
      final store = await SqlStore.openPath(inMemoryDatabasePath);
      addTearDown(store.db.close);
      final now = DateTime.utc(2026, 1, 1, 12);
      for (var i = 0; i < 400; i++) {
        expect(await store.reserveEmail('sender@example.invalid', now), isTrue);
      }
      expect(await store.reserveEmail('SENDER@example.invalid', now), isFalse);
      expect(await store.reserveEmail('other@example.invalid', now), isTrue);
      expect(
        await store.reserveEmail(
          'sender@example.invalid',
          now.add(const Duration(hours: 1)),
        ),
        isTrue,
      );
    },
  );
}
