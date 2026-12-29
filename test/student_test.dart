import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sms_forwarder/main.dart';
import 'package:sms_forwarder/store.dart';

class StudentMemoryStore implements Store {
  final data = <String, List<Entry>>{'contacts': [], 'templates': []};
  @override
  Future<List<Entry>> list(String table) async => List.of(data[table]!);
  @override
  Future<void> save(String table, Entry entry) async {
    final list = data[table]!;
    if (entry.id == null) {
      list.add(entry.withId(list.length + 1));
    } else {
      list[list.indexWhere((e) => e.id == entry.id)] = entry;
    }
  }

  @override
  Future<void> delete(String table, int id) async =>
      data[table]!.removeWhere((e) => e.id == id);

  @override
  Future<int> populatePhone1FromSourcePhones() async => 0;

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

  @override
  Future<void> deleteSentLog(int id) async {}
}

void main() {
  testWidgets(
    'confirmation and results cover each exact normalized number and suppress duplicates per student',
    (tester) async {
      final store = StudentMemoryStore();
      await store.save(
        'contacts',
        const Entry(null, 'Both', '09 123-4567', phone2: '0987654321'),
      );
      await store.save(
        'contacts',
        const Entry(null, 'Second only', '', phone2: '0976543210'),
      );
      await store.save('contacts', const Entry(null, 'Legacy', '0965432109'));
      await store.save(
        'contacts',
        const Entry(null, 'Duplicate', '09 123-4567', phone2: '091234567'),
      );
      await store.save('templates', const Entry(null, 'Greeting', 'Hello'));
      final calls = <MethodCall>[];
      const channel = MethodChannel('sms_forwarder/sms');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            if ((call.arguments as Map)['phone'] == '0987654321') {
              throw PlatformException(code: 'failed', message: 'Failed');
            }
            return {'detail': 'Sent to carrier'};
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await tester.pumpWidget(SmsApp(store: store));
      await tester.pumpAndSettle();
      for (final name in ['Both', 'Second only', 'Legacy', 'Duplicate']) {
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byType(DropdownButton<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Greeting').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Review and send'), 200);
      await tester.tap(find.text('Review and send'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      for (final number in [
        '091234567',
        '0987654321',
        '0976543210',
        '0965432109',
      ]) {
        expect(find.textContaining(number), findsWidgets);
      }
      expect(find.textContaining('Duplicate number'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('Review and send'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send now'));
      await tester.pumpAndSettle();
      expect(calls.map((c) => (c.arguments as Map)['phone']).toList(), [
        '091234567',
        '0987654321',
        '0976543210',
        '0965432109',
        '091234567',
      ]);
      await tester.scrollUntilVisible(
        find.textContaining('Both: 0987654321: Failed'),
        300,
      );
      expect(find.textContaining('Both: 0987654321: Failed'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Second only: 0976543210: Sent to carrier'),
        200,
      );
      expect(
        find.textContaining('Second only: 0976543210: Sent to carrier'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Other operator sends only the foreign number for a mixed contact',
    (tester) async {
      final store = StudentMemoryStore();
      await store.save(
        'contacts',
        const Entry(
          null,
          'Mixed contact',
          '09123456789',
          phone2: '+65 91830756',
        ),
      );
      await store.save('templates', const Entry(null, 'Greeting', 'Hello'));
      final calls = <MethodCall>[];
      const channel = MethodChannel('sms_forwarder/sms');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'subscriptions') return [];
            calls.add(call);
            return {'detail': 'Sent to carrier'};
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      await tester.pumpWidget(SmsApp(store: store));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Student List & Select'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('All Class Types').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('Phone 1: 09123456789'), findsNothing);
      expect(find.textContaining('Phone 2: +65 91830756'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send').first);
      await tester.pumpAndSettle();

      expect(find.textContaining('09123456789'), findsNothing);
      expect(find.textContaining('+6591830756'), findsOneWidget);
      await tester.tap(find.text('Send now'));
      await tester.pumpAndSettle();
      expect(calls.map((call) => (call.arguments as Map)['phone']).toList(), [
        '+6591830756',
      ]);
    },
  );

  testWidgets(
    'student editor reopens all saved fields and permits selecting joined dates',
    (tester) async {
      final store = StudentMemoryStore();
      await store.save(
        'contacts',
        const Entry(
          null,
          'Learner',
          '09123456789',
          email: 'learner@example.com',
          phone2: '09876543210',
          class1: 'Math',
          date1: '2024-01-02',
          class2: 'Art',
          date2: '2024-02-03',
          class3: 'Science',
          date3: '2024-03-04',
          country: 'Myanmar',
          township: 'Yangon',
        ),
      );
      await tester.pumpWidget(SmsApp(store: store));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contacts'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      final fields = tester
          .widgetList<TextFormField>(find.byType(TextFormField))
          .toList();
      expect(fields.map((field) => field.controller!.text).toList(), [
        'Learner',
        'learner@example.com',
        '09123456789',
        '09876543210',
        'Math',
        '2024-01-02',
        'Art',
        '2024-02-03',
        'Science',
        '2024-03-04',
        'Myanmar',
        'Yangon',
        '',
        '',
      ]);
      await tester.ensureVisible(find.bySemanticsLabel('Joined Date 1'));
      await tester.tap(find.bySemanticsLabel('Joined Date 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('15').last);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      final reopened = tester
          .widgetList<TextFormField>(find.byType(TextFormField))
          .toList();
      expect(reopened[5].controller!.text, '2024-01-15');
      expect(reopened[7].controller!.text, '2024-02-03');
      expect(reopened[9].controller!.text, '2024-03-04');
    },
  );

  testWidgets(
    'student requires a name but may have no phone; invalid optional phone is rejected',
    (tester) async {
      final store = StudentMemoryStore();
      await tester.pumpWidget(SmsApp(store: store));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contacts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add contact'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a name'), findsOneWidget);
      expect(find.text('Enter at least one phone number'), findsNothing);
      await tester.enterText(find.bySemanticsLabel('Name'), 'Student');
      await tester.enterText(find.bySemanticsLabel('Phone Number 2'), 'bad');
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid phone number'), findsOneWidget);
      await tester.enterText(
        find.bySemanticsLabel('Phone Number 2'),
        '09123456789',
      );
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Student'), findsOneWidget);
    },
  );
}
