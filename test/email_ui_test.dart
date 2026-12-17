import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sms_forwarder/email_ui.dart';
import 'package:sms_forwarder/main.dart';
import 'package:sms_forwarder/store.dart';

class _FakeDatabase implements Database {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSqlStore extends SqlStore {
  _TestSqlStore() : super(_FakeDatabase());

  final data = <String, List<Entry>>{'contacts': [], 'templates': []};
  int nextId = 1;

  @override
  Future<List<Entry>> list(String table) async => List.of(data[table]!);

  @override
  Future<void> save(String table, Entry entry) async {
    data[table]!.add(entry.id == null ? entry.withId(nextId++) : entry);
  }

  @override
  Future<void> delete(String table, int id) async {
    data[table]!.removeWhere((entry) => entry.id == id);
  }

  @override
  Future<void> logSentMessage({
    required String recipientName,
    required String address,
    required String body,
    required String status,
    DateTime? timestamp,
  }) async {}

  @override
  Future<List<SentLogRecord>> listSentLogs() async => [];
}

void main() {
  testWidgets('SMTP settings route provides Material localizations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = _TestSqlStore();
    await tester.pumpWidget(SmsApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SMTP settings'));
    await tester.pumpAndSettle();

    expect(find.text('SMTP settings'), findsOneWidget);
    final settingsPage = find.byType(EmailSettingsPage);
    await tester.tap(
      find.descendant(
        of: settingsPage,
        matching: find.byType(DropdownButton<int>),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('587 — STARTTLS'), findsWidgets);
  });
}
