import 'package:flutter/material.dart';

import '../services/symptom_journal.dart';
import '../theme/app_theme.dart';
import '../widgets/modern_card.dart';
import '../widgets/skeletons.dart';

/// Where a patient adds or removes the practitioners who can open their
/// journal.
class JournalSharingScreen extends StatefulWidget {
  final JournalUser me;
  final JournalRepository repository;

  const JournalSharingScreen({
    super.key,
    required this.me,
    required this.repository,
  });

  @override
  State<JournalSharingScreen> createState() => _JournalSharingScreenState();
}

class _JournalSharingScreenState extends State<JournalSharingScreen> {
  final _code = TextEditingController();
  late final _grants = widget.repository.grantedBy(widget.me.uid);
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return yes == true;
  }

  Future<void> _add() async {
    final code = _code.text.trim().toUpperCase();
    // Anything else cannot be a code, and '/' is not a legal document id.
    if (!RegExp(r'^[A-Z0-9]{8}$').hasMatch(code)) {
      _say('A doctor code has 8 letters and numbers.');
      return;
    }
    setState(() => _busy = true);
    try {
      final found = await widget.repository.findByCode(code);
      if (!mounted) return;
      if (found == null || found.uid == widget.me.uid) {
        _say('No doctor has that code.');
      } else if (await _confirm(
        'Share with ${found.name}?',
        '${found.name} (${roleLabel(found.role)}) will be able to read, add, '
            'change and delete entries in your symptom journal.',
        'Share',
      )) {
        await widget.repository.grant(widget.me, found);
        _code.clear();
        _say('${found.name} can now open your journal.');
      }
    } catch (_) {
      _say('Could not share. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(JournalGrant grant) async {
    if (!await _confirm(
      'Remove ${grant.practitionerName}?',
      'They will no longer be able to open your journal.',
      'Remove',
    )) {
      return;
    }
    try {
      await widget.repository.revoke(widget.me.uid, grant.practitionerUid);
    } catch (_) {
      _say('Could not remove access. Check your connection and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        title: const Text('Share journal'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Ask your doctor for their code and enter it here.',
            style: TextStyle(color: context.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            decoration: const InputDecoration(labelText: 'Doctor code'),
          ),
          FilledButton(
            onPressed: _busy ? null : _add,
            child: const Text('Add doctor'),
          ),
          const SizedBox(height: 24),
          Text(
            'Who can open your journal',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<List<JournalGrant>>(
            stream: _grants,
            builder: (context, snapshot) {
              if (snapshot.hasError) return const Text('Could not load.');
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SkeletonList(count: 2);
              }
              final grants = snapshot.data ?? const [];
              if (grants.isEmpty) {
                return Text(
                  'Only you.',
                  style: TextStyle(color: context.textSecondary),
                );
              }
              return Column(
                children: [
                  for (final grant in grants)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ModernCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${grant.practitionerName} · '
                                '${roleLabel(grant.practitionerRole)}',
                                style: TextStyle(color: context.textPrimary),
                              ),
                            ),
                            TextButton(
                              onPressed: () => _remove(grant),
                              child: const Text('Remove'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
