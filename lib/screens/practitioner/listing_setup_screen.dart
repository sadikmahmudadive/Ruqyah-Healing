import 'package:flutter/material.dart';

import '../../localization/app_localizations.dart';
import '../../localization/phrases.dart';
import '../../models/therapist_model.dart';
import '../../services/practitioner_listing.dart';
import '../../services/symptom_journal.dart';
import '../../widgets/animations/page_transitions.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modern_card.dart';
import 'weekly_hours_editor.dart';
import 'practitioner_buttons.dart';
import 'practitioner_ui.dart';
import '../../widgets/app_background.dart';

/// The times a new listing starts with.
const _defaultHours = {
  'Mon': ['9:00 AM', '10:30 AM', '12:30 PM', '3:00 PM'],
  'Tue': ['9:00 AM', '10:30 AM', '12:30 PM', '3:00 PM'],
  'Wed': ['9:00 AM', '10:30 AM', '12:30 PM', '3:00 PM'],
  'Thu': ['9:00 AM', '10:30 AM', '12:30 PM', '3:00 PM'],
  'Fri': ['9:00 AM', '10:30 AM', '12:30 PM', '3:00 PM'],
};

/// Opens the listing form for [me]; [existing] edits it instead of making one.
void openListingSetup(
  BuildContext context,
  JournalUser me,
  ListingRepository listings,
  TherapistModel? existing,
) {
  Navigator.of(context).push(
    AppPageRoute.sharedAxis(
      ListingSetupScreen(
        uid: me.uid,
        role: me.role,
        name: me.name,
        repository: listings,
        existing: existing,
      ),
    ),
  );
}

/// Makes (or, with [existing], edits) the practitioner's listing. Pops `true`
/// once it is saved.
class ListingSetupScreen extends StatefulWidget {
  final String uid;
  final String role;
  final String name;
  final ListingRepository repository;
  final TherapistModel? existing;

  const ListingSetupScreen({
    super.key,
    required this.uid,
    required this.role,
    required this.name,
    required this.repository,
    this.existing,
  });

  @override
  State<ListingSetupScreen> createState() => _ListingSetupScreenState();
}

class _ListingSetupScreenState extends State<ListingSetupScreen> {
  late final _name = TextEditingController(
    text: widget.existing?.name ?? widget.name,
  );
  late final _years = TextEditingController(
    text: '${widget.existing?.experienceYears ?? 0}',
  );
  late final _fee = TextEditingController(
    text: widget.existing == null
        ? ''
        : '${widget.existing!.pricePerSession.round()}',
  );
  late final _city = TextEditingController(
    text: widget.existing?.location.city ?? '',
  );
  late final _address = TextEditingController(
    text: widget.existing?.location.chamberAddress ?? '',
  );
  late final _image = TextEditingController(
    text: widget.existing?.profileImageUrl ?? '',
  );
  late final Set<String> _specialties = {
    ...(widget.existing?.specialties ?? defaultSpecialtiesFor(widget.role)),
  };
  late Map<String, List<String>> _hours =
      widget.existing?.scheduling.weeklyHours ?? _defaultHours;

  Map<String, String> _errors = {};
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    for (final c in [_name, _years, _fee, _city, _address, _image]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = ListingDraft(
      name: _name.text,
      specialties: [
        for (final s in kSpecialties)
          if (_specialties.contains(s)) s,
      ],
      experienceYears: int.tryParse(_years.text.trim()) ?? -1,
      fee: int.tryParse(_fee.text.trim()) ?? 0,
      city: _city.text,
      address: _address.text,
      imageUrl: _image.text,
      weeklyHours: _hours,
      practitionerType: widget.role,
    );
    final errors = validateListing(draft);
    setState(() {
      _errors = errors;
      _failed = false;
    });
    if (errors.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      if (widget.existing == null) {
        await widget.repository.create(widget.uid, draft);
      } else {
        await widget.repository.update(widget.uid, draft);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  String? _err(String key) => _errors.containsKey(key)
      ? context.tr('prac_err_${key == 'experience' ? 'experience' : key}')
      : null;

  Widget _field(
    String key,
    TextEditingController c,
    String label, {
    String? error,
    TextInputType? type,
    int? maxLength,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextField(
      key: ValueKey('field_$key'),
      controller: c,
      keyboardType: type,
      maxLength: maxLength,
      decoration: InputDecoration(
        labelText: label,
        errorText: error,
        counterText: '',
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: practitionerFormTheme(context),
      child: AppScaffold(
        appBar: AppBar(
          title: Text(
            context.tr(
              widget.existing == null
                  ? 'prac_setup_listing'
                  : 'prac_edit_listing',
            ),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            if (_errors.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Text(
                  context.tr('prac_fix_fields'),
                  style: const TextStyle(
                    color: Color(0xFFD93025),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            _field(
              'name',
              _name,
              context.tr('prac_name'),
              error: _err('name'),
              maxLength: 80,
            ),
            Text(
              context.tr('prac_specialties'),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final s in kSpecialties)
                  FilterChip(
                    label: Text(phrase(s)),
                    selected: _specialties.contains(s),
                    onSelected: (on) => setState(
                      () => on ? _specialties.add(s) : _specialties.remove(s),
                    ),
                  ),
              ],
            ),
            if (_err('specialties') != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _err('specialties')!,
                  style: const TextStyle(
                    color: Color(0xFFD93025),
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 14),
            _field(
              'years',
              _years,
              context.tr('prac_experience'),
              error: _err('experience'),
              type: TextInputType.number,
              maxLength: 2,
            ),
            _field(
              'fee',
              _fee,
              context.tr('prac_fee'),
              error: _err('fee'),
              type: TextInputType.number,
              maxLength: 7,
            ),
            _field('city', _city, context.tr('prac_city'), error: _err('city')),
            _field(
              'address',
              _address,
              context.tr('prac_address'),
              maxLength: 200,
            ),
            _field(
              'image',
              _image,
              context.tr('prac_image_url'),
              type: TextInputType.url,
              maxLength: 300,
            ),
            Text(
              context.tr('prac_weekly_hours'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            WeeklyHoursEditor(
              value: _hours,
              onChanged: (v) => setState(() => _hours = v),
            ),
            if (_err('hours') != null)
              Text(
                _err('hours')!,
                style: const TextStyle(color: Color(0xFFD93025), fontSize: 12),
              ),
            if (_failed)
              ModernCard(
                child: Text(
                  context.tr('prac_save_failed'),
                  style: TextStyle(color: context.textPrimary),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('save_listing'),
              onPressed: _saving ? null : _save,
              style: practitionerFilledStyle(
                context,
                minimumSize: const Size.fromHeight(52),
              ),
              child: Text(context.tr('prac_save')),
            ),
          ],
        ),
      ),
    );
  }
}
