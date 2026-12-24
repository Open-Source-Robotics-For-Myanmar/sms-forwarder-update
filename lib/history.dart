import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'store.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, this.store});
  final Store? store;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> with WidgetsBindingObserver {
  static const channel = MethodChannel('sms_forwarder/history');
  bool? granted;
  bool denied = false;
  bool loading = false;
  String? error;
  int generation = 0;
  int? selectedThread;
  List<Map<Object?, Object?>> messages = [];
  final Set<String> selectedMessages = {};
  bool selectionMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    final current = ++generation;
    setState(() {
      loading = true;
      error = null;
    });

    final combined = <Map<Object?, Object?>>[];
    if (widget.store != null) {
      try {
        final logs = await widget.store!.listSentLogs();
        for (final log in logs) {
          combined.add({
            'logId': log.id,
            'threadId': log.address.hashCode,
            'address': log.address,
            'body': log.body,
            'date': log.sentAtMs,
            'type': 2,
            'source': 'app_log',
            'status': log.status,
            'recipientName': log.recipientName,
          });
        }
      } catch (_) {}
    }

    try {
      final allowed =
          await channel.invokeMethod<bool>('permissionStatus') ?? false;
      final records = allowed
          ? await channel.invokeListMethod<Object?>('readHistory')
          : null;
      if (!mounted || current != generation) return;
      if (records != null) {
        for (final e in records) {
          if (e is Map) {
            final m = Map<Object?, Object?>.from(e);
            m['source'] = 'device_sms';
            combined.add(m);
          }
        }
      }
      combined.sort(
        (a, b) =>
            ((b['date'] as int?) ?? 0).compareTo((a['date'] as int?) ?? 0),
      );
      setState(() {
        granted = allowed;
        if (!allowed && combined.isEmpty) selectedThread = null;
        messages = combined;
        selectedMessages.removeWhere(
          (key) => !combined.any((m) => messageKey(m) == key),
        );
        if (selectedMessages.isEmpty) selectionMode = false;
        loading = false;
      });
    } catch (_) {
      if (!mounted || current != generation) return;
      combined.sort(
        (a, b) =>
            ((b['date'] as int?) ?? 0).compareTo((a['date'] as int?) ?? 0),
      );
      setState(() {
        messages = combined;
        selectedMessages.removeWhere(
          (key) => !combined.any((m) => messageKey(m) == key),
        );
        if (selectedMessages.isEmpty) selectionMode = false;
        loading = false;
        error = combined.isEmpty
            ? 'Unable to read SMS history. Try refresh or check Android permissions.'
            : null;
      });
    }
  }

  Future<void> request() async {
    ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final allowed =
          await channel.invokeMethod<bool>('requestPermission') ?? false;
      if (!mounted) return;
      setState(() {
        granted = allowed;
        denied = !allowed;
        loading = false;
      });
      if (allowed) await refresh();
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = 'Unable to request SMS history permission.';
        });
      }
    }
  }

  Future<void> deleteMessage(Map<Object?, Object?> message) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete history?'),
        content: const Text('Delete this SMS history entry?'),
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
    if (confirmed != true) return;

    try {
      if (message['source'] == 'app_log') {
        final id = message['logId'] as int?;
        if (id == null || widget.store == null) return;
        await widget.store!.deleteSentLog(id);
      } else {
        final smsId = message['_id'] as int?;
        if (smsId == null) return;
        await channel.invokeMethod<bool>('deleteHistory', {'_id': smsId});
      }
      if (mounted) await refresh();
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to delete SMS history.');
      }
    }
  }

  String messageKey(Map<Object?, Object?> message) {
    if (message['source'] == 'app_log') {
      return 'app_${message['logId']}';
    }
    return 'device_${message['_id']}';
  }

  void toggleMessageSelection(Map<Object?, Object?> message) {
    final key = messageKey(message);
    setState(() {
      selectionMode = true;
      if (selectedMessages.contains(key)) {
        selectedMessages.remove(key);
        if (selectedMessages.isEmpty) selectionMode = false;
      } else {
        selectedMessages.add(key);
      }
    });
  }

  void toggleThreadSelection(List<Map<Object?, Object?>> thread) {
    setState(() {
      selectionMode = true;
      final keys = thread.map(messageKey).toSet();
      final allSelected = keys.every(selectedMessages.contains);
      if (allSelected) {
        selectedMessages.removeAll(keys);
        if (selectedMessages.isEmpty) selectionMode = false;
      } else {
        selectedMessages.addAll(keys);
      }
    });
  }

  Future<void> deleteSelected(List<Map<Object?, Object?>> visible) async {
    final selected = visible
        .where((message) => selectedMessages.contains(messageKey(message)))
        .toList();
    if (selected.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete selected history?'),
        content: Text('Delete ${selected.length} selected history entries?'),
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
    if (confirmed != true) return;

    try {
      final deviceIds = <int>[];
      for (final message in selected) {
        if (message['source'] == 'app_log') {
          final id = message['logId'] as int?;
          if (id != null && widget.store != null) {
            await widget.store!.deleteSentLog(id);
          }
        } else {
          final smsId = message['_id'] as int?;
          if (smsId != null) deviceIds.add(smsId);
        }
      }
      if (deviceIds.isNotEmpty) {
        await channel.invokeMethod<bool>('deleteHistory', {'ids': deviceIds});
      }
      selectedMessages.clear();
      selectionMode = false;
      if (mounted) await refresh();
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Unable to delete selected SMS history.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final threads = <int, List<Map<Object?, Object?>>>{};
    for (final message in messages) {
      final tid =
          (message['threadId'] as int?) ??
          ((message['address'] as String?) ?? 'Unknown').hashCode;
      threads.putIfAbsent(tid, () => []).add(message);
    }
    final selected = threads[selectedThread];
    final visible = selectedThread != null
        ? (selected ?? const <Map<Object?, Object?>>[])
        : messages;
    final visibleKeys = visible.map(messageKey).toSet();
    final allVisibleSelected =
        visibleKeys.isNotEmpty && visibleKeys.every(selectedMessages.contains);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              if (selectedThread != null)
                IconButton(
                  tooltip: 'Back to conversations',
                  onPressed: () => setState(() => selectedThread = null),
                  icon: const Icon(Icons.arrow_back),
                ),
              Expanded(
                child: Text(
                  selectionMode
                      ? '${selectedMessages.length} selected'
                      : (selected == null
                            ? 'SMS History'
                            : (selected.first['address'] as String? ??
                                  'Unknown')),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (selectionMode)
                IconButton(
                  tooltip: 'Cancel selection',
                  onPressed: () {
                    setState(() {
                      selectionMode = false;
                      selectedMessages.clear();
                    });
                  },
                  icon: const Icon(Icons.close),
                ),
              if (messages.isNotEmpty)
                IconButton(
                  tooltip: allVisibleSelected
                      ? 'Clear visible selection'
                      : 'Select all',
                  onPressed: () {
                    setState(() {
                      if (allVisibleSelected) {
                        selectedMessages.removeAll(visibleKeys);
                        if (selectedMessages.isEmpty) selectionMode = false;
                      } else {
                        selectedMessages.addAll(visibleKeys);
                        selectionMode = true;
                      }
                    });
                  },
                  icon: Icon(
                    allVisibleSelected
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                  ),
                ),
              if (selectedMessages.isNotEmpty)
                IconButton(
                  tooltip: 'Delete selected',
                  onPressed: () => deleteSelected(messages),
                  icon: const Icon(Icons.delete),
                ),
              IconButton(
                tooltip: 'Refresh history',
                onPressed: loading ? null : refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: CircularProgressIndicator(),
          )
        else if (error != null)
          Padding(padding: const EdgeInsets.all(16), child: Text(error!))
        else if (granted == false && messages.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text(
                  'Allow read-only access to SMS inbox and sent messages on this device. Messages stay on this device; no default SMS app change is needed.',
                ),
                if (denied)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'SMS history permission denied. You can enable it in Android app settings.',
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: request,
                  child: const Text('Allow SMS history'),
                ),
              ],
            ),
          )
        else if (messages.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No inbox or sent SMS found.'),
          )
        else if (selectedThread != null && selected == null)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('This conversation is no longer available.'),
          )
        else if (selected != null)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (final message in selected.reversed)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Checkbox(
                        value: selectedMessages.contains(messageKey(message)),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              selectedMessages.add(messageKey(message));
                              selectionMode = true;
                            } else {
                              selectedMessages.remove(messageKey(message));
                              if (selectedMessages.isEmpty) {
                                selectionMode = false;
                              }
                            }
                          });
                        },
                      ),
                      title: Text(message['body'] as String? ?? ''),
                      subtitle: Text(
                        [
                          message['type'] == 2 ? 'Sent' : 'Received',
                          if (message['recipientName'] != null &&
                              (message['recipientName'] as String).isNotEmpty)
                            message['recipientName'] as String,
                          if (message['status'] != null &&
                              (message['status'] as String).isNotEmpty)
                            message['status'] as String,
                          DateTime.fromMillisecondsSinceEpoch(
                            (message['date'] as int?) ?? 0,
                          ).toLocal().toString(),
                        ].join(' · '),
                      ),
                      trailing: selectionMode
                          ? null
                          : IconButton(
                              tooltip: 'Delete',
                              icon: const Icon(Icons.delete),
                              onPressed: () => deleteMessage(message),
                            ),
                      onTap: () {
                        if (selectionMode) {
                          toggleMessageSelection(message);
                        } else {
                          toggleMessageSelection(message);
                        }
                      },
                      onLongPress: () => toggleMessageSelection(message),
                    ),
                  ),
              ],
            ),
          )
        else
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: threads.length,
              itemBuilder: (context, index) {
                final entry = threads.entries.elementAt(index);
                final latest = entry.value.first;
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: selectionMode
                        ? Checkbox(
                            value: entry.value.every(
                              (message) => selectedMessages.contains(
                                messageKey(message),
                              ),
                            ),
                            onChanged: (_) =>
                                toggleThreadSelection(entry.value),
                          )
                        : const CircleAvatar(
                            child: Icon(Icons.chat_bubble_outline),
                          ),
                    title: Text(
                      latest['address'] as String? ?? 'Unknown',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      latest['body'] as String? ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Text('${entry.value.length}'),
                    onTap: () {
                      if (selectionMode) {
                        toggleThreadSelection(entry.value);
                      } else {
                        setState(() => selectedThread = entry.key);
                      }
                    },
                    onLongPress: () => toggleThreadSelection(entry.value),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
