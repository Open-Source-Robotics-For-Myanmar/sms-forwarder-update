import 'package:material_ui/material_ui.dart';
import 'store.dart';
import 'validation.dart';

class StudentEditor extends StatefulWidget {
  const StudentEditor({
    super.key,
    this.entry,
    this.availableClasses = const [],
    this.availableTownships = const [],
  });

  final Entry? entry;
  final List<String> availableClasses;
  final List<String> availableTownships;

  @override
  State<StudentEditor> createState() => _StudentEditorState();
}

class _StudentEditorState extends State<StudentEditor> {
  static const List<String> defaultClassOptions = [
    'AI Class',
    'Robotics Class',
    'Python Programming',
    'Flutter Mobile App',
    'Web Development',
    'Basic Computer',
  ];

  static const List<String> defaultTownshipOptions = [
    'Magway',
    'Yenangyaung',
    'Chauk',
    'Minbu',
    'Pakokku',
    'Taungdwingyi',
    'Aunglan',
    'Kamayut',
    'Hlaing',
    'Sanchaung',
    'Bahan',
    'Tamwe',
    'Yankin',
    'Thingangyun',
    'South Okkalapa',
    'North Okkalapa',
    'Insein',
    'Mingaladon',
    'Mayangone',
    'Latha',
    'Lanmadaw',
    'Pabedan',
    'Kyauktada',
    'Botahtaung',
    'Pazundaung',
    'Dagon',
    'Ahlone',
    'Kyeemyindaing',
    'Chanayethazan',
    'Mahaaungmyay',
    'Chanmyathazi',
    'Pyigyidagun',
    'Aungmyaythazan',
    'Amarapura',
    'Naypyidaw',
  ];

  static const String customOptionKey = '__custom__';

  final form = GlobalKey<FormState>();
  late final List<TextEditingController> fields;
  late final List<String> classOptions;
  late final List<String> townshipOptions;

  // Custom input toggle flags for indices: 4 (class1), 6 (class2), 8 (class3), 11 (township)
  final Map<int, bool> customMode = {};

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    fields = [
      e?.name,
      e?.email,
      e?.value,
      e?.phone2,
      e?.class1,
      e?.date1,
      e?.class2,
      e?.date2,
      e?.class3,
      e?.date3,
      e?.country,
      e?.township,
      e?.joinDate,
      e?.address,
    ].map((s) => TextEditingController(text: s ?? '')).toList();

    classOptions = {
      ...defaultClassOptions,
      ...widget.availableClasses.map((s) => s.trim()).where((s) => s.isNotEmpty),
      if (e != null) ...[e.class1, e.class2, e.class3, ...e.classes].map((s) => s.trim()).where((s) => s.isNotEmpty),
    }.toList()
      ..sort();

