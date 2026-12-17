import 'package:flutter/material.dart';

import '../data/hijama_types.dart';
import '../localization/app_localizations.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/page_transitions.dart';
import '../widgets/hijama_type_logo.dart';
import '../widgets/modern_card.dart';
import 'therapist_marketplace_screen.dart';

/// All cupping types, searchable in the app's language or in English.
class HijamaTypesScreen extends StatefulWidget {
  const HijamaTypesScreen({super.key});

  @override
  State<HijamaTypesScreen> createState() => _HijamaTypesScreenState();
}

class _HijamaTypesScreenState extends State<HijamaTypesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final language = AppLocalizations.currentLocale.languageCode;
    final query = _query.trim().toLowerCase();
    final types = [
      for (final type in kHijamaTypes)
        if (type.name(language).toLowerCase().contains(query) ||
            type.name('en').toLowerCase().contains(query))
          type,
    ];
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: AppBar(
        backgroundColor: context.pageBg,
        title: Text(context.tr('hub_types_title')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: context.tr('hub_search'),
                prefixIcon: const Icon(Icons.search_rounded),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: types.isEmpty
                ? Center(
                    child: Text(
                      context.tr('hub_no_match'),
                      style: TextStyle(color: context.textSecondary),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    itemCount: types.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _TypeCard(
                      type: types[i],
                      title: types[i].name(language),
                      subtitle: types[i].description(language),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  final HijamaType type;
  final String title;
  final String subtitle;

  const _TypeCard({
    required this.type,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ModernCard(
      onTap: () => Navigator.of(context).push(
        AppPageRoute.sharedAxis(const TherapistMarketplaceScreen()),
      ),
      child: Row(
        children: [
          HijamaTypeLogo(type),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: context.textSecondary),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.textSecondary),
        ],
      ),
    );
  }
}
