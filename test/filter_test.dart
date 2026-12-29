import 'package:flutter_test/flutter_test.dart';
import 'package:sms_forwarder/store.dart';
import 'package:sms_forwarder/student_filters.dart';
import 'package:sms_forwarder/main.dart';
import 'package:material_ui/material_ui.dart';

class FilterStore implements Store {
  @override
  Future<List<Entry>> list(String table) async => table == 'contacts'
      ? [
          const Entry(1, 'Synthetic A', '', class1: 'Art', country: 'Myanmar'),
          const Entry(2, 'Synthetic B', '', class3: 'Science', country: ''),
        ]
      : [];
  @override
  Future<void> save(String table, Entry entry) async {}
  @override
  Future<void> delete(String table, int id) async {}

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
  testWidgets('contacts list can filter by joined class', (tester) async {
    await tester.pumpWidget(SmsApp(store: FilterStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contacts'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('class-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Science').last);
    await tester.pumpAndSettle();
    expect(find.text('Synthetic A'), findsNothing);
    expect(find.text('Synthetic B'), findsOneWidget);
  });
  test('filters match any class slot and explicit country only', () {
    const student = Entry(
      1,
      'Synthetic',
      '',
      class1: 'Art',
      class2: 'Math',
      class3: 'Science',
      country: 'Myanmar',
    );
    expect(
      matchesStudent(student, joinedClass: 'Science', country: 'Myanmar'),
      isTrue,
    );
    expect(
      matchesStudent(student, joinedClass: 'Math', country: 'Foreign'),
      isFalse,
    );
    expect(
      matchesStudent(
        const Entry(2, 'Synthetic', '', country: ''),
        country: 'Unknown',
      ),
      isTrue,
    );
  });
  test('phone types examine both phone fields and distinguish missing from invalid', () {
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '', phone2: '09123456789'),
        phoneType: 'Has phone',
      ),
      isTrue,
    );
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '', phone2: 'bad'),
        phoneType: 'Invalid phone',
      ),
      isTrue,
    );
    expect(
      matchesStudent(const Entry(1, 'Synthetic', ''), phoneType: 'No phone'),
      isTrue,
    );
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '', phone2: 'bad'),
        phoneType: 'No phone',
      ),
      isFalse,
    );
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '', sourcePhone: '123'),
        phoneType: 'Unconfirmed source phone',
      ),
      isTrue,
    );
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '', sourcePhone: '123'),
        phoneType: 'No phone',
      ),
      isFalse,
    );
  });
  test('country filters use phone formats before explicit country', () {
    expect(
      matchesStudent(
        const Entry(1, 'Synthetic', '09212345678', country: 'Foreign'),
        country: 'Myanmar',
      ),
      isTrue,
    );
    expect(
      matchesStudent(
        const Entry(2, 'Synthetic', '+65 91830756', country: 'Myanmar'),
        country: 'Foreign',
      ),
      isTrue,
    );
    expect(
      matchesStudent(
        const Entry(3, 'Synthetic', '+1 202-555-0100'),
        country: 'Foreign',
      ),
      isTrue,
    );
  });
  test(
    'source classes and source operator filter without inferring country',
    () {
      const student = Entry(
        1,
        'Synthetic',
        '',
        classes: ['A', 'B', 'C', 'D'],
        operatorLabel: 'Foreign',
      );
      expect(
        matchesStudent(
          student,
          joinedClass: 'D',
          operatorLabel: 'Foreign',
          country: 'Unknown',
        ),
        isTrue,
      );
      expect(
        matchesStudent(student, operatorLabel: 'Foreign', country: 'Foreign'),
        isFalse,
      );
      expect(matchesStudent(student, operatorLabel: 'Unknown'), isFalse);
    },
  );
}
