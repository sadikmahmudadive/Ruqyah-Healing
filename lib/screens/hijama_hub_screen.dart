import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/hijama_types.dart';
import '../localization/app_localizations.dart';
import '../services/hijri_date.dart';
import '../theme/app_gradients.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/page_transitions.dart';
import '../widgets/illustrations/ruqyah_illustrations.dart';
import '../widgets/hijama_type_logo.dart';
import 'hijama_body_map_screen.dart';
import 'hijama_session_detail_screen.dart';
import 'hijama_types_screen.dart';
import 'therapist_marketplace_screen.dart';
import '../widgets/islamic_pattern.dart';

/// The first day from [from] on that is the 17th, 19th or 21st of its Hijri
/// month, the days recommended for hijama.
DateTime nextSunnahDay(DateTime from) {
  var date = DateTime(from.year, from.month, from.day);
  while (!const [17, 19, 21].contains(HijriDate.fromGregorian(date).day)) {
    date = DateTime(date.year, date.month, date.day + 1);
  }
  return date;
}

class HijamaHubScreen extends StatefulWidget {
  const HijamaHubScreen({super.key});

  @override
  State<HijamaHubScreen> createState() => _HijamaHubScreenState();
}

class _HijamaHubScreenState extends State<HijamaHubScreen> {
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
            // 1. Top Dark Green Header Area
            _buildTopHeader(),

            // 2. Scrollable Body Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 16.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Sunnah Healing Intro Card
                    _buildSunnahIntroCard(),

                    const SizedBox(height: 20),

                    // 2. Services Section Header & Cards List
                    _buildServicesSection(),

                    const SizedBox(height: 20),

                    // 3. Contraindications & Safety Disclaimer Banner
                    _buildSafetyDisclaimerBanner(),

                    const SizedBox(height: 16),

                                      _buildNextSunnahDayBanner(),

                    const SizedBox(height: 20),

                    // 5. Primary Action Button: Book a Session
                    _buildBookSessionButton(),

                    const SizedBox(height: 20),

                    // 6. Bottom Quick Actions Bento Row (3 Columns)
                    _buildQuickActionsRow(),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Top Dark Green Header Area
  Widget _buildTopHeader() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 12,
        bottom: 20,
        left: 20,
        right: 20,
      ),
      foregroundDecoration: IslamicPatternDecoration(),
      decoration: BoxDecoration(
        gradient: AppGradients.headerGradient(context),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Row(
        children: [
          // Back Button
          Container(
            width: 44,
            height: 44,
            margin: const EdgeInsets.only(right: 14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 20,
              ),
              onPressed: () => Navigator.of(context).pop(),
              padding: EdgeInsets.zero,
            ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('hub_title'),
                  style: TextStyle(
                    fontFamily: 'Cinzel',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: Color(0xFFD49E35),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('hub_tagline'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF81C784),
                  ),
                ),
              ],
            ),
          ),

          // Help Button
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(
                Icons.help_outline_rounded,
                color: Color(0xFFD49E35),
                size: 20,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
              },
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }

  // 1. Sunnah Healing Intro Card
  Widget _buildSunnahIntroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('hub_tagline'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('hub_intro'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: context.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 14),

          const FlatIllustration(kind: FlatIllustrationKind.hijama, size: 88),
        ],
      ),
    );
  }

  // 2. Services Section
  Widget _buildServicesSection() {
    final language = AppLocalizations.currentLocale.languageCode;
    return Column(
      children: [
        Row(
          children: [
            Text(
              context.tr('hub_services'),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                Navigator.of(
                  context,
                ).push(AppPageRoute.sharedAxis(const HijamaTypesScreen()));
              },
              child: Text(
                context.tr('hub_search'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD49E35),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        for (final (i, type) in kHijamaTypes.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildServiceItemCard(
            type: type,
            title: type.name(language),
            subtitle: type.description(language),
          ),
        ],
      ],
    );
  }

  Widget _buildServiceItemCard({
    required HijamaType type,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            Navigator.of(context).push(
              PageRouteBuilder(
                pageBuilder: (_, _, _) => const TherapistMarketplaceScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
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
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? const Color(0xFF182E25)
                      : const Color(0xFFEBF7F0),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF0B4632),
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 3. Contraindications & Safety Disclaimer Banner
  Widget _buildSafetyDisclaimerBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? const Color(0xFF2A2520)
            : AppColors.tintSand,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppColors.accentGold.withValues(alpha: 0.30),
          width: 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.spa_outlined, color: Color(0xFFB8862B), size: 20),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('hub_safety_title'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('hub_safety_body'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: context.textSecondary,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('hub_safety_note'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _nextSunnahDay() {
    final date = nextSunnahDay(DateTime.now());
    final hijri = HijriDate.fromGregorian(date);
    final month = hijri.monthName(AppLocalizations.currentLocale.languageCode);
    return '${hijri.day} $month ${hijri.year} ${context.tr('hub_era')} • '
        '${MaterialLocalizations.of(context).formatMediumDate(date)}';
  }

  // 4. Next Sunnah Day Banner Card
  Widget _buildNextSunnahDayBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.isDarkMode
            ? const Color(0xFF2E2412)
            : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD49E35).withValues(alpha: 0.30),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: context.isDarkMode
                  ? const Color(0xFF382B14)
                  : const Color(0xFFFFF3E8),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: Color(0xFFD49E35),
              size: 22,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('hub_sunnah_day'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD49E35),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _nextSunnahDay(),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.tr('hub_sunnah_hint'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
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

  // 5. Primary Action Button: Book a Session
  Widget _buildBookSessionButton() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      decoration: BoxDecoration(
        gradient: AppGradients.greenButtonGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082F21).withValues(alpha: 0.30),
            offset: const Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).push(
              PageRouteBuilder(
                pageBuilder: (_, _, _) => const TherapistMarketplaceScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              Text(
                context.tr('hub_book'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                context.tr('hub_book_sub'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: Color(0xFF81C784),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 6. Bottom Quick Actions Bento Row (3 Columns)
  Widget _buildQuickActionsRow() {
    return Row(
      children: [
        Expanded(
          child: _buildBentoActionCard(
            title: context.tr('hub_find'),
            subtitle: context.tr('hub_find_sub'),
            icon: Icons.person_outline_rounded,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const TherapistMarketplaceScreen(),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildBentoActionCard(
            title: context.tr('hub_sessions'),
            subtitle: context.tr('hub_sessions_sub'),
            icon: Icons.assignment_outlined,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const HijamaSessionDetailScreen(),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildBentoActionCard(
            title: context.tr('hub_body_map'),
            subtitle: context.tr('hub_body_map_sub'),
            icon: Icons.content_paste_rounded,
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const HijamaBodyMapScreen(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBentoActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? const Color(0xFF182E25)
                      : const Color(0xFFEBF7F0),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(icon, color: const Color(0xFF0B4632), size: 20),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 10,
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
