import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/symptom_journal.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/page_transitions.dart';
import '../widgets/modern_card.dart';
import '../widgets/skeletons.dart';
import 'symptom_journal_screen.dart';

/// A practitioner's view: their own code, and the patients who shared a
/// journal with them.
class PatientJournalsScreen extends StatefulWidget {
  final JournalRepository? repository;

  const PatientJournalsScreen({super.key, this.repository});

  @override
  State<PatientJournalsScreen> createState() => _PatientJournalsScreenState();
}

class _PatientJournalsScreenState extends State<PatientJournalsScreen> {
  late final JournalRepository _repo =
      widget.repository ?? FirestoreJournalRepository();

  String? _code;
  Stream<List<JournalGrant>>? _patients;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await _repo.me();
      if (!mounted) return;
      if (me == null || !me.isPractitioner) {
        setState(() => _problem = 'This page is for practitioner accounts.');
        return;
      }
      setState(() => _patients = _repo.grantedTo(me.uid));
      final code = await _repo.shareCode(me);
      if (mounted) setState(() => _code = code);
    } catch (_) {
      if (mounted) {
        setState(() => _problem = 'Could not load. Try again later.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.textSecondary);
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        title: const Text('Patient journals'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_problem != null) Text(_problem!, style: muted),
          if (_code != null)
            ModernCard(
              onTap: () {
                Clipboard.setData(ClipboardData(text: _code!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Code copied.')),
                );
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your code (tap to copy)', style: muted),
                  const SizedBox(height: 4),
                  Text(
                    _code!,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                      color: context.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Give it to a patient so they can share their journal.',
                    style: muted,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),
          if (_patients == null && _problem == null) const SkeletonList(),
          if (_patients != null)
            StreamBuilder<List<JournalGrant>>(
              stream: _patients,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('Could not load patients.', style: muted);
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SkeletonList();
                }
                final grants = snapshot.data ?? const [];
                if (grants.isEmpty) {
                  return Text('No patient has shared yet.', style: muted);
                }
                return Column(
                  children: [
                    for (final grant in grants)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ModernCard(
                          onTap: () => Navigator.of(context).push(
                            AppPageRoute.sharedAxis(
                              SymptomJournalScreen(
                                patientUid: grant.patientUid,
                                patientName: grant.patientName,
                                repository: _repo,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  grant.patientName,
                                  style: TextStyle(color: context.textPrimary),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: context.textSecondary,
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
