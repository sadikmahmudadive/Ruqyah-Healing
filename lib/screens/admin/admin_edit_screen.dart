import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../admin/admin_repository.dart';
import '../../admin/admin_resources.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/modern_card.dart';
import '../../widgets/app_background.dart';
import '../practitioner/practitioner_ui.dart';

/// The result of reading a form: what to write, or what is wrong.
class AdminFormResult {
  const AdminFormResult({this.changes = const {}, this.errors = const {}});

  final Map<String, dynamic> changes;
  final Map<String, String> errors;
}

/// Turns what was typed into the fields to write.
///
/// An edit returns only the fields that differ from [original], so parts of
/// the document this form does not show (a course's modules, a therapist's
/// schedule) are never touched. A create returns every filled field.
AdminFormResult collectAdminForm(
  AdminResource resource, {
  required Map<String, dynamic>? original,
  required Map<String, String> text,
  required Map<String, dynamic> choices,
}) {
  final changes = <String, dynamic>{};
  final errors = <String, String>{};
  final editing = original != null;

  for (final f in resource.fields) {
    if (f.type == AdminFieldType.readOnly) continue;
    dynamic value;
    final raw = (text[f.key] ?? '').trim();

    switch (f.type) {
      case AdminFieldType.text:
      case AdminFieldType.multiline:
        value = raw;
        final isUrl = f.key.endsWith('_url');
        if (isUrl &&
            raw.isNotEmpty &&
            !RegExp(r'^https?://\S+$').hasMatch(raw)) {
          errors[f.key] = 'Enter a full http(s) address.';
        }
      case AdminFieldType.integer:
        if (raw.isEmpty) {
          value = null;
        } else {
          value = int.tryParse(raw);
          if (value == null) errors[f.key] = 'Enter a whole number.';
        }
      case AdminFieldType.decimal:
        if (raw.isEmpty) {
          value = null;
        } else {
          value = double.tryParse(raw);
          if (value == null) errors[f.key] = 'Enter a number.';
        }
      case AdminFieldType.list:
        value = [
          for (final line in (text[f.key] ?? '').split('\n'))
            if (line.trim().isNotEmpty) line.trim(),
        ];
      case AdminFieldType.boolean:
        value = choices[f.key] == true;
      case AdminFieldType.select:
        value = choices[f.key];
        if (value == null || '$value'.isEmpty) value = null;
      case AdminFieldType.readOnly:
        continue;
    }

    final empty = value == null || value == '';
    if (f.required && empty) {
      errors[f.key] = 'Required.';
      continue;
    }
    if (errors.containsKey(f.key)) continue;

    if (editing) {
      // An emptied number is written as null, not as zero.
      final before = f.type == AdminFieldType.boolean
          ? original[f.key] ==
                true // a missing flag reads as off
          : original[f.key];
      if (!_same(before, value)) changes[f.key] = value;
    } else if (!empty || f.type == AdminFieldType.boolean) {
      changes[f.key] = value;
    }
  }
  return AdminFormResult(changes: changes, errors: errors);
}

bool _same(dynamic a, dynamic b) {
  if (a is List && b is List) return listEquals(a, b);
  if (a is num && b is num) return a == b;
  // Missing and empty read the same.
  return (a ?? '') == (b ?? '');
}

/// Add or edit one document, with a form drawn from the resource's fields.
class AdminEditScreen extends StatefulWidget {
  const AdminEditScreen({
    super.key,
    required this.resource,
    required this.repository,
    this.doc,
  });

  final AdminResource resource;
  final AdminRepository repository;

  /// The document to edit; null to create one.
  final AdminDoc? doc;

  @override
  State<AdminEditScreen> createState() => _AdminEditScreenState();
}

class _AdminEditScreenState extends State<AdminEditScreen> {
  final Map<String, TextEditingController> _text = {};
  final Map<String, dynamic> _choices = {};
  Map<String, String> _errors = {};
  bool _saving = false;

  AdminResource get _r => widget.resource;
  bool get _editing => widget.doc != null;

