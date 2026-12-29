import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'email.dart';
import 'email_ui.dart';
import 'history.dart';
import 'store.dart';
import 'student_editor.dart';
import 'student_filters.dart';
import 'validation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(SmsApp(store: await SqlStore.open()));
  } catch (e) {
    runApp(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(child: Text('Unable to open local database: $e')),
        ),
      ),
    );
  }
}

class SmsApp extends StatelessWidget {
  const SmsApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SMS Forwarder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      home: Home(store: store),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key, required this.store});
  final Store store;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  static const String _allClassTypes = '__all_class_types__';

  static const List<({String name, String body})> defaultTemplates = [
    (
      name: 'AI Class',
      body: 'Hello, this is a reminder for your AI Class session. Please check your schedule and join on time.',
    ),
    (
      name: 'Robotics Class',
      body: 'Hello, this is a reminder for your Robotics Class session. Please bring your project kit and join on time.',
    ),
  ];

  int tab = 0;
  List<Entry> contacts = [], templates = [];
  String? error;
  int? selectedTemplate;
  String? classFilter, countryFilter, phoneFilter, operatorFilter;
  final selectedContacts = <int>{};
  final selectedOperatorsByContact = <int, Set<String>>{};
  static const String _allOperators = '__all_operators__';
  final results = <String>[];
  final emailHistory = <Map<String, String>>[];
  String emailDeliveryMode =
      'auto_no_phone'; // 'auto_no_phone' | 'email_only' | 'all_with_email'
  bool sending = false;
  List<Map<String, dynamic>> smsSims = const [];
  int? selectedSmsSlot;
  static const channel = MethodChannel('sms_forwarder/sms');

  @override
  void initState() {
    super.initState();
    refresh();
    _loadSmsSims();
  }

  Future<void> _ensureDefaultTemplates() async {
    final current = await widget.store.list('templates');
    final existingNames = current
        .map((e) => e.name.trim().toLowerCase())
        .toSet();
    var added = false;
    for (final item in defaultTemplates) {
      if (!existingNames.contains(item.name.toLowerCase())) {
        await widget.store.save('templates', Entry(null, item.name, item.body));
        added = true;
      }
    }
    if (added) {
      templates = await widget.store.list('templates');
    } else {
      templates = current;
    }
  }

  Future<void> refresh() async {
    try {
      await _ensureDefaultTemplates();
      final c = await widget.store.list('contacts');
      if (mounted) {
        setState(() {
          contacts = c;
          selectedContacts.removeWhere((id) => !c.any((e) => e.id == id));
          selectedOperatorsByContact.removeWhere(
            (id, _) => !c.any((e) => e.id == id),
          );
          if (selectedTemplate == null && templates.isNotEmpty) {
            selectedTemplate = templates.first.id;
          } else if (!templates.any((e) => e.id == selectedTemplate)) {
            selectedTemplate = templates.isNotEmpty ? templates.first.id : null;
          }
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = 'Local storage error: $e');
    }
  }

  List<String> _availableClasses() {
    return contacts
        .expand((e) => [e.class1, e.class2, e.class3, ...e.classes])
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _availableTownships() {
    return contacts
        .map((e) => e.township.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  Future<void> edit(bool isContact, [Entry? entry]) async {
    if (isContact) {
      final result = await Navigator.push<Entry>(
        context,
        MaterialPageRoute(
          builder: (_) => StudentEditor(
            entry: entry,
            availableClasses: _availableClasses(),
            availableTownships: _availableTownships(),
          ),
        ),
      );
      if (result != null) {
        try {
          await widget.store.save('contacts', result);
          await refresh();
        } catch (e) {
          if (mounted) setState(() => error = 'Save failed: $e');
        }
      }
      return;
    }

    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: entry?.name ?? '');
    final value = TextEditingController(text: entry?.value ?? '');
    final result = await showDialog<Entry>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${entry == null ? 'Add' : 'Edit'} template'),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(
                    labelText: 'Template Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (s) =>
                      s == null || s.trim().isEmpty ? 'Enter a name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: value,
                  decoration: const InputDecoration(
                    labelText: 'Message',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.multiline,
                  maxLines: 5,
                  validator: (s) =>
                      s == null || s.trim().isEmpty ? 'Required' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  dialogContext,
                  Entry(entry?.id, name.text.trim(), value.text.trim()),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result != null) {
      try {
        await widget.store.save('templates', result);
        await refresh();
      } catch (e) {
        if (mounted) setState(() => error = 'Save failed: $e');
      }
    }
  }

  bool _matchesSearch(Entry contact, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      contact.name,
      contact.value,
      contact.phone2,
      contact.sourcePhone,
      contact.email,
      contact.class1,
      contact.class2,
      contact.class3,
      contact.country,
      contact.township,
      contact.address,
      contact.operatorLabel,
      ...contact.classes,
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  Future<void> openStudentPicker() async {
    String? pickerClass = classFilter;
    String? pickerOperator;
    String searchQuery = '';
    final searchController = TextEditingController();

    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (pageContext) => StatefulBuilder(
          builder: (ctx, setPageState) {
            void selectContact(Entry contact) {
              final id = contact.id;
              if (id == null) return;
              selectedContacts.add(id);
              selectedOperatorsByContact
                  .putIfAbsent(id, () => <String>{})
                  .add(pickerOperator ?? _allOperators);
            }

            final classOptions = _availableClasses();
            final operatorOptions =
                <String>{'MPT', 'U9', 'ATOM', 'Mytel', 'Other'}
                    .where(
                      (operator) => contacts.any(
                        (contact) => [contact.value, contact.phone2].any(
                          (phone) => detectMobileOperator(phone) == operator,
                        ),
                      ),
                    )
                    .toList();
            final isAllClassTypes = pickerClass == _allClassTypes;
            final filtered = pickerClass == null
                ? <Entry>[]
                : contacts
                      .where(
                        (e) =>
                            matchesStudent(
                              e,
                              joinedClass: isAllClassTypes ? null : pickerClass,
                              country: countryFilter,
                              phoneType: phoneFilter,
                              operatorLabel: operatorFilter,
                            ) &&
                            (pickerOperator == null ||
                                [e.value, e.phone2].any(
                                  (phone) =>
                                      detectMobileOperator(phone) ==
                                      pickerOperator,
                                )) &&
                            _matchesSearch(e, searchQuery),
                      )
                      .toList();

            return Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => Navigator.pop(pageContext),
                ),
                title: Text('Select Students (${selectedContacts.length})'),
                actions: [
                  TextButton(
                    onPressed: () {
                      setState(() {
                        selectedContacts.clear();
                        selectedOperatorsByContact.clear();
                      });
                      setPageState(() {});
                    },
                    child: const Text('Clear'),
                  ),
                  IconButton(
                    tooltip: 'Done',
                    icon: const Icon(Icons.check),
                    onPressed: () => Navigator.pop(pageContext),
                  ),
                ],
              ),
              body: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            '1. Choose Class Type',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                              labelText:
                                  'Class Type (e.g. AI Class, Robotics Class)',
                              border: OutlineInputBorder(),
                            ),
                            initialValue:
                                pickerClass == _allClassTypes ||
                                    classOptions.contains(pickerClass)
                                ? pickerClass
                                : null,
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem<String>(
                                value: _allClassTypes,
                                child: Text('All Class Types'),
                              ),
                              ...classOptions.map(
                                (c) => DropdownMenuItem<String>(
                                  value: c,
                                  child: Text(c),
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              pickerClass = val;
                              setState(
                                () => classFilter = val == _allClassTypes
                                    ? null
                                    : val,
                              );
                              setPageState(() {});
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            decoration: const InputDecoration(
                              labelText: 'Mobile Operator',
                              border: OutlineInputBorder(),
                            ),
                            initialValue: pickerOperator,
                            isExpanded: true,
                            items: [
                              const DropdownMenuItem<String>(
                                value: null,
                                child: Text('All Operators'),
                              ),
                              ...operatorOptions.map(
                                (operator) => DropdownMenuItem<String>(
                                  value: operator,
                                  child: Text(operator),
                                ),
                              ),
                            ],
                            onChanged: (operator) {
                              pickerOperator = operator;
                              setPageState(() {});
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: searchController,
                            decoration: InputDecoration(
                              labelText:
                                  'Search student (name, phone, class, email)',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: searchQuery.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        searchController.clear();
                                        searchQuery = '';
                                        setPageState(() {});
                                      },
                                    ),
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (val) {
                              searchQuery = val;
                              setPageState(() {});
                            },
                          ),
                          if (pickerClass != null && filtered.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Text('${filtered.length} students matched'),
                                const Spacer(),
                                TextButton(
                                  onPressed: () {
                                    setState(() {
                                      for (final s in filtered) {
                                        selectContact(s);
                                      }
                                    });
                                    setPageState(() {});
                                  },
                                  child: const Text('Select all shown'),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (pickerClass == null)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Please select a class type above first, then search or choose students.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  else if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          searchQuery.trim().isEmpty
                              ? pickerClass == _allClassTypes
                                    ? 'No students found.'
                                    : 'No students found for "$pickerClass".'
                              : pickerClass == _allClassTypes
                              ? 'No students match "$searchQuery".'
                              : 'No students in "$pickerClass" match "$searchQuery".',
                        ),
                      ),
                    )
                  else
                    for (final contact in filtered)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: CheckboxListTile(
                          title: Text(
                            contact.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            contactDetails(contact, operator: pickerOperator),
                          ),
                          value: selectedContacts.contains(contact.id),
                          onChanged: (v) {
                            if (contact.id == null) return;
                            setState(() {
                              if (v == true) {
                                selectContact(contact);
                              } else {
                                selectedContacts.remove(contact.id);
                                selectedOperatorsByContact.remove(contact.id);
                              }
                            });
                            setPageState(() {});
                          },
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
    searchController.dispose();
  }

  bool _hasValidPhone(Entry contact) {
    for (final raw in [contact.value, contact.phone2]) {
      final phone = raw.trim().replaceAll(RegExp(r'[ -]'), '');
      if (phone.isNotEmpty && validPhone(phone)) return true;
    }
    return false;
  }

  List<Entry> _emailTargetsForMode(List<Entry> chosen) {
    final withEmail = chosen.where((c) => c.email.trim().isNotEmpty).toList();
    if (emailDeliveryMode == 'email_only') {
      return withEmail.where((c) => !_hasValidPhone(c)).toList();
    }
    if (emailDeliveryMode == 'all_with_email') {
      return withEmail;
    }
    // Default ('auto_no_phone'): prefer no-phone students who have email; if none, use all selected with email.
    final noPhoneWithEmail = withEmail
        .where((c) => !_hasValidPhone(c))
        .toList();
    return noPhoneWithEmail.isNotEmpty ? noPhoneWithEmail : withEmail;
  }

  Future<void> _showEmailReviewSheet(List<Entry> targets) async {
    final activeTemplate = templates
        .where((e) => e.id == selectedTemplate)
        .firstOrNull;
    final proceed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Review Email Recipients & Preview',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(sheetContext, false),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Recipients (${targets.length}):',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: targets.length,
                  itemBuilder: (_, idx) {
                    final s = targets[idx];
                    final phoneStatus = _hasValidPhone(s)
                        ? 'Has phone'
                        : 'No phone';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.email_outlined),
                        title: Text(
                          s.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${s.email.trim()} • $phoneStatus'),
                      ),
                    );
                  },
                ),
              ),
              if (activeTemplate != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Selected Template Preview (${activeTemplate.name}):',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(sheetContext)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    activeTemplate.value,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext, false),
                      child: const Text('Back / Edit Selection'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.send),
                      label: const Text('Open Composer'),
                      onPressed: () => Navigator.pop(sheetContext, true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (proceed != true || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
          home: EmailComposer(
            contacts: targets,
            settingsLoader: const MailSettingsStore().load,
            sender: EmailSender(),
            reserve: (s) => (widget.store as SqlStore).reserveEmail(
              s.username,
              DateTime.now(),
            ),
            onSendAttempt: (contact, subject, body, status) =>
                widget.store.logSentMessage(
                  recipientName: contact.name,
                  address: contact.email.trim(),
                  body: 'Subject: $subject\n\n$body',
                  status: status,
                ),
            initialSubject: activeTemplate?.name ?? '',
            initialBody: activeTemplate?.value ?? '',
          ),
        ),
      ),
    );
  }

  Future<void> openComposeEmail(List<Entry> chosen) async {
    final targets = _emailTargetsForMode(chosen);
    if (targets.isEmpty) {
      setState(
        () => error =
            'No matching students with email for the current email mode.',
      );
      return;
    }

    if (!mounted) return;
    await _showEmailReviewSheet(targets);
  }

  Future<void> _loadSmsSims() async {
    try {
      final list = await channel.invokeListMethod<dynamic>('subscriptions');
      if (!mounted) return;
      setState(() {
        smsSims = (list ?? [])
            .whereType<Map>()
            .map(
              (item) =>
                  item.map((key, value) => MapEntry(key.toString(), value)),
            )
            .toList();
        if (selectedSmsSlot != null &&
            !smsSims.any((item) => item['slotIndex'] == selectedSmsSlot)) {
          selectedSmsSlot = null;
        }
      });
    } on PlatformException {
      // Keep the default-SIM option available if subscriptions cannot be read.
    }
  }

  Future<void> send() async {
    final recipients = contacts
        .where((e) => selectedContacts.contains(e.id))
        .toList();
    final template = templates
        .where((e) => e.id == selectedTemplate)
        .firstOrNull;
    if (recipients.isEmpty || template == null) {
      setState(() => error = 'Select at least one student and a template.');
      return;
    }

    final targets = <({String name, String phone})>[];
    final duplicates = <String>[];
    final skippedNoPhone = <String>[];
    for (final contact in recipients) {
      final seen = <String>{};
      var addedForContact = false;
      final selectedOperators = selectedOperatorsByContact[contact.id];
      for (final raw in [contact.value, contact.phone2]) {
        if (selectedOperators != null &&
            !selectedOperators.contains(_allOperators) &&
            !selectedOperators.contains(detectMobileOperator(raw))) {
          continue;
        }
        final phone = normalizeSmsPhone(raw);
        if (phone.isEmpty || !validPhone(phone)) continue;
        if (seen.add(phone)) {
          targets.add((name: contact.name, phone: phone));
          addedForContact = true;
        } else {
          duplicates.add('${contact.name}: $phone');
        }
      }
      if (!addedForContact) {
        skippedNoPhone.add(contact.name);
      }
    }

    if (targets.isEmpty) {
      setState(() => error = 'Selected students have no valid phone numbers.');
      return;
    }

    var dialogSelectedSlot = selectedSmsSlot;
    final confirmed = await showDialog<({bool send, int? slot})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Confirm SMS'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SMS Recipients (${targets.length}):\n${targets.map((e) => '${e.name}: ${e.phone}').join('\n')}${skippedNoPhone.isEmpty ? '' : '\n\nSkipped SMS (no valid phone): ${skippedNoPhone.join(', ')}'}${duplicates.isEmpty ? '' : '\n\nDuplicate skipped within student: ${duplicates.join(', ')}'}\n\nMessage:\n${template.value}\n\nCarrier charges may apply.',
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int?>(
                  initialValue: dialogSelectedSlot,
                  decoration: const InputDecoration(
                    labelText: 'Send using',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Default SMS SIM'),
                    ),
                    if (smsSims.isNotEmpty)
                      for (final sim in smsSims)
                        DropdownMenuItem<int?>(
                          value: sim['slotIndex'] as int?,
                          child: Text(
                            sim['slotIndex'] == 0
                                ? 'SIM 1 - ${sim['displayName'] ?? 'SIM'}'
                                : 'SIM 2 - ${sim['displayName'] ?? 'SIM'}',
                          ),
                        )
                    else ...[
                      const DropdownMenuItem<int?>(
                        value: 0,
                        child: Text('SIM 1'),
                      ),
                      const DropdownMenuItem<int?>(
                        value: 1,
                        child: Text('SIM 2'),
                      ),
                    ],
                  ],
                  onChanged: (slot) =>
                      setDialogState(() => dialogSelectedSlot = slot),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(ctx, (send: false, slot: dialogSelectedSlot)),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(ctx, (send: true, slot: dialogSelectedSlot)),
              child: const Text('Send now'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == null || !confirmed.send || !mounted) return;
    selectedSmsSlot = confirmed.slot;
    setState(() {});

    setState(() {
      sending = true;
      results.clear();
      error = null;
    });

    var permissionDenied = false;
    for (final target in targets) {
      if (permissionDenied) {
        final line =
            '${target.name}: ${target.phone}: Not attempted (SMS permission denied)';
        setState(() => results.add(line));
        await widget.store.logSentMessage(
          recipientName: target.name,
          address: target.phone,
          body: template.value,
          status: 'Not attempted (permission denied)',
        );
        continue;
      }

      try {
        final response = await channel.invokeMapMethod<String, dynamic>(
          'send',
          {
            'phone': target.phone,
            'message': template.value,
            'simSlot': selectedSmsSlot,
          },
        );
        if (!mounted) return;
        final detail = response?['detail']?.toString() ?? 'Sent';
        setState(() => results.add('${target.name}: ${target.phone}: $detail'));
        await widget.store.logSentMessage(
          recipientName: target.name,
          address: target.phone,
          body: template.value,
          status: detail,
        );
      } on PlatformException catch (e) {
        if (!mounted) return;
        final msg = e.message ?? e.code;
        setState(() => results.add('${target.name}: ${target.phone}: $msg'));
        await widget.store.logSentMessage(
          recipientName: target.name,
          address: target.phone,
          body: template.value,
          status: 'Failed: $msg',
        );
        if (e.code == 'permission_denied') {
          permissionDenied = true;
          setState(
            () => results.add(
              'The remaining recipients were not attempted. Enable SMS permission in Android settings.',
            ),
          );
        }
      } catch (e) {
        if (!mounted) return;
        setState(
          () => results.add('${target.name}: ${target.phone}: Failed: $e'),
        );
        await widget.store.logSentMessage(
          recipientName: target.name,
          address: target.phone,
          body: template.value,
          status: 'Failed: $e',
        );
      }
    }

    if (mounted) setState(() => sending = false);
  }

  Future<void> importFile() async {
    if (widget.store is! SqlStore) return;
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final input = utf8.decode(bytes);
      final doc = jsonDecode(input);
      if (doc is! Map || doc['records'] is! List) throw const FormatException();
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import students?'),
          content: Text(
            '${(doc['records'] as List).length} source rows. Existing records are not overwritten. Source phone numbers remain unconfirmed and cannot be sent automatically.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final added = await (widget.store as SqlStore).importStudents(input);
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $added new source rows.')),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Import failed; no rows were imported. Check the file format.',
        );
      }
    } finally {
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (_) {}
    }
  }

  Widget filters({VoidCallback? onChanged}) {
    final classes = _availableClasses();
    final operators =
        contacts
            .map((e) => e.operatorLabel.trim())
            .where(
              (e) =>
                  e.isNotEmpty && e.toLowerCase() != 'blank' && e != 'Unknown',
            )
            .toSet()
            .toList()
          ..sort();

    void updateFilter(void Function() fn) {
      setState(fn);
      onChanged?.call();
    }

    Widget filter(
      String label,
      Key key,
      String? current,
      List<String> options,
      void Function(String?) change,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DropdownButtonFormField<String>(
        key: key,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        initialValue: options.contains(current) ? current : null,
        isExpanded: true,
        items: [
          DropdownMenuItem<String>(value: null, child: Text('All $label')),
          ...options.map((v) => DropdownMenuItem(value: v, child: Text(v))),
        ],
        onChanged: change,
      ),
    );

    return Column(
      children: [
        filter(
          'classes',
          const Key('class-filter'),
          classFilter,
          classes,
          (v) => updateFilter(() => classFilter = v),
        ),
        filter('countries', const Key('country-filter'), countryFilter, [
          'Myanmar',
          'Foreign',
          'Unknown',
        ], (v) => updateFilter(() => countryFilter = v)),
        filter('phone types', const Key('phone-filter'), phoneFilter, [
          'Has phone',
          'Invalid phone',
          'Unconfirmed source phone',
          'No phone',
        ], (v) => updateFilter(() => phoneFilter = v)),
        filter(
          'source operators',
          const Key('operator-filter'),
          operatorFilter,
          ['Unknown', ...operators],
          (v) => updateFilter(() => operatorFilter = v),
        ),
      ],
    );
  }

  bool visible(Entry e) => matchesStudent(
    e,
    joinedClass: classFilter,
    country: countryFilter,
    phoneType: phoneFilter,
    operatorLabel: operatorFilter,
  );

  Future<void> populatePhone1FromSourcePhones() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Use source phone numbers?'),
        content: const Text(
          'Valid source phone numbers will be copied into empty Phone 1 fields. Existing Phone 1 values will not be changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Update Phone 1'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final updated = await widget.store.populatePhone1FromSourcePhones();
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$updated students updated with Phone 1.')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => error = 'Phone 1 update failed: $e');
    }
  }

  Widget filterSummary() {
    final count = contacts.where(visible).length;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$count of ${contacts.length} contacts'),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => setState(() {
                classFilter = null;
                countryFilter = null;
                phoneFilter = null;
                operatorFilter = null;
              }),
              child: const Text('Reset filters'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextButton.icon(
          key: const Key('populate-phone1'),
          onPressed: populatePhone1FromSourcePhones,
          icon: const Icon(Icons.phone_android),
          label: const Text('Use source phones for empty Phone 1'),
        ),
        if (contacts.isEmpty)
          const Text('No contacts yet. Add or import contacts.')
        else if (count == 0)
          const Text('No contacts match the current filters.'),
      ],
    );
  }

  String contactDetails(Entry contact, {String? operator}) {
    bool matchesOperator(String phone) =>
        operator == null || detectMobileOperator(phone) == operator;

    final classes = [
      contact.class1,
      contact.class2,
      contact.class3,
      ...contact.classes,
    ].map((s) => s.trim()).where((s) => s.isNotEmpty).toSet();
    return [
      if (contact.value.trim().isNotEmpty &&
          matchesOperator(contact.value.trim()))
        'Phone 1: ${contact.value}',
      if (contact.phone2.trim().isNotEmpty &&
          matchesOperator(contact.phone2.trim()))
        'Phone 2: ${contact.phone2}',
      if (contact.sourcePhone.trim().isNotEmpty &&
          matchesOperator(contact.sourcePhone.trim()))
        'Source phone (unconfirmed): ${contact.sourcePhone}',
      if (contact.email.trim().isNotEmpty) 'Email: ${contact.email}',
      if (contact.class1.trim().isNotEmpty || contact.date1.trim().isNotEmpty)
        'Class 1: ${contact.class1} (${contact.date1})',
      if (contact.class2.trim().isNotEmpty || contact.date2.trim().isNotEmpty)
        'Class 2: ${contact.class2} (${contact.date2})',
      if (contact.class3.trim().isNotEmpty || contact.date3.trim().isNotEmpty)
        'Class 3: ${contact.class3} (${contact.date3})',
      if (classes.isNotEmpty) 'Classes: ${classes.join(', ')}',
      if (contact.country.trim().isNotEmpty) 'Country: ${contact.country}',
      if (contact.township.trim().isNotEmpty) 'Township: ${contact.township}',
      if (contact.joinDate.trim().isNotEmpty) 'Join Date: ${contact.joinDate}',
      if (contact.address.trim().isNotEmpty) 'Address: ${contact.address}',
      if (contact.operatorLabel.trim().isNotEmpty &&
          contact.operatorLabel.trim().toLowerCase() != 'blank')
        'Source operator: ${contact.operatorLabel}',
    ].join('\n');
  }

  Widget sendPage() {
    final chosen = contacts
        .where((e) => selectedContacts.contains(e.id))
        .toList();
    final activeTemplate = templates
        .where((e) => e.id == selectedTemplate)
        .firstOrNull;
    final withPhoneCount = chosen.where(_hasValidPhone).length;
    final noPhoneWithEmail = chosen
        .where((e) => !_hasValidPhone(e) && e.email.trim().isNotEmpty)
        .toList();
    final allWithEmail = chosen
        .where((e) => e.email.trim().isNotEmpty)
        .toList();
    final emailTargets = _emailTargetsForMode(chosen);
    final chosenWithEmailCount = emailTargets.length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '1. Choose Message Template',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    hintText: 'Choose template',
                  ),
                  initialValue: selectedTemplate,
                  isExpanded: true,
                  items: templates
                      .map(
                        (e) =>
                            DropdownMenuItem(value: e.id, child: Text(e.name)),
                      )
                      .toList(),
                  onChanged: sending
                      ? null
                      : (value) => setState(() => selectedTemplate = value),
                ),
                if (activeTemplate != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(activeTemplate.value),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '2. Student Recipients',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text('${chosen.length} selected'),
                  ],
                ),
                const SizedBox(height: 10),
                FilledButton.tonalIcon(
                  onPressed: sending ? null : openStudentPicker,
                  icon: const Icon(Icons.people_alt),
                  label: Text(
                    chosen.isEmpty
                        ? 'Open Student List & Select'
                        : 'Change Selected Students (${chosen.length})',
                  ),
                ),
                if (chosen.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final s in chosen)
                        Chip(
                          label: Text(s.name),
                          onDeleted: sending
                              ? null
                              : () => setState(() {
                                  if (s.id != null) {
                                    selectedContacts.remove(s.id);
                                    selectedOperatorsByContact.remove(s.id);
                                  }
                                }),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (widget.store is SqlStore) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '3. Email Delivery & Review (No-Phone / Split Send)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'SMS applies to valid phone ($withPhoneCount) • Email targets ready ($chosenWithEmailCount)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'auto_no_phone',
                        label: Text('No-Phone (${noPhoneWithEmail.length})'),
                        icon: const Icon(Icons.phone_disabled, size: 16),
                      ),
                      ButtonSegment(
                        value: 'all_with_email',
                        label: Text('All Email (${allWithEmail.length})'),
                        icon: const Icon(Icons.mark_email_read, size: 16),
                      ),
                    ],
                    selected: {
                      emailDeliveryMode == 'email_only'
                          ? 'auto_no_phone'
                          : emailDeliveryMode,
                    },
                    onSelectionChanged: (s) =>
                        setState(() => emailDeliveryMode = s.first),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.email_outlined),
                        label: Text(
                          chosenWithEmailCount > 0
                              ? 'Compose email to selected ($chosenWithEmailCount)'
                              : 'Compose email to selected',
                        ),
                        onPressed: chosenWithEmailCount == 0
                            ? null
                            : () => openComposeEmail(chosen),
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.visibility),
                        label: const Text('Review / Check Email'),
                        onPressed: emailTargets.isEmpty
                            ? null
                            : () => _showEmailReviewSheet(emailTargets),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.settings),
                        label: const Text('SMTP settings'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EmailSettingsPage(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (chosen.isNotEmpty && chosenWithEmailCount == 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      'No students match this email option.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (results.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Send Status',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          for (final r in results)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(r),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SMS Forwarder'),
        actions: [
          if (tab == 0)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                onPressed: sending ? null : send,
                icon: sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send, size: 18),
                label: Text(sending ? 'Sending…' : 'Send'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (error != null)
            MaterialBanner(
              content: Text(
                error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onErrorContainer,
                ),
              ),
              backgroundColor: Theme.of(context).colorScheme.errorContainer,
              actions: [
                TextButton(
                  onPressed: () => setState(() => error = null),
                  child: const Text('Dismiss'),
                ),
              ],
            ),
          Expanded(
            child: tab == 0
                ? sendPage()
                : tab == 3
                ? HistoryPage(store: widget.store)
                : _list(tab == 1),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.send), label: 'Send'),
          NavigationDestination(icon: Icon(Icons.people), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.message), label: 'Templates'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
        ],
      ),
    );
  }

  Widget _list(bool isContact) {
    final items = isContact ? contacts.where(visible).toList() : templates;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                icon: Icon(isContact ? Icons.person_add : Icons.add),
                onPressed: () => edit(isContact),
                label: Text(isContact ? 'Add contact' : 'Add template'),
              ),
              if (isContact && widget.store is SqlStore) ...[
                const SizedBox(width: 12),
                TextButton.icon(
                  icon: const Icon(Icons.upload_file),
                  onPressed: importFile,
                  label: const Text('Import JSON'),
                ),
              ],
            ],
          ),
        ),
        if (isContact)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ExpansionTile(
              title: const Text('Filter & summary'),
              children: [filters(), filterSummary()],
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(isContact ? contactDetails(item) : item.value),
                  isThreeLine: isContact,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit),
                        onPressed: () => edit(isContact, item),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(Icons.delete),
                        onPressed: () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Delete?'),
                              content: Text('Delete ${item.name}?'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Delete'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed == true) {
                            try {
                              await widget.store.delete(
                                isContact ? 'contacts' : 'templates',
                                item.id!,
                              );
                              await refresh();
                            } catch (e) {
                              if (mounted) {
                                setState(() => error = 'Delete failed: $e');
                              }
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
