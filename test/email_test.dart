import 'package:flutter_test/flutter_test.dart';
import 'package:sms_forwarder/email.dart';
import 'package:sms_forwarder/store.dart';
import 'package:sms_forwarder/email_ui.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('composer directs missing SMTP settings to configuration', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: EmailComposer(
          contacts: const [
            Entry(1, 'Synthetic', '', email: 'a@example.invalid'),
          ],
          settingsLoader: () async => null,
          sender: EmailSender((_, _, _, _) async {}),
          reserve: (_) async => true,
          initialSubject: 'Subject',
          initialBody: 'Body',
        ),
      ),
    );

    await tester.tap(find.text('Send emails'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm email'), findsNothing);
    expect(find.textContaining('SMTP settings are missing'), findsOneWidget);
    await tester.tap(find.text('Configure SMTP settings'));
    await tester.pumpAndSettle();
    expect(find.text('SMTP settings'), findsOneWidget);
  });

  testWidgets('email composer back button returns to previous screen', (
    tester,
  ) async {
    final settings = MailSettings(
      host: 'smtp.example.invalid',
      port: 465,
      username: 'sender@example.invalid',
      password: 'synthetic',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => EmailComposer(
                  contacts: const [
                    Entry(1, 'Synthetic', '', email: 'a@example.invalid'),
                  ],
                  settingsLoader: () async => settings,
                  sender: EmailSender((_, _, _, _) async {}),
                  reserve: (_) async => true,
                ),
              ),
            ),
            child: const Text('Open composer'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open composer'));
    await tester.pumpAndSettle();
    expect(find.text('Email selected contacts'), findsOneWidget);

    await tester.tap(find.byKey(const Key('email-back')));
    await tester.pumpAndSettle();
    expect(find.text('Open composer'), findsOneWidget);
    expect(find.text('Email selected contacts'), findsNothing);
  });

  testWidgets('email composer preloads template subject and body', (
    tester,
  ) async {
    final settings = MailSettings(
      host: 'smtp.example.invalid',
      port: 465,
      username: 'sender@example.invalid',
      password: 'synthetic',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EmailComposer(
          contacts: const [
            Entry(1, 'Synthetic', '', email: 'a@example.invalid'),
          ],
          settingsLoader: () async => settings,
          sender: EmailSender((_, _, _, _) async {}),
          reserve: (_) async => true,
          initialSubject: 'Template subject',
          initialBody: 'Template body',
        ),
      ),
    );

    expect(find.text('Template subject'), findsOneWidget);
    expect(find.text('Template body'), findsOneWidget);
  });

  testWidgets('email composer sends the selected recipients separately', (
    tester,
  ) async {
    final sent = <String>[];
    final logged = <String>[];
    final settings = MailSettings(
      host: 'smtp.example.invalid',
      port: 465,
      username: 'sender@example.invalid',
      password: 'synthetic',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EmailComposer(
          contacts: const [
            Entry(1, 'First', '', email: 'first@example.invalid'),
            Entry(2, 'Second', '', email: 'second@example.invalid'),
            Entry(3, 'Invalid', '', email: 'invalid'),
          ],
          settingsLoader: () async => settings,
          sender: EmailSender((_, address, _, _) async {
            sent.add(address);
          }),
          reserve: (_) async => true,
          onSendAttempt: (_, _, _, status) async {
            logged.add(status);
          },
          initialSubject: 'Template subject',
          initialBody: 'Template body',
        ),
      ),
    );

    await tester.tap(find.text('Send emails').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('First: first@example.invalid'), findsOneWidget);
    expect(
      find.textContaining('Second: second@example.invalid'),
      findsOneWidget,
    );
    expect(find.textContaining('Invalid'), findsNothing);

    await tester.tap(find.text('Send emails').last);
    await tester.pumpAndSettle();

    expect(sent, ['first@example.invalid', 'second@example.invalid']);
    expect(logged, ['Accepted by SMTP server', 'Accepted by SMTP server']);
    expect(find.textContaining('2 accepted'), findsOneWidget);
  });

  testWidgets('email review requires explicit confirmation before transport', (
    tester,
  ) async {
    var calls = 0;
    String? sentSubject;
    String? sentBody;
    String? loggedStatus;
    final c = MailSettings(
      host: 'smtp.example.invalid',
      port: 465,
      username: 'sender@example.invalid',
      password: 'synthetic',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: EmailComposer(
          contacts: const [
            Entry(1, 'Synthetic', '', email: 'a@example.invalid'),
          ],
          settingsLoader: () async => c,
          sender: EmailSender((_, _, subject, body) async {
            calls++;
            sentSubject = subject;
            sentBody = body;
          }),
          reserve: (_) async => true,
          onSendAttempt: (_, _, _, status) async {
            loggedStatus = status;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('email-subject')), 'Subject');
    await tester.enterText(find.byKey(const Key('email-body')), 'Body');
    await tester.tap(find.text('Send emails'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(find.textContaining('400'), findsWidgets);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Send emails').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send emails').last);
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(sentSubject, 'Subject');
    expect(sentBody, 'Body');
    expect(loggedStatus, 'Accepted by SMTP server');
    expect(find.textContaining('accepted'), findsWidgets);
  });
  test('SMTP configuration requires TLS and certificate checking', () {
    for (final port in [465, 587, 2525]) {
      final c = MailSettings(
        host: 'smtp.example.invalid',
        port: port,
        username: 'sender@example.invalid',
        password: 'synthetic',
      );
      final server = c.server();
      expect(server.ssl, port == 465);
      expect(server.allowInsecure, false);
      expect(server.ignoreBadCertificate, false);
    }
    expect(
      () => MailSettings(
        host: 'smtp.example.invalid',
        port: 25,
        username: 'sender@example.invalid',
        password: 'synthetic',
      ).server(),
      throwsFormatException,
    );
    expect(
      () => MailSettings(
        host: '',
        port: 465,
        username: 'sender@example.invalid',
        password: 'synthetic',
      ).server(),
      throwsFormatException,
    );
  });
  test('no-phone recipients are eligible; addresses are deduplicated', () {
    final list = emailRecipients([
      const Entry(1, 'Synthetic', '', email: 'student@example.invalid'),
      const Entry(2, 'Synthetic', '', email: 'student@example.invalid'),
      const Entry(3, 'Synthetic', '', email: 'invalid'),
    ]);
    expect(list.length, 1);
    expect(list.single.email, 'student@example.invalid');
  });
  test(
    'no message is sent without confirmation and each recipient is separate',
    () async {
      final sent = <String>[];
      final send = EmailSender((settings, address, subject, body) async {
        sent.add(address);
      });
      final c = MailSettings(
        host: 'smtp.example.invalid',
        port: 465,
        username: 'sender@example.invalid',
        password: 'synthetic',
      );
      final list = [
        const Entry(1, 'Synthetic', '', email: 'a@example.invalid'),
        const Entry(2, 'Synthetic', '', email: 'b@example.invalid'),
      ];
      await send.sendConfirmed(
        false,
        c,
        list,
        'Subject',
        'Body',
        () async => true,
      );
      expect(sent, isEmpty);
      await send.sendConfirmed(
        true,
        c,
        list,
        'Subject',
        'Body',
        () async => true,
      );
      expect(sent, ['a@example.invalid', 'b@example.invalid']);
    },
  );
  test('SMTP failures are returned per recipient', () async {
    final send = EmailSender((_, _, _, _) async {
      throw Exception('synthetic SMTP failure');
    });
    final config = MailSettings(
      host: 'smtp.example.invalid',
      port: 465,
      username: 'sender@example.invalid',
      password: 'synthetic',
    );
    final results = await send.sendConfirmed(
      true,
      config,
      const [Entry(1, 'Synthetic', '', email: 'a@example.invalid')],
      'Subject',
      'Body',
      () async => true,
    );

    expect(results, hasLength(1));
    expect(results.single.accepted, isFalse);
    expect(results.single.status, contains('synthetic SMTP failure'));
  });
  test(
    'composed message has exactly one recipient and no copied addresses',
    () {
      final config = MailSettings(
        host: 'smtp.example.invalid',
        port: 465,
        username: 'sender@example.invalid',
        password: 'synthetic',
      );
      final message = makeEmail(config, 'a@example.invalid', 'Subject', 'Body');
      expect(message.recipients.length, 1);
      expect(message.subject, 'Subject');
      expect(message.text, 'Body');
      expect(message.ccRecipients, isEmpty);
      expect(message.bccRecipients, isEmpty);
    },
  );
}
