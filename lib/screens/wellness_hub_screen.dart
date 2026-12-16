import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../theme/app_gradients.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/islamic_pattern.dart';
import '../widgets/modern_card.dart';
import 'therapist_marketplace_screen.dart';

/// One offering listed on a [WellnessHubScreen].
class WellnessOffering {
  final IconData icon;
  final String title;
  final String description;
  const WellnessOffering(this.icon, this.title, this.description);
}

/// Hub page for a care service: header, what is offered, and a way to book.
class WellnessHubScreen extends StatelessWidget {
  /// Localisation keys for the heading and the one-line summary under it.
  final String titleKey;
  final String summaryKey;
  final IconData icon;
  final List<WellnessOffering> offerings;

  const WellnessHubScreen({
    super.key,
    required this.titleKey,
    required this.summaryKey,
    required this.icon,
    required this.offerings,
  });

  const WellnessHubScreen.physiotherapy({super.key})
    : titleKey = 'physiotherapy',
      summaryKey = 'physiotherapy_sub',
      icon = Icons.accessibility_new_rounded,
      offerings = const [
        WellnessOffering(
          Icons.healing_outlined,
          'Pain Management',
          'Back, neck, shoulder and knee pain assessment and treatment.',
        ),
        WellnessOffering(
          Icons.directions_walk_rounded,
          'Rehabilitation',
          'Guided recovery after injury, surgery or stroke.',
        ),
        WellnessOffering(
          Icons.fitness_center_rounded,
          'Exercise Therapy',
          'A personal plan to rebuild strength, balance and mobility.',
        ),
      ];

  const WellnessHubScreen.psychology({super.key})
    : titleKey = 'psychology',
      summaryKey = 'psychology_sub',
      icon = Icons.psychology_outlined,
      offerings = const [
        WellnessOffering(
          Icons.forum_outlined,
          'Individual Counselling',
          'Private sessions for stress, anxiety, low mood and grief.',
        ),
        WellnessOffering(
          Icons.family_restroom_rounded,
          'Family & Couple Support',
          'Help with communication, conflict and parenting.',
        ),
        WellnessOffering(
          Icons.medical_information_outlined,
          'Psychiatric Consultation',
          'Assessment and follow-up with a psychiatrist.',
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: context.pageBg,
        body: Column(
          children: [
            _header(context),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                children: [
                  for (var i = 0; i < offerings.length; i++) ...[
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * i,
                      child: _offeringCard(context, offerings[i]),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: () => Navigator.of(context).push(
                      AppPageRoute.sharedAxis(
                        const TherapistMarketplaceScreen(),
                      ),
                    ),
                    child: Text(context.tr('book_new_appointment')),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        8,
        MediaQuery.paddingOf(context).top + 8,
        20,
        20,
      ),
      foregroundDecoration: IslamicPatternDecoration(),
      decoration: BoxDecoration(
        gradient: AppGradients.emeraldGradient,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BackButton(color: Colors.white),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Text(
                  context.tr(titleKey),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(summaryKey),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(icon, size: 40, color: AppColors.accentGold),
        ],
      ),
    );
  }

  Widget _offeringCard(BuildContext context, WellnessOffering offering) {
    return ModernCard(
      child: Row(
        children: [
          Icon(
            offering.icon,
            size: 26,
            color: context.isDarkMode
                ? AppColors.accentGold
                : AppColors.primaryGreen,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  offering.title,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  offering.description,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