    townshipOptions = {
      ...defaultTownshipOptions,
      ...widget.availableTownships.map((s) => s.trim()).where((s) => s.isNotEmpty),
      if (e != null && e.township.trim().isNotEmpty) e.township.trim(),
    }.toList()
      ..sort();
  }

  @override
  void dispose() {
    for (final field in fields) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> pickDate(int index) async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(fields[index].text) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date != null) {
      fields[index].text =
          '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> openOptionPicker({
    required int fieldIndex,
    required String label,
    required List<String> options,
  }) async {
    final currentVal = fields[fieldIndex].text.trim();
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              leading: IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(sheetContext),
              ),
              title: Text('Choose $label'),
              actions: [
                TextButton.icon(
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Back'),
                  onPressed: () => Navigator.pop(sheetContext),
                ),
              ],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.clear),
                    title: const Text('-- None / Clear --'),
                    onTap: () => Navigator.pop(sheetContext, ''),
                  ),
                  for (final opt in options)
                    ListTile(
                      leading: Icon(
                        currentVal == opt ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      ),
                      title: Text(opt),
                      onTap: () => Navigator.pop(sheetContext, opt),
                    ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.edit),
                    title: const Text('Other (Type custom...)'),
                    onTap: () => Navigator.pop(sheetContext, customOptionKey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (selected == null || !mounted) return;
    setState(() {
      if (selected == customOptionKey) {
        customMode[fieldIndex] = true;
        if (options.contains(fields[fieldIndex].text.trim())) {
          fields[fieldIndex].clear();
        }
      } else if (selected.isEmpty) {
        customMode[fieldIndex] = false;
        fields[fieldIndex].clear();
      } else {
        customMode[fieldIndex] = false;
        fields[fieldIndex].text = selected;
      }
    });
  }

  Widget buildOptionSelector({
    required int fieldIndex,
    required String label,
    required List<String> options,
  }) {
    final currentText = fields[fieldIndex].text.trim();
    final isCustom = customMode[fieldIndex] == true ||
        (currentText.isNotEmpty && !options.contains(currentText));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => openOptionPicker(
              fieldIndex: fieldIndex,
              label: label,
              options: options,
            ),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                suffixIcon: const Icon(Icons.arrow_drop_down),
              ),
              child: Text(
                isCustom
                    ? 'Other (Type custom...)'
                    : (currentText.isEmpty ? '-- None / Select --' : currentText),
                style: TextStyle(
                  color: currentText.isEmpty && !isCustom
                      ? Theme.of(context).hintColor
                      : Theme.of(context).textTheme.bodyLarge?.color,
                ),
              ),
            ),
          ),
          if (isCustom) ...[
            const SizedBox(height: 8),
            TextFormField(
              controller: fields[fieldIndex],
              decoration: InputDecoration(
                labelText: 'Custom $label',
                border: const OutlineInputBorder(),
                prefixIcon: IconButton(
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () {
                    setState(() {
                      customMode[fieldIndex] = false;
                      fields[fieldIndex].clear();
                    });
                  },
                ),
                suffixIcon: IconButton(
                  tooltip: 'Choose from list',
                  icon: const Icon(Icons.list),
                  onPressed: () => openOptionPicker(
                    fieldIndex: fieldIndex,
                    label: label,
                    options: options,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labels = [
      'Name',
      'Gmail / Email',
      'Phone Number 1',
      'Phone Number 2',
      'Joined Class 1',
      'Joined Date 1',
      'Joined Class 2',
      'Joined Date 2',
      'Joined Class 3',
      'Joined Date 3',
      'Country',
      'Township',
      'Joined date (source text)',
      'Address',
    ];
    final e = widget.entry;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(e == null ? 'Add contact' : 'Edit contact'),
      ),
      body: Form(
        key: form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (e != null)
                Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Saved Contact Summary', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        SelectableText(
                          [
                            'Name: ${e.name}',
                            if (e.email.isNotEmpty) 'Email: ${e.email}',
                            if (e.value.isNotEmpty) 'Phone 1: ${e.value}',
                            if (e.phone2.isNotEmpty) 'Phone 2: ${e.phone2}',
                            if (e.class1.isNotEmpty || e.date1.isNotEmpty) 'Class 1: ${e.class1} (${e.date1})',
                            if (e.class2.isNotEmpty || e.date2.isNotEmpty) 'Class 2: ${e.class2} (${e.date2})',
                            if (e.class3.isNotEmpty || e.date3.isNotEmpty) 'Class 3: ${e.class3} (${e.date3})',
                            if (e.country.isNotEmpty) 'Country: ${e.country}',
                            if (e.township.isNotEmpty) 'Township: ${e.township}',
                            if (e.joinDate.isNotEmpty) 'Join Date (Source): ${e.joinDate}',
                            if (e.address.isNotEmpty) 'Address: ${e.address}',
                            if (e.operatorLabel.isNotEmpty) 'Operator: ${e.operatorLabel}',
                          ].join('\n'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (e?.sourcePhone.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SelectableText(
                    'Source phone (unconfirmed; never sent automatically): ${e!.sourcePhone}\nVerify independently before entering a phone number.',
                  ),
                ),
              if (e?.classes.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('Source joined classes: ${e!.classes.join(', ')}'),
                ),
              for (var i = 0; i < labels.length; i++)
                if ([4, 6, 8].contains(i))
                  buildOptionSelector(
                    fieldIndex: i,
                    label: labels[i],
                    options: classOptions,
                  )
                else if (i == 11)
                  buildOptionSelector(
                    fieldIndex: i,
                    label: labels[i],
                    options: townshipOptions,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: fields[i],
                      decoration: InputDecoration(
                        labelText: labels[i],
                        border: const OutlineInputBorder(),
                        suffixIcon: [5, 7, 9].contains(i) ? const Icon(Icons.calendar_today) : null,
                      ),
                      keyboardType: i == 2 || i == 3
                          ? TextInputType.phone
                          : i == 1
                              ? TextInputType.emailAddress
                              : TextInputType.text,
                      readOnly: [5, 7, 9].contains(i),
                      onTap: [5, 7, 9].contains(i) ? () => pickDate(i) : null,
                      validator: (s) {
                        final text = (s ?? '').trim();
                        if (i == 0 && text.isEmpty) return 'Enter a name';
                        if ((i == 2 || i == 3) && text.isNotEmpty && !validPhone(text)) {
                          return 'Enter a valid phone number';
                        }
                        return null;
                      },
                    ),
                  ),
              if (e?.sourceRaw.isNotEmpty == true)
                ExpansionTile(
                  title: const Text('Source details'),
                  children: [Padding(padding: const EdgeInsets.all(8), child: SelectableText(e!.sourceRaw))],
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                icon: const Icon(Icons.save),
                label: const Text('Save'),
                onPressed: () {
                  if (form.currentState!.validate()) {
                    final v = fields.map((f) => f.text.trim()).toList();
                    Navigator.pop(
                      context,
                      Entry(
                        e?.id,
                        v[0],
                        v[2],
                        email: v[1],
                        phone2: v[3],
                        class1: v[4],
                        date1: v[5],
                        class2: v[6],
                        date2: v[7],
                        class3: v[8],
                        date3: v[9],
                        country: v[10],
                        township: v[11],
                        joinDate: v[12],
                        address: v[13],
                        classes: e?.classes ?? const [],
                        operatorLabel: e?.operatorLabel ?? '',
                        sourcePhone: e?.sourcePhone ?? '',
                        sourceRaw: e?.sourceRaw ?? '',
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}