import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sms_forwarder/main.dart';
import 'package:sms_forwarder/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  testWidgets('filtered imported contact shows its unconfirmed source details', (tester) async {
    final store = (await tester.runAsync(() => SqlStore.openPath(inMemoryDatabasePath)))!;
    addTearDown(store.db.close);
    final data = jsonEncode({'format': 1, 'workbook': 'synthetic', 'sheet': 'synthetic', 'records': [
      {'row': 1, 'name': 'Synthetic Student', 'email': 'synthetic@example.invalid', 'operator': 'Synthetic Operator', 'classes': ['Synthetic Class'], 'raw': [{'column': 18, 'value': '123'}]},
    ]});
    await tester.runAsync(() => store.importStudents(data));
    await tester.pumpWidget(SmsApp(store: store));
    await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds: 100)); });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('class-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic Class').last);
    await tester.pumpAndSettle();
    expect(find.text('Synthetic Student'), findsOneWidget);
    expect(find.textContaining('Source phone (unconfirmed): 123'), findsOneWidget);
    expect(find.textContaining('synthetic@example.invalid'), findsOneWidget);
    expect(find.textContaining('Synthetic Operator'), findsWidgets);
  });

  testWidgets('no matches displays counts and reset restores all contacts', (tester) async {
    final store = (await tester.runAsync(() => SqlStore.openPath(inMemoryDatabasePath)))!;
    addTearDown(store.db.close);
    final data = jsonEncode({'format': 1, 'workbook': 'synthetic', 'sheet': 'synthetic', 'records': [
      {'row': 1, 'name': 'Synthetic Student', 'email': '', 'operator': '', 'classes': ['Synthetic Class'], 'raw': []},
    ]});
    await tester.runAsync(() => store.importStudents(data));
    await tester.pumpWidget(SmsApp(store: store));
    await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds: 100)); });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('country-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Myanmar').last);
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 contacts'), findsOneWidget);
    expect(find.text('No contacts match the current filters.'), findsOneWidget);
    expect(find.text('Synthetic Student'), findsNothing);
    await tester.tap(find.text('Reset filters'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 1 contacts'), findsOneWidget);
    expect(find.text('Synthetic Student'), findsOneWidget);
  });

  testWidgets('source phone is not sent as a verified recipient', (tester) async {
    final store = (await tester.runAsync(() => SqlStore.openPath(inMemoryDatabasePath)))!;
    addTearDown(store.db.close);
    final data = jsonEncode({'format': 1, 'workbook': 'synthetic', 'sheet': 'synthetic', 'records': [
      {'row': 1, 'name': 'Synthetic Student', 'email': '', 'operator': '', 'classes': [], 'raw': [{'column': 18, 'value': '123456789'}]},
    ]});
    await tester.runAsync(() async {
      await store.importStudents(data);
      await store.save('templates', const Entry(null, 'Synthetic Template', 'Synthetic Message'));
    });
    var calls = 0;
    const channel = MethodChannel('sms_forwarder/sms');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async { calls++; return {}; });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(SmsApp(store: store));
    await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds: 100)); });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic Student'));
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Synthetic Template').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Review and send'), 100);
    await tester.tap(find.text('Review and send'));
    await tester.pumpAndSettle();
    expect(find.text('Selected contacts have no phone numbers.'), findsOneWidget);
    expect(calls, 0);
  });
}
