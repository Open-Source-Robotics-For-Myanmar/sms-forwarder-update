import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sms_forwarder/store.dart';
import 'package:sms_forwarder/student_editor.dart';

void main() {
  sqfliteFfiInit(); databaseFactory = databaseFactoryFfi;
  testWidgets('imported class list date address and raw details survive editor save and reopen', (tester) async {
    final store = await tester.runAsync(() => SqlStore.openPath(inMemoryDatabasePath));
    expect(store, isNotNull);
    addTearDown(store!.db.close);
    final data = jsonEncode({'format':1,'workbook':'synthetic','sheet':'s','records':[{'row':3,'name':'Synthetic','email':'','operator':'Foreign','classes':['A','B','C','D'],'raw':[{'column':5,'type':'s','value':'ambiguous date'},{'column':24,'type':'s','value':'Synthetic address'},{'column':25,'type':'s','value':'Synthetic education'}]}]});
    await tester.runAsync(() => store.importStudents(data));
    var entry = (await tester.runAsync(() => store.list('contacts')) )!.single;
    Entry? saved;
    Widget page(Entry item) => MaterialApp(home: Builder(builder: (context) => Scaffold(body: TextButton(onPressed: () async { saved = await Navigator.push<Entry>(context, MaterialPageRoute(builder: (_) => StudentEditor(entry:item))); }, child: const Text('Edit synthetic')))));
    await tester.pumpWidget(page(entry));
    await tester.tap(find.text('Edit synthetic')); await tester.pumpAndSettle();
    expect(find.textContaining('A, B, C, D'), findsOneWidget);
    expect(tester.widgetList<TextFormField>(find.byType(TextFormField)).toList()[12].controller!.text, 'ambiguous date');
    expect(tester.widgetList<TextFormField>(find.byType(TextFormField)).toList()[13].controller!.text, 'Synthetic address');
    await tester.ensureVisible(find.text('Source details')); await tester.tap(find.text('Source details')); await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Synthetic education'));
    expect(find.textContaining('Synthetic education'), findsOneWidget);
    await tester.ensureVisible(find.text('Save')); await tester.tap(find.text('Save')); await tester.pumpAndSettle();
    await tester.runAsync(() => store.save('contacts', saved!));
    entry = (await tester.runAsync(() => store.list('contacts')) )!.single;
    expect(entry.joinDate, 'ambiguous date'); expect(entry.address, 'Synthetic address'); expect(entry.classes, ['A','B','C','D']);
    await tester.pumpWidget(page(entry));
    await tester.tap(find.text('Edit synthetic')); await tester.pumpAndSettle();
    expect(tester.widgetList<TextFormField>(find.byType(TextFormField)).toList()[13].controller!.text, 'Synthetic address');
  });
}
