import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../services/booking_service.dart';
import '../../services/practitioner_appointments.dart';
import '../../theme/app_theme.dart';
import 'practitioner_buttons.dart';
import 'practitioner_ui.dart';

const _maxNotes = 1000;

/// The notes a practitioner writes to close a session. Pops `true` once the
/// session is saved as completed.
class SessionNotesScreen extends StatefulWidget {
  final AppointmentModel appointment;
  final PractitionerAppointments repository;

  const SessionNotesScreen({
    super.key,
    required this.appointment,
    required this.repository,
  });

  @override
  State<SessionNotesScreen> createState() => _SessionNotesScreenState();
}

class _SessionNotesScreenState extends State<SessionNotesScreen> {
  final _happened = TextEditingController();
  final _recommendations = TextEditingController();
  final _points = TextEditingController();
  bool _saving = false;
  bool _tried = false;

  bool get _hasPoints {
    final type = widget.appointment.therapyType;
    return type.startsWith('Hijama_') || type.startsWith('Acupuncture_');
  }

  @override
  void dispose() {
    _happened.dispose();
    _recommendations.dispose();
    _points.dispose();
    super.dispose();
  }

  bool get _tooLong =>
      _happened.text.trim().length > _maxNotes ||
      _recommendations.text.trim().length > _maxNotes;

  String? _error(TextEditingController c) =>
      _tried && c.text.trim().length > _maxNotes
      ? context.tr('prac_notes_too_long')
      : null;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _tried = true);
    if (_tooLong) return;
    setState(() => _saving = true);
    String? orNull(String s) => s.trim().isEmpty ? null : s.trim();
    final log = SessionLog(
      pointsTreated: _hasPoints
          ? [
              for (final p in _points.text.split(','))
                if (p.trim().isNotEmpty) p.trim(),
            ]
          : const [],
      patientReaction: orNull(_happened.text),
      practitionerRecommendations: orNull(_recommendations.text),
    );
    try {
      await widget.repository.complete(widget.appointment.appointmentId, log);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.tr('prac_save_failed'))));
    }
  }

  Widget _field(
    Key key,
    TextEditingController c,
    String label, {
    int lines = 4,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextField(
      key: key,
      controller: c,
      minLines: lines,
      maxLines: lines + 2,
      onChanged: (_) {
        if (_tried) setState(() {});
      },
      decoration: InputDecoration(
        labelText: label,
        errorText: _error(c),
        alignLabelWithHint: true,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: practitionerFormTheme(context),
      child: Scaffold(
        backgroundColor: context.pageBg,
        appBar: AppBar(
          backgroundColor: context.pageBg,
          title: Text(
            patientLabel(widget.appointment),
            style: TextStyle(color: context.textPrimary),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            _field(
              const Key('notes_happened'),
              _happened,
              context.tr('prac_what_happened'),
            ),
            _field(
              const Key('notes_recommendations'),
              _recommendations,
              context.tr('prac_recommendations'),
            ),
            if (_hasPoints)
              _field(
                const Key('notes_points'),
                _points,
                context.tr('prac_points_treated'),
                lines: 1,
              ),
            FilledButton(
              key: const Key('save_notes'),
              onPressed: _saving ? null : _save,
              style: practitionerFilledStyle(
                context,
                minimumSize: const Size.fromHeight(50),
              ),
              child: Text(context.tr('prac_save_notes')),
            ),
          ],
        ),
      ),
    );
  }
}
