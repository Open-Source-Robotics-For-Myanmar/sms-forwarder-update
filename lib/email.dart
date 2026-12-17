import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mailer/mailer.dart' as mailer;
import 'package:mailer/smtp_server.dart';

import 'store.dart';

bool validEmail(String value) =>
    RegExp(r'^[^\s@<>(),;:]+@[^\s@<>(),;:]+\.[^\s@<>(),;:]+$')
        .hasMatch(value.trim());

class MailSettings {
  const MailSettings({
    required this.host,
    required this.port,
    required this.username,
    required this.password,
  });

  final String host, username, password;
  final int port;

  SmtpServer server() {
    if (!RegExp(r'^[A-Za-z0-9.-]+$').hasMatch(host) ||
        host.startsWith('.') ||
        host.endsWith('.') ||
        !validEmail(username) ||
        password.isEmpty ||
        ![465, 587, 2525].contains(port)) {
      throw const FormatException('Invalid SMTP settings');
    }
    return SmtpServer(
      host,
      port: port,
      ssl: port == 465,
      allowInsecure: false,
      ignoreBadCertificate: false,
      username: username,
      password: password,
    );
  }

  String encode() => jsonEncode({
    'host': host,
    'port': port,
    'username': username,
    'password': password,
  });

  static MailSettings decode(String input) {
    final m = jsonDecode(input) as Map<String, dynamic>;
    final settings = MailSettings(
      host: m['host'] as String,
      port: m['port'] as int,
      username: m['username'] as String,
      password: m['password'] as String,
    );
    settings.server();
    return settings;
  }
}

class MailSettingsStore {
  const MailSettingsStore();
  static const _storage = FlutterSecureStorage();
  static const _key = 'mxroute_smtp_settings';

  Future<void> save(MailSettings settings) async {
    settings.server();
    await _storage.write(key: _key, value: settings.encode());
  }

  Future<MailSettings?> load() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : MailSettings.decode(value);
  }

  Future<void> clear() => _storage.delete(key: _key);
}

List<Entry> emailRecipients(List<Entry> contacts) {
  final seen = <String>{};
  return contacts
      .where(
        (e) => validEmail(e.email) && seen.add(e.email.trim().toLowerCase()),
      )
      .toList();
}

typedef MailTransport = Future<void> Function(
  MailSettings settings,
  String address,
  String subject,
  String body,
);

mailer.Message makeEmail(
  MailSettings config,
  String address,
  String subject,
  String body,
) => mailer.Message()
  ..from = mailer.Address(config.username)
  ..recipients.add(address)
  ..subject = subject
  ..text = body;

class EmailSender {
  EmailSender([MailTransport? transport]) : transport = transport ?? _sendOne;
  final MailTransport transport;

  static Future<void> _sendOne(
    MailSettings config,
    String address,
    String subject,
    String body,
  ) async {
    final message = makeEmail(config, address, subject, body);
    await mailer.send(message, config.server());
  }

  Future<List<EmailSendResult>> sendConfirmed(
    bool confirmed,
    MailSettings settings,
    List<Entry> contacts,
    String subject,
    String body,
    Future<bool> Function() reserve,
  ) async {
    if (!confirmed) return [];
    settings.server();
    final cleanSubject = subject.trim();
    final cleanBody = body.trim();
    if (cleanSubject.isEmpty ||
        cleanBody.isEmpty ||
        cleanSubject.contains('\n') ||
        cleanSubject.contains('\r')) {
      throw const FormatException('Subject and message required');
    }
    final recipients = emailRecipients(contacts);
    if (recipients.isEmpty || recipients.length > 400) {
      throw const FormatException('Choose 1–400 valid email addresses');
    }
    final results = <EmailSendResult>[];
    for (final contact in recipients) {
      if (!await reserve()) {
        results.add(
          EmailSendResult(
            contact: contact,
            accepted: false,
            status: 'Not attempted (local hourly limit reached)',
          ),
        );
        break;
      }
      try {
        await transport(
          settings,
          contact.email.trim(),
          cleanSubject,
          cleanBody,
        );
        results.add(
          EmailSendResult(
            contact: contact,
            accepted: true,
            status: 'Accepted by SMTP server',
          ),
        );
      } catch (e) {
        results.add(
          EmailSendResult(
            contact: contact,
            accepted: false,
            status: 'SMTP failed: $e',
          ),
        );
        break;
      }
    }
    return results;
  }
}

class EmailSendResult {
  const EmailSendResult({
    required this.contact,
    required this.accepted,
    required this.status,
  });

  final Entry contact;
  final bool accepted;
  final String status;
}
