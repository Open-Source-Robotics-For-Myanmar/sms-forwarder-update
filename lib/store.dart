import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'validation.dart';

class Entry {
  const Entry(
    this.id,
    this.name,
    this.value, {
    this.email = '',
    this.phone2 = '',
    this.class1 = '',
    this.date1 = '',
    this.class2 = '',
    this.date2 = '',
    this.class3 = '',
    this.date3 = '',
    this.country = '',
    this.township = '',
    this.classes = const [],
    this.operatorLabel = '',
    this.sourcePhone = '',
    this.joinDate = '',
    this.address = '',
    this.sourceRaw = '',
  });

  final int? id;
  final String name;
  final String value;
  final String email,
      phone2,
      class1,
      date1,
      class2,
      date2,
      class3,
      date3,
      country,
      township;
  final List<String> classes;
  final String operatorLabel;
  final String sourcePhone;
  final String joinDate, address, sourceRaw;

  Entry withId(int id) => Entry(
    id,
    name,
    value,
    email: email,
    phone2: phone2,
    class1: class1,
    date1: date1,
    class2: class2,
    date2: date2,
    class3: class3,
    date3: date3,
    country: country,
    township: township,
    classes: classes,
    operatorLabel: operatorLabel,
    sourcePhone: sourcePhone,
    joinDate: joinDate,
    address: address,
    sourceRaw: sourceRaw,
  );
}

class SentLogRecord {
  const SentLogRecord({
    required this.id,
    required this.recipientName,
    required this.address,
    required this.body,
    required this.status,
    required this.sentAtMs,
  });

  final int id;
  final String recipientName;
  final String address;
  final String body;
  final String status;
  final int sentAtMs;
}

abstract interface class Store {
  Future<List<Entry>> list(String table);
  Future<void> save(String table, Entry entry);
  Future<void> delete(String table, int id);
  Future<int> populatePhone1FromSourcePhones();
  Future<void> logSentMessage({
    required String recipientName,
    required String address,
    required String body,
    required String status,
    DateTime? timestamp,
  });
  Future<List<SentLogRecord>> listSentLogs();
  Future<void> deleteSentLog(int id);
}

class SqlStore implements Store {
  SqlStore(this.db);
  final Database db;

  static const columns = [
    'email',
    'phone2',
    'class1',
    'date1',
    'class2',
    'date2',
    'class3',
    'date3',
    'country',
    'township',
  ];

  static Future<SqlStore> open() async =>
      openPath('${await getDatabasesPath()}/sms_forwarder.db');

  static Future<SqlStore> openPath(String path) async {
    final db = await openDatabase(
      path,
      version: 6,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE contacts (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE templates (id INTEGER PRIMARY KEY, name TEXT NOT NULL, value TEXT NOT NULL)',
        );
        await _addColumns(db);
        await _addAudit(db);
        await _addEmailQuota(db);
        await _addDetails(db);
        await _addSentLogs(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _addColumns(db);
        if (oldVersion < 3) await _addAudit(db);
        if (oldVersion < 4) await _addEmailQuota(db);
        if (oldVersion < 5) await _addDetails(db);
        if (oldVersion < 6) await _addSentLogs(db);
      },
    );
    return SqlStore(db);
  }

  static Future<void> _addColumns(Database db) async {
    for (final column in columns) {
      await db.execute(
        "ALTER TABLE contacts ADD COLUMN $column TEXT NOT NULL DEFAULT ''",
      );
    }
  }

  static Future<void> _addAudit(Database db) async {
    await db.execute(
      'CREATE TABLE source_audit (workbook TEXT NOT NULL, sheet TEXT NOT NULL, source_row INTEGER NOT NULL, contact_id INTEGER, raw_json TEXT NOT NULL, classes_json TEXT NOT NULL, operator_label TEXT NOT NULL, PRIMARY KEY (workbook, sheet, source_row))',
    );
  }

  static Future<void> _addEmailQuota(Database db) async {
    await db.execute(
      'CREATE TABLE email_attempts (mailbox TEXT NOT NULL, attempted_at INTEGER NOT NULL)',
    );
    await db.execute(
      'CREATE INDEX email_attempts_idx ON email_attempts (mailbox, attempted_at)',
    );
  }

  static Future<void> _addDetails(Database db) async {
    await db.execute(
      "ALTER TABLE contacts ADD COLUMN join_date TEXT NOT NULL DEFAULT ''",
    );
    await db.execute(
      "ALTER TABLE contacts ADD COLUMN address TEXT NOT NULL DEFAULT ''",
    );
  }

