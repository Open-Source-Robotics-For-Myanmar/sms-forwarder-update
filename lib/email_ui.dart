import 'package:material_ui/material_ui.dart';

import 'email.dart';
import 'store.dart';

class EmailSettingsPage extends StatefulWidget {
  const EmailSettingsPage({super.key});
  @override
  State<EmailSettingsPage> createState() => _EmailSettingsPageState();
}

class _EmailSettingsPageState extends State<EmailSettingsPage> {
  final host = TextEditingController(),
      username = TextEditingController(),
      password = TextEditingController();
  String provider = 'gmail';
  int port = 465;
  String status = '';

  @override
  void initState() {
    super.initState();
    host.text = 'smtp.gmail.com';
    port = 587;
    load();
  }

  Future<void> load() async {
    try {
      final c = await const MailSettingsStore().load();
      if (!mounted || c == null) return;
      setState(() {
        host.text = c.host;
        username.text = c.username;
        port = c.port;
        provider = c.host.toLowerCase() == 'smtp.gmail.com'
            ? 'gmail'
            : c.host.isEmpty
            ? 'gmail'
            : 'custom';
      });
    } catch (_) {
      if (mounted) setState(() => status = 'Unable to read secure storage.');
    }
  }

  @override
  void dispose() {
    host.dispose();
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> save() async {
    try {
      final previous = password.text.isEmpty
          ? await const MailSettingsStore().load()
          : null;
      final c = MailSettings(
        host: host.text.trim(),
        port: port,
        username: username.text.trim(),
        password: password.text.isEmpty
            ? previous?.password ?? ''
            : password.text,
      );
      await const MailSettingsStore().save(c);
      password.clear();
      if (mounted) setState(() => status = 'Saved securely on this device.');
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'Unable to save: check host, port, full email address, password and secure storage.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('SMTP settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Choose Gmail or enter another SMTP server. Password is stored using Android secure storage. 465 uses implicit TLS; 587/2525 require STARTTLS. Invalid certificates are rejected.',
        ),
        DropdownButton<String>(
          value: provider,
          items: const [
            DropdownMenuItem(value: 'gmail', child: Text('Gmail')),
            DropdownMenuItem(value: 'custom', child: Text('Other SMTP server')),
          ],
          onChanged: (v) {
            setState(() {
              provider = v!;
              if (provider == 'gmail') {
                host.text = 'smtp.gmail.com';
                port = 587;
              }
            });
          },
        ),
        TextField(
          controller: host,
          enabled: provider == 'custom',
          decoration: const InputDecoration(
            labelText: 'SMTP hostname',
            hintText: 'smtp.gmail.com',
          ),
        ),
        TextField(
          controller: username,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Sender email',
            hintText: 'name@gmail.com',
          ),
        ),
        TextField(
          controller: password,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Password or Gmail App Password',
            helperText: 'Gmail: use a 16-character App Password',
          ),
        ),
        DropdownButton<int>(
          value: port,
          items: const [
            DropdownMenuItem(value: 465, child: Text('465 — TLS')),
            DropdownMenuItem(value: 587, child: Text('587 — STARTTLS')),
            DropdownMenuItem(value: 2525, child: Text('2525 — STARTTLS')),
          ],
          onChanged: (v) => setState(() => port = v!),
        ),
        FilledButton(onPressed: save, child: const Text('Save SMTP settings')),
        TextButton(
          onPressed: () async {
            try {
              await const MailSettingsStore().clear();
              password.clear();
              if (context.mounted) {
                setState(() => status = 'SMTP settings removed.');
              }
            } catch (_) {
              if (context.mounted) {
                setState(() => status = 'Could not remove SMTP settings.');
              }
            }
          },
          child: const Text('Remove saved SMTP settings'),
        ),
        Text(status),
      ],
    ),
  );
}

class EmailComposer extends StatefulWidget {
  const EmailComposer({
    super.key,
    required this.contacts,
    required this.settingsLoader,
    required this.sender,
    required this.reserve,
    this.onSendAttempt,
    this.initialSubject = '',
    this.initialBody = '',
  });

  final List<Entry> contacts;
  final Future<MailSettings?> Function() settingsLoader;
  final EmailSender sender;
  final Future<bool> Function(MailSettings) reserve;
  final Future<void> Function(
    Entry contact,
    String subject,
    String body,
    String status,
  )?
  onSendAttempt;
  final String initialSubject;
  final String initialBody;

