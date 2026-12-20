import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../admin/admin_repository.dart';
import '../../admin/admin_resources.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/modern_card.dart';
import 'admin_edit_screen.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/app_background.dart';
import '../practitioner/practitioner_ui.dart';

/// The documents of one collection, searchable, with a way to open, add and
/// (where allowed) delete them.
class AdminListScreen extends StatefulWidget {
  const AdminListScreen({
    super.key,
    required this.resource,
    required this.repository,
  });

  final AdminResource resource;
  final AdminRepository repository;

  @override
  State<AdminListScreen> createState() => _AdminListScreenState();
}

class _AdminListScreenState extends State<AdminListScreen> {
  List<AdminDoc>? _docs;
  String? _error;
  String _query = '';

  AdminResource get _r => widget.resource;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final docs = await widget.repository.list(_r.collection);
      final key = _r.sortKey;
      if (key != null) {
        docs.sort((a, b) {
          final c = _compare(a.data[key], b.data[key]);
          return _r.sortDescending ? -c : c;
        });
      }
      if (mounted) setState(() => _docs = docs);
    } catch (e) {
      debugPrint('AdminList could not load ${_r.collection}: $e');
      if (mounted) {
        setState(
          () => _error =
              'Could not load. Check your connection, or that this account '
              'is still an admin.',
        );
      }
    }
  }

  /// Missing values sort last.
  static int _compare(dynamic a, dynamic b) {
    final aEmpty = a == null || a == '';
    final bEmpty = b == null || b == '';
    if (aEmpty || bEmpty) return aEmpty == bEmpty ? 0 : (aEmpty ? 1 : -1);
    if (a is num && b is num) return a.compareTo(b);
    return '$a'.toLowerCase().compareTo('$b'.toLowerCase());
  }

  String _title(AdminDoc d) {
    final v = d.data[_r.titleKey];
    return v == null || '$v'.trim().isEmpty ? d.id : '$v';
  }

  String _subtitle(AdminDoc d) => [
    for (final k in _r.subtitleKeys)
      if (d.data[k] != null && '${d.data[k]}'.isNotEmpty)
        '${d.data[k]}'.replaceAll('_', ' '),
  ].join(' · ');

  List<AdminDoc> get _visible {
    final all = _docs ?? const <AdminDoc>[];
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return [
      for (final d in all)
        if ('${_title(d)} ${_subtitle(d)} ${d.id}'.toLowerCase().contains(q)) d,
    ];
  }

  Future<void> _open([AdminDoc? doc]) async {
    HapticFeedback.selectionClick();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminEditScreen(
          resource: _r,
          repository: widget.repository,
          doc: doc,
        ),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _delete(AdminDoc doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete this ${_r.singular}?'),
        content: Text(
          '"${_title(doc)}" will be removed for everyone. This cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repository.delete(_r.collection, doc.id);
      // A revoked code must also leave the profile, or the app would keep
      // showing the dead code instead of making a new one.
      final uid = doc.data['uid'];
      if (_r.key == 'doctor_codes' && uid is String && uid.isNotEmpty) {
        try {
          await widget.repository.update('users', uid, {'share_code': ''});
        } catch (e) {
          debugPrint('AdminList could not clear the share code: $e');
        }
      }
      if (!mounted) return;
      setState(() => _docs?.removeWhere((d) => d.id == doc.id));
      AppToast.show(
        context,
        title: 'Deleted',
        message: 'The ${_r.singular} was removed.',
        type: ToastType.success,
      );
    } catch (e) {
      debugPrint('AdminList could not delete ${doc.id}: $e');
      if (!mounted) return;
      AppToast.show(
        context,
        title: 'Not deleted',
        message: 'Could not delete. Try again.',
        type: ToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = _visible;
    return Theme(
      data: practitionerFormTheme(context),
      child: AppScaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          title: Text(
            _r.label,
            style: AppType.title.copyWith(color: context.headerInk),
          ),
        ),
        floatingActionButton: _r.canCreate
            ? FloatingActionButton.extended(
                onPressed: _open,
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                elevation: 2,
                highlightElevation: 2,
                icon: const Icon(Icons.add_rounded),
                label: Text('New ${_r.singular}'),
              )
            : null,
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search ${_r.label.toLowerCase()}',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                ),
              ),
            ),
            Expanded(child: _body(docs)),
          ],
        ),
      ),
    );
  }

  Widget _body(List<AdminDoc> docs) {
    if (_error != null) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Icon(Icons.cloud_off_rounded, size: 40, color: context.textSecondary),
          const SizedBox(height: 12),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(color: context.textPrimary),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(onPressed: _load, child: const Text('Retry')),
          ),
        ],
      );
    }
    if (_docs == null) return const SkeletonPage(count: 6);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        children: [
          if (_r.note != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _r.note!,
                style: AppType.caption.copyWith(color: context.textSecondary),
              ),
            ),
          if (docs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Text(
                _query.isEmpty ? 'Nothing here yet.' : 'Nothing found.',
                textAlign: TextAlign.center,
                style: AppType.body.copyWith(color: context.textSecondary),
              ),
            ),
          for (final d in docs) ...[
            ModernCard(
              radius: 16,
              onTap: _r.fields.any((f) => f.type != AdminFieldType.readOnly)
                  ? () => _open(d)
                  : null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title(d),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.body.copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        if (_subtitle(d).isNotEmpty)
                          Text(
                            _subtitle(d),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.caption.copyWith(
                              color: context.textSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_r.canDelete)
                    IconButton(
                      tooltip: 'Delete ${_title(d)}',
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.danger,
                      ),
                      onPressed: () => _delete(d),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
