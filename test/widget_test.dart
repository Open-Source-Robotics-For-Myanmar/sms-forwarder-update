import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sms_forwarder/main.dart';
import 'package:sms_forwarder/store.dart';

class MemoryStore implements Store {
  final data = <String, List<Entry>>{'contacts': [], 'templates': []};
  int next = 1;
  @override
  Future<List<Entry>> list(String table) async => List.of(data[table]!);
  @override
  Future<void> save(String table, Entry entry) async {
    final items = data[table]!;
    if (entry.id == null) {
      items.add(Entry(next++, entry.name, entry.value));
    } else {
      final index = items.indexWhere((e) => e.id == entry.id);
      items[index] = entry;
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
    'history reports empty data then refreshes after resume and provider errors',
    (tester) async {
      var reads = 0;
      const channel = MethodChannel('sms_forwarder/history');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'permissionStatus') return true;
            if (call.method == 'readHistory') {
              reads++;
              if (reads == 1) return [];
              throw PlatformException(code: 'provider_error');
            }
            throw StateError('Unexpected method');
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await tester.pumpWidget(SmsApp(store: MemoryStore()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('No inbox or sent SMS found.'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.textContaining('Unable to read SMS history'), findsOneWidget);
    },
  );

  testWidgets('granting history permission loads without changing SMS role', (
    tester,
  ) async {
    var allowed = false;
    final calls = <String>[];
    const channel = MethodChannel('sms_forwarder/history');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'permissionStatus') return allowed;
          if (call.method == 'requestPermission') {
            allowed = true;
            return true;
          }
          if (call.method == 'readHistory') return [];
          throw StateError('Unexpected method');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await tester.pumpWidget(SmsApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Allow SMS history'));
    await tester.pumpAndSettle();
    expect(calls, [
      'permissionStatus',
      'requestPermission',
      'permissionStatus',
      'readHistory',
    ]);
    expect(find.text('No inbox or sent SMS found.'), findsOneWidget);
  });

  testWidgets('revoking history permission closes the open conversation', (
    tester,
  ) async {
    var allowed = true;
    const channel = MethodChannel('sms_forwarder/history');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'permissionStatus') return allowed;
          if (call.method == 'readHistory') {
            return [
              {
                'threadId': 1,
                'address': '111',
                'body': 'Fixture',
                'date': 1000,
                'type': 1,
              },
            ];
          }
          throw StateError('Unexpected method');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await tester.pumpWidget(SmsApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('111'));
    await tester.pumpAndSettle();
    allowed = false;
    await tester.tap(find.byTooltip('Refresh history'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture'), findsNothing);
    expect(find.byTooltip('Back to conversations'), findsNothing);
    expect(find.text('Allow SMS history'), findsOneWidget);
  });

  testWidgets('history groups provider records by thread and opens messages', (
    tester,
  ) async {
    const channel = MethodChannel('sms_forwarder/history');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'permissionStatus') return true;
          if (call.method == 'readHistory') {
            return [
              {
                'threadId': 1,
                'address': '111',
                'body': 'Older',
                'date': 1000,
                'type': 1,
              },
              {
                'threadId': 2,
                'address': '222',
                'body': 'Other',
                'date': 2000,
                'type': 1,
              },
              {
                'threadId': 1,
                'address': '111',
                'body': 'Latest',
                'date': 3000,
                'type': 2,
              },
            ];
          }
          throw StateError('Unexpected method');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await tester.pumpWidget(SmsApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('111'), findsOneWidget);
    expect(find.text('222'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Older'), findsNothing);
    await tester.tap(find.text('111'));
    await tester.pumpAndSettle();
    expect(find.text('Older'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.textContaining('Sent'), findsOneWidget);
  });

  testWidgets('history asks for explicit permission before reading', (
    tester,
  ) async {
    final calls = <String>[];
    const channel = MethodChannel('sms_forwarder/history');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'permissionStatus') return false;
          if (call.method == 'requestPermission') return false;
          throw StateError('Unexpected read');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await tester.pumpWidget(SmsApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(calls, ['permissionStatus']);
    expect(find.text('Allow SMS history'), findsOneWidget);
    await tester.tap(find.text('Allow SMS history'));
    await tester.pumpAndSettle();
    expect(calls, ['permissionStatus', 'requestPermission']);
    expect(find.textContaining('permission denied'), findsOneWidget);
  });

  testWidgets('contact can be added and appears in the list', (tester) async {
    await tester.pumpWidget(SmsApp(store: MemoryStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add contact'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Name'), 'Mya');
    await tester.enterText(
      find.bySemanticsLabel('Phone Number 1'),
      '09123456789',
    );
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Mya'), findsOneWidget);
  });

  testWidgets('send needs confirmation and shows the sent result', (
    tester,
  ) async {
    final store = MemoryStore();
    await store.save('contacts', const Entry(null, 'Mya', '+959123456789'));
    await store.save('templates', const Entry(null, 'Greeting', 'Hello'));
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('sms_forwarder/sms'), (
          call,
        ) async {
          calls.add(call);
          return {'status': 'sent', 'detail': 'Sent to carrier'};
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('sms_forwarder/sms'),
            null,
          ),
    );
    await tester.pumpWidget(SmsApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mya'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Greeting').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review and send'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.textContaining('Hello'), findsWidgets);
    await tester.tap(find.text('Send now'));
    await tester.pumpAndSettle();
    expect(calls.length, 1);
    expect(find.textContaining('Sent to carrier'), findsOneWidget);
  });

  testWidgets('permission denial stops the batch and is visible', (
    tester,
  ) async {
    final store = MemoryStore();
    await store.save('contacts', const Entry(null, 'Mya', '09123456789'));
    await store.save('contacts', const Entry(null, 'Aye', '09123456780'));
    await store.save('templates', const Entry(null, 'Greeting', 'Hello'));
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('sms_forwarder/sms'), (
          call,
        ) async {
          calls++;
          throw PlatformException(
            code: 'permission_denied',
            message: 'SMS permission denied',
          );
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('sms_forwarder/sms'),
            null,
          ),
    );
    await tester.pumpWidget(SmsApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mya'));
    await tester.tap(find.text('Aye'));
    await tester.tap(find.byType(DropdownButton<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Greeting').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review and send'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send now'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.textContaining('SMS permission denied'), findsWidgets);
    await tester.scrollUntilVisible(
      find.textContaining('Aye: 09123456780: Not attempted'),
      200,
    );
    expect(
      find.textContaining('Aye: 09123456780: Not attempted'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(
      find.textContaining('remaining recipients were not attempted'),
      200,
    );
    expect(
      find.textContaining('remaining recipients were not attempted'),
      findsOneWidget,
    );
  });

  testWidgets('template can be edited and deleted after confirmation', (
    tester,
  ) async {
    final store = MemoryStore();
    await store.save('templates', const Entry(null, 'Greeting', 'Hello'));
    await tester.pumpWidget(SmsApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Templates'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Message'), 'Updated message');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Updated message'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Greeting'), findsNothing);
  });
}