  static Future<void> _addSentLogs(Database db) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS sent_logs (id INTEGER PRIMARY KEY AUTOINCREMENT, recipient_name TEXT NOT NULL, address TEXT NOT NULL, body TEXT NOT NULL, status TEXT NOT NULL, sent_at INTEGER NOT NULL)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS sent_logs_idx ON sent_logs (sent_at DESC)',
    );
  }

  @override
  Future<void> logSentMessage({
    required String recipientName,
    required String address,
    required String body,
    required String status,
    DateTime? timestamp,
  }) async {
    await db.insert('sent_logs', {
      'recipient_name': recipientName,
      'address': address,
      'body': body,
      'status': status,
      'sent_at': (timestamp ?? DateTime.now()).millisecondsSinceEpoch,
    });
  }

  @override
  Future<List<SentLogRecord>> listSentLogs() async {
    final rows = await db.query('sent_logs', orderBy: 'sent_at DESC, id DESC');
    return rows
        .map(
          (r) => SentLogRecord(
            id: r['id'] as int,
            recipientName: r['recipient_name'] as String? ?? '',
            address: r['address'] as String? ?? '',
            body: r['body'] as String? ?? '',
            status: r['status'] as String? ?? '',
            sentAtMs: r['sent_at'] as int? ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<void> deleteSentLog(int id) async {
    await db.delete('sent_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<bool> reserveEmail(String mailbox, DateTime time) async {
    final now = time.toUtc().millisecondsSinceEpoch;
    return db.transaction((txn) async {
      final key = mailbox.trim().toLowerCase();
      final count = Sqflite.firstIntValue(
        await txn.rawQuery(
          'SELECT COUNT(*) FROM email_attempts WHERE mailbox = ? AND attempted_at > ?',
          [key, now - const Duration(hours: 1).inMilliseconds],
        ),
      )!;
      if (count >= 400) return false;
      await txn.insert('email_attempts', {'mailbox': key, 'attempted_at': now});
      return true;
    });
  }

  Future<int> importStudents(String input) async {
    final doc = jsonDecode(input);
    if (doc is! Map ||
        doc['format'] != 1 ||
        doc['workbook'] is! String ||
        (doc['workbook'] as String).isEmpty ||
        doc['sheet'] is! String ||
        (doc['sheet'] as String).isEmpty ||
        doc['records'] is! List) {
      throw const FormatException('Invalid import');
    }
    return db.transaction((txn) async {
      var count = 0;
      final seen = <int>{};
      for (final item in doc['records'] as List) {
        if (item is! Map ||
            item['row'] is! int ||
            item['row'] < 1 ||
            !seen.add(item['row'] as int) ||
            item['name'] is! String ||
            item['email'] is! String ||
            item['operator'] is! String ||
            item['classes'] is! List ||
            !(item['classes'] as List).every((e) => e is String) ||
            item['raw'] is! List) {
          throw const FormatException('Invalid source record');
        }
        final number = item['row'] as int;
        final exists = await txn.query(
          'source_audit',
          columns: ['source_row'],
          where: 'workbook = ? AND sheet = ? AND source_row = ?',
          whereArgs: [doc['workbook'], doc['sheet'], number],
          limit: 1,
        );
        if (exists.isNotEmpty) continue;
        final name = item['name'] as String;
        final raw = (item['raw'] as List).whereType<Map>();
        String source(int column) {
          final cell = raw.where((c) => c['column'] == column).firstOrNull;
          return cell?['value']?.toString() ?? '';
        }

        final id = await txn.insert('contacts', {
          'name': name.trim().isEmpty ? '(Unnamed source row $number)' : name,
          'value': '',
          'email': item['email'],
          'join_date': source(5),
          'address': source(24),
        });
        await txn.insert('source_audit', {
          'workbook': doc['workbook'],
          'sheet': doc['sheet'],
          'source_row': number,
          'contact_id': id,
          'raw_json': jsonEncode(item['raw']),
          'classes_json': jsonEncode(item['classes']),
          'operator_label': item['operator'],
        });
        count++;
      }
      return count;
    });
  }

  void _check(String table) {
    if (table != 'contacts' && table != 'templates') {
      throw ArgumentError('Invalid table');
    }
  }

  @override
  Future<List<Entry>> list(String table) async {
    _check(table);
    final audits = table == 'contacts'
        ? await db.query('source_audit', where: 'contact_id IS NOT NULL')
        : <Map<String, Object?>>[];
    final byId = {for (final a in audits) a['contact_id'] as int: a};
    return (await db.query(table, orderBy: 'name COLLATE NOCASE')).map((r) {
      final audit = byId[r['id']];
      final raw = audit == null
          ? <dynamic>[]
          : jsonDecode(audit['raw_json'] as String) as List;
      final phone = raw
          .whereType<Map>()
          .where((c) => c['column'] == 18)
          .firstOrNull?['value'];
      return Entry(
        r['id'] as int,
        r['name'] as String,
        r['value'] as String,
        email: r['email'] as String? ?? '',
        phone2: r['phone2'] as String? ?? '',
        class1: r['class1'] as String? ?? '',
        date1: r['date1'] as String? ?? '',
        class2: r['class2'] as String? ?? '',
        date2: r['date2'] as String? ?? '',
        class3: r['class3'] as String? ?? '',
        date3: r['date3'] as String? ?? '',
        country: r['country'] as String? ?? '',
        township: r['township'] as String? ?? '',
        classes: audit == null
            ? const []
            : (jsonDecode(audit['classes_json'] as String) as List)
                  .cast<String>(),
        operatorLabel: audit?['operator_label'] as String? ?? '',
        sourcePhone: phone?.toString() ?? '',
        joinDate: r['join_date'] as String? ?? '',
        address: r['address'] as String? ?? '',
        sourceRaw: audit?['raw_json'] as String? ?? '',
      );
    }).toList();
  }

  @override
  Future<int> populatePhone1FromSourcePhones() async {
    final audits = await db.query(
      'source_audit',
      where: 'contact_id IS NOT NULL',
    );
    var updated = 0;
    await db.transaction((txn) async {
      for (final audit in audits) {
        final contactId = audit['contact_id'];
        if (contactId is! int) continue;
        final contactRows = await txn.query(
          'contacts',
          columns: ['value'],
          where: 'id = ?',
          whereArgs: [contactId],
          limit: 1,
        );
        if (contactRows.isEmpty ||
            (contactRows.first['value'] as String? ?? '').trim().isNotEmpty) {
          continue;
        }

        final raw = jsonDecode(audit['raw_json'] as String);
        if (raw is! List) continue;
        final source = raw
            .whereType<Map>()
            .where((cell) => cell['column'] == 18)
            .firstOrNull?['value']
            ?.toString()
            .trim();
        final phone1 = source == null ? '' : normalizeSmsPhone(source);
        if (phone1.isEmpty || !validPhone(phone1)) {
          continue;
        }

        await txn.update(
          'contacts',
          {'value': phone1},
          where: 'id = ?',
          whereArgs: [contactId],
        );
        updated++;
      }
    });
    return updated;
  }

  @override
  Future<void> save(String table, Entry entry) async {
    _check(table);
    final values = <String, Object?>{'name': entry.name, 'value': entry.value};
    if (table == 'contacts') {
      values.addAll({
        'email': entry.email,
        'phone2': entry.phone2,
        'class1': entry.class1,
        'date1': entry.date1,
        'class2': entry.class2,
        'date2': entry.date2,
        'class3': entry.class3,
        'date3': entry.date3,
        'country': entry.country,
        'township': entry.township,
        'join_date': entry.joinDate,
        'address': entry.address,
      });
    }
    if (entry.id == null) {
      final newId = await db.insert(table, values);
      if (table == 'contacts' && entry.operatorLabel.isNotEmpty) {
        await db.insert('source_audit', {
          'workbook': 'manual',
          'sheet': 'contact_$newId',
          'source_row': newId,
          'contact_id': newId,
          'raw_json': jsonEncode(
            entry.sourceRaw.isEmpty ? [] : jsonDecode(entry.sourceRaw),
          ),
          'classes_json': jsonEncode(entry.classes),
          'operator_label': entry.operatorLabel,
        });
      }
    } else {
      await db.transaction((txn) async {
        await txn.update(table, values, where: 'id = ?', whereArgs: [entry.id]);
        if (table == 'contacts') {
          final existing = await txn.query(
            'source_audit',
            where: 'contact_id = ?',
            whereArgs: [entry.id],
            limit: 1,
          );
          if (existing.isNotEmpty) {
            await txn.update(
              'source_audit',
              {
                'classes_json': jsonEncode(entry.classes),
                'operator_label': entry.operatorLabel,
                if (entry.sourceRaw.isNotEmpty) 'raw_json': entry.sourceRaw,
              },
              where: 'contact_id = ?',
              whereArgs: [entry.id],
            );
          }
        }
      });
    }
  }

  @override
  Future<void> delete(String table, int id) async {
    _check(table);
    await db.transaction((txn) async {
      if (table == 'contacts') {
        await txn.update(
          'source_audit',
          {'contact_id': null},
          where: 'contact_id = ?',
          whereArgs: [id],
        );
      }
      await txn.delete(table, where: 'id = ?', whereArgs: [id]);
    });
  }
}
