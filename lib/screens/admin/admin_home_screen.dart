import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../admin/admin_repository.dart';
import '../../admin/admin_resources.dart';
import '../../theme/app_theme.dart';
import '../../widgets/modern_card.dart';
import 'admin_list_screen.dart';

/// The in-app admin panel: how much there is of everything, and a way into
/// each collection. Only reachable for accounts with the `admin` claim (the
/// profile tab checks); the Firestore rules enforce it regardless.
///
/// [repository] defaults to Firestore and exists so tests can inject a fake.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key, this.repository});

  final AdminRepository? repository;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late final AdminRepository _repo =
      widget.repository ?? FirestoreAdminRepository();

  /// Collection -> count; null while loading, -1 when it could not be read.
  final Map<String, int?> _counts = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(_counts.clear);
    await Future.wait([
      for (final r in kAdminResources)
        () async {
          int value;
          try {
            value = await _repo.count(r.collection);
          } catch (e) {
            debugPrint('AdminHome could not count ${r.collection}: $e');
            value = -1;
          }
          if (mounted) setState(() => _counts[r.key] = value);
        }(),
    ]);
  }

  void _open(AdminResource resource) {
    HapticFeedback.selectionClick();
    Navigator.of(context)
        .push<void>(
          MaterialPageRoute(
            builder: (_) =>
                AdminListScreen(resource: resource, repository: _repo),
          ),
        )
        // A change inside may have added or removed documents.
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final failed = _counts.values.any((c) => c == -1);
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'Admin panel',
          style: AppType.title.copyWith(color: context.textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            if (failed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ModernCard(
                  radius: 14,
                  color: AppColors.danger.withValues(alpha: 0.1),
                  child: Text(
                    'Some counts could not be read. Check your connection, or '
                    'that this account is still an admin.',
                    style: AppType.caption.copyWith(color: AppColors.danger),
                  ),
                ),
              ),
            for (final r in kAdminResources) ...[
              _ResourceTile(
                resource: r,
                count: _counts[r.key],
                onTap: () => _open(r),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            Text(
              'Changes made here are not written to the web dashboard\'s '
              'activity log.',
              style: AppType.caption.copyWith(color: context.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    required this.resource,
    required this.count,
    required this.onTap,
  });

  final AdminResource resource;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = count;
    return ModernCard(
      radius: 16,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primaryGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(resource.icon, color: AppColors.primaryGreen),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              resource.label,
              style: AppType.body.copyWith(
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ),
          if (c == null)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Text(
              c < 0 ? '–' : '$c',
              style: AppType.body.copyWith(
                fontWeight: FontWeight.w700,
                color: context.textSecondary,
              ),
            ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, color: context.textSecondary),
        ],
      ),
    );
  }
}