  @override
  State<EmailComposer> createState() => _EmailComposerState();
}

class _EmailComposerState extends State<EmailComposer> {
  late final TextEditingController subject;
  late final TextEditingController body;
  String status = '';
  bool sending = false;

  @override
  void initState() {
    super.initState();
    subject = TextEditingController(text: widget.initialSubject);
    body = TextEditingController(text: widget.initialBody);
  }

  @override
  void dispose() {
    subject.dispose();
    body.dispose();
    super.dispose();
  }

  Future<({List<Entry> recipients, MailSettings settings})?>
  _validatedSettings() async {
    final recipients = emailRecipients(widget.contacts);
    if (recipients.isEmpty ||
        recipients.length > 400 ||
        subject.text.trim().isEmpty ||
        body.text.trim().isEmpty ||
        subject.text.contains('\n') ||
        subject.text.contains('\r')) {
      setState(
        () => status =
            'Choose 1–400 valid email addresses and enter subject and message.',
      );
      return null;
    }
    MailSettings? settings;
    try {
      settings = await widget.settingsLoader();
      settings?.server();
    } catch (_) {
      settings = null;
    }
    if (!mounted) return null;
    if (settings == null) {
      setState(
        () => status = 'SMTP settings are missing or invalid. Configure them before sending.',
      );
      return null;
    }
    return (recipients: recipients, settings: settings);
  }

  Future<void> review() async {
    final prepared = await _validatedSettings();
    if (prepared == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Review email'),
        content: SingleChildScrollView(
          child: Text(
            'Recipients (${prepared.recipients.length}; separate messages):\n${prepared.recipients.map((e) => '${e.name}: ${e.email}').join('\n')}\n\nSubject: ${subject.text}\n\n${body.text}',
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> send() async {
    final prepared = await _validatedSettings();
    if (prepared == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm email'),
        content: SingleChildScrollView(
          child: Text(
            'Recipients (${prepared.recipients.length}; separate messages):\n${prepared.recipients.map((e) => '${e.name}: ${e.email}').join('\n')}\n\nSubject: ${subject.text}\n\n${body.text}\n\nLocal safety limit: 400 messages/hour/mailbox across all clients. Follow your email provider limits. Server acceptance is not delivery.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send emails'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      sending = true;
      status = '';
    });
    try {
      final outcomes = await widget.sender.sendConfirmed(
        true,
        prepared.settings,
        prepared.recipients,
        subject.text,
        body.text,
        () => widget.reserve(prepared.settings),
      );
      for (final outcome in outcomes) {
        await widget.onSendAttempt?.call(
          outcome.contact,
          subject.text.trim(),
          body.text.trim(),
          outcome.status,
        );
      }
      if (mounted) {
        final accepted = outcomes.where((v) => v.accepted).length;
        setState(
          () => status =
              '$accepted accepted by SMTP server; ${prepared.recipients.length - accepted} not accepted or not attempted. Acceptance is not delivery. Sending stops at first error or local hourly limit.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => status = 'Email failed: $e');
    }
    if (mounted) setState(() => sending = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('email-back'),
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text('Email selected contacts'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${emailRecipients(widget.contacts).length} unique valid email addresses; invalid or empty addresses skipped.',
        ),
        const Text('Local safety limit: 400 messages/hour/mailbox.'),
        TextButton.icon(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const EmailSettingsPage())),
          icon: const Icon(Icons.settings),
          label: const Text('Configure SMTP settings'),
        ),
        TextField(
          key: const Key('email-subject'),
          controller: subject,
          decoration: const InputDecoration(labelText: 'Subject'),
        ),
        TextField(
          key: const Key('email-body'),
          controller: body,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(labelText: 'Message'),
        ),
        FilledButton.icon(
          onPressed: sending ? null : send,
          icon: const Icon(Icons.send),
          label: Text(sending ? 'Sending…' : 'Send emails'),
        ),
        OutlinedButton.icon(
          onPressed: sending ? null : review,
          icon: const Icon(Icons.preview),
          label: const Text('Review email'),
        ),
        Text(status),
      ],
    ),
  );
}