  @override
  void initState() {
    super.initState();
    final data = widget.doc?.data ?? const <String, dynamic>{};
    for (final f in _r.fields) {
      final v = data[f.key];
      switch (f.type) {
        case AdminFieldType.boolean:
          // Some flags start on (a new wallpaper or topic is visible).
          _choices[f.key] = _editing ? v == true : f.startsOn;
        case AdminFieldType.select:
          _choices[f.key] = v is String && v.isNotEmpty
              ? v
              : (_editing || !f.required ? null : f.options.first);
        case AdminFieldType.list:
          _text[f.key] = TextEditingController(
            text: v is List ? v.join('\n') : '',
          );
        case AdminFieldType.readOnly:
          break;
        default:
          _text[f.key] = TextEditingController(text: v == null ? '' : '$v');
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final result = collectAdminForm(
      _r,
      original: widget.doc?.data,
      text: {for (final e in _text.entries) e.key: e.value.text},
      choices: _choices,
    );
    setState(() => _errors = result.errors);
    if (result.errors.isNotEmpty) {
      HapticFeedback.heavyImpact();
      return;
    }
    if (_editing && result.changes.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _saving = true);
    try {
      final data = {...result.changes};
      if (_editing) {
        await widget.repository.update(_r.collection, widget.doc!.id, data);
      } else {
        final createdAt = _r.createdAtKey;
        if (createdAt != null) {
          data[createdAt] = DateTime.now().toIso8601String();
        }
        await widget.repository.create(_r.collection, data);
      }
      if (!mounted) return;
      AppToast.show(
        context,
        title: _editing ? 'Saved' : 'Created',
        message: 'The ${_r.singular} was ${_editing ? 'updated' : 'added'}.',
        type: ToastType.success,
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('AdminEdit could not save: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.show(
        context,
        title: 'Not saved',
        message: 'Could not save. Check your connection and try again.',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.doc?.data ?? const <String, dynamic>{};
    return Theme(
      data: practitionerFormTheme(context),
      child: AppScaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          title: Text(
            _editing ? 'Edit ${_r.singular}' : 'New ${_r.singular}',
            style: AppType.title.copyWith(color: context.headerInk),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            for (final f in _r.fields) ...[
              _field(f, data[f.key]),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                _saving ? 'Saving…' : (_editing ? 'Save changes' : 'Create'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(AdminField f, dynamic original) {
    final label = f.required ? '${f.label} *' : f.label;
    switch (f.type) {
      case AdminFieldType.readOnly:
        return ModernCard(
          radius: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                f.label,
                style: AppType.caption.copyWith(color: context.textSecondary),
              ),
              const SizedBox(height: 2),
              Text(
                original == null || '$original'.isEmpty ? '–' : '$original',
                style: AppType.body.copyWith(color: context.textPrimary),
              ),
            ],
          ),
        );
      case AdminFieldType.boolean:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(f.label),
          value: _choices[f.key] == true,
          onChanged: (v) => setState(() => _choices[f.key] = v),
        );
      case AdminFieldType.select:
        final current = _choices[f.key] as String?;
        final options = [
          ...f.options,
          if (current != null && !f.options.contains(current)) current,
        ];
        return DropdownButtonFormField<String>(
          initialValue: current,
          isExpanded: true,
          decoration: _decoration(label, f),
          items: [
            if (!f.required)
              const DropdownMenuItem<String>(value: null, child: Text('–')),
            for (final o in options)
              DropdownMenuItem(value: o, child: Text(o.replaceAll('_', ' '))),
          ],
          onChanged: (v) => setState(() => _choices[f.key] = v),
        );
      case AdminFieldType.multiline:
      case AdminFieldType.list:
        return TextField(
          controller: _text[f.key],
          minLines: 3,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          decoration: _decoration(label, f),
        );
      case AdminFieldType.integer:
      case AdminFieldType.decimal:
        return TextField(
          controller: _text[f.key],
          keyboardType: TextInputType.numberWithOptions(
            decimal: f.type == AdminFieldType.decimal,
          ),
          decoration: _decoration(label, f),
        );
      case AdminFieldType.text:
        return TextField(
          controller: _text[f.key],
          keyboardType: f.key.endsWith('_url')
              ? TextInputType.url
              : TextInputType.text,
          decoration: _decoration(label, f),
        );
    }
  }

  InputDecoration _decoration(String label, AdminField f) => InputDecoration(
    labelText: label,
    helperText: f.help,
    errorText: _errors[f.key],
  );
}
