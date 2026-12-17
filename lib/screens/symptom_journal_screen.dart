import 'dart:async';

import 'package:flutter/material.dart';

import '../data/symptom_questions.dart';
import '../services/symptom_journal.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/page_transitions.dart';
import '../widgets/modern_card.dart';
import 'journal_sharing_screen.dart';
import 'symptom_check_screen.dart';

/// The symptom journal of one patient. Without [patientUid] it is the
/// signed-in user's own; a practitioner opens it with a patient's uid.
class SymptomJournalScreen extends StatefulWidget {
  final String? patientUid;
  final String? patientName;
  final JournalRepository? repository;

  const SymptomJournalScreen({
    super.key,
    this.patientUid,
    this.patientName,
    this.repository,
  });

  @override
  State<SymptomJournalScreen> createState() => _SymptomJournalScreenState();
}

class _SymptomJournalScreenState extends State<SymptomJournalScreen> {
  late final JournalRepository _repo =
      widget.repository ?? FirestoreJournalRepository();

  /// Ids of assessment entries whose answers are shown.
  final _expanded = <String>{};
  JournalUser? _me;
  Stream<List<JournalEntry>>? _entries;
  bool _loading = true;
  bool _failed = false;

  String get _patientUid => widget.patientUid ?? _me!.uid;
  bool get _own => widget.patientUid == null || widget.patientUid == _me?.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await _repo.me();
      if (!mounted) return;
      setState(() {
        _me = me;
        _loading = false;
        if (me != null) _entries = _repo.entries(_patientUid);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Writes are not awaited by the UI: the list already shows them from the
  /// local cache, and offline they only finish once the network is back.
  void _write(Future<void> operation) {
    final messenger = ScaffoldMessenger.of(context);
    unawaited(
      operation.catchError((Object _) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not save that change.')),
        );
      }),
    );
  }

  Future<void> _openEditor([JournalEntry? entry]) async {
    final text = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EntryEditor(initial: entry?.text ?? ''),
    );
    if (text == null || !mounted) return;
    if (entry == null) {
      _write(_repo.addEntry(_patientUid, text, _me!));
    } else if (text != entry.text) {
      _write(_repo.editEntry(_patientUid, entry.id, text, _me!));
    }
  }

  Future<void> _startCheck() {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SymptomCheckScreen(
          onRecord: (record) =>
              _write(_repo.addEntry(_patientUid, record, _me!)),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(JournalEntry entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text(
          'It is removed from the medical record for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      _write(_repo.deleteEntry(_patientUid, entry.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        title: Text(
          _own ? 'Symptom Journal' : widget.patientName ?? 'Patient journal',
        ),
        actions: [
          if (_me != null && _own)
            IconButton(
              tooltip: 'Share with a doctor',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () => Navigator.of(context).push(
                AppPageRoute.sharedAxis(
                  JournalSharingScreen(me: _me!, repository: _repo),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: _entries == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add_rounded),
              label: Text(_own ? 'Add symptom' : 'Add note'),
            ),
      body: _buildBody(),
    );
  }

  Widget _assessmentButton() {
    return ModernCard(
      onTap: _startCheck,
      child: Row(
        children: [
          Icon(Icons.checklist_rounded, color: context.textPrimary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Take a pre-assessment',
              style: TextStyle(color: context.textPrimary),
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.textSecondary),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_failed) {
      return const _Message('Could not open the journal. Try again later.');
    }
    if (_me == null) {
      return const _Message('Sign in to keep a symptom journal.');
    }
    return StreamBuilder<List<JournalEntry>>(
      stream: _entries,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _Message('You cannot open this journal.');
        }
        final entries = snapshot.data;
        if (entries == null) {
          return const Center(child: CircularProgressIndicator());
        }
        // The button scrolls with the entries; pinned, it cut cards off.
        final items = <Widget>[
          if (_own) _assessmentButton(),
          for (final entry in entries)
            _EntryCard(
              entry: entry,
              expanded: _expanded.contains(entry.id),
              onToggle: () => setState(() {
                if (!_expanded.remove(entry.id)) _expanded.add(entry.id);
              }),
              onEdit: () => _openEditor(entry),
              onDelete: () => _confirmDelete(entry),
            ),
          if (entries.isEmpty) const _Message('No entries yet.'),
        ];
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (_, i) => items[i],
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  final String text;

  const _Message(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.textSecondary),
        ),
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  final JournalEntry entry;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EntryCard({
    required this.entry,
    required this.expanded,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  String _when(BuildContext context, DateTime time) {
    final local = time.toLocal();
    final formats = MaterialLocalizations.of(context);
    return '${formats.formatMediumDate(local)}, '
        '${formats.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 12, color: context.textSecondary);
    // An assessment record is its scores, a blank line, then every answer.
    final split = entry.text.contains(kAssessmentMark)
        ? entry.text.indexOf('\n\n')
        : -1;
    return ModernCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${entry.authorName} · ${roleLabel(entry.authorRole)}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed: onDelete,
              ),
            ],
          ),
          Text(
            split < 0 || expanded ? entry.text : entry.text.substring(0, split),
            style: TextStyle(color: context.textPrimary),
          ),
          if (split >= 0)
            TextButton(
              onPressed: onToggle,
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              child: Text(expanded ? 'Hide answers' : 'Show answers'),
            ),
          const SizedBox(height: 10),
          Text(_when(context, entry.createdAt), style: muted),
          if (entry.edited)
            Text(
              'Edited by ${entry.updatedByName}, '
              '${_when(context, entry.updatedAt)}',
              style: muted,
            ),
        ],
      ),
    );
  }
}

/// Sheet with one text field; pops the trimmed text.
class _EntryEditor extends StatefulWidget {
  final String initial;

  const _EntryEditor({required this.initial});

  @override
  State<_EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends State<_EntryEditor> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              maxLength: kJournalMaxLength,
              decoration: const InputDecoration(
                labelText: 'Symptoms or notes',
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _controller.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
