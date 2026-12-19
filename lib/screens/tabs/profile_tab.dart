import 'package:flutter/material.dart';

import '../../widgets/illustrations/ruqyah_illustrations.dart';

import 'package:flutter/services.dart';

import '../../admin/admin_access.dart';
import '../../localization/app_localizations.dart';
import '../../models/user_model.dart';
import '../../services/firebase_service.dart';
import '../../services/health_index_service.dart';
import '../../services/symptom_journal.dart';
import '../../theme/app_theme.dart';
import '../../widgets/global_bottom_navbar.dart';
import '../health_profile_detail_screen.dart';
import '../main_navigation_shell.dart';
import '../notification_screen.dart';
import '../patient_journals_screen.dart';
import '../admin/admin_home_screen.dart';
import '../settings_screen.dart';
import '../signin_screen.dart';
import '../subscription_plans_screen.dart';
import '../toast_showcase_screen.dart';
import '../wallpapers_screen.dart';
import '../../widgets/skeletons.dart';

const Color kLogoutRed = Color(0xFFD93025);

/// Asks "Log out?", and only if the person agrees signs out and returns to
/// the sign-in screen. Shared by the patient and practitioner profiles.
Future<void> confirmAndLogout(BuildContext context) async {
  HapticFeedback.lightImpact();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.tr('logout_confirm_title')),
      content: Text(dialogContext.tr('logout_confirm_message')),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(dialogContext.tr('action_cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          style: TextButton.styleFrom(foregroundColor: kLogoutRed),
          child: Text(dialogContext.tr('logout')),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  await FirebaseService.signOut();
  if (context.mounted) {
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder(pageBuilder: (_, _, _) => const SignInScreen()),
      (route) => false,
    );
  }
}

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  /// Whether to offer the admin panel; read once, not on every rebuild.
  late final Future<bool> _isAdmin = AdminAccess.isAdmin();

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseService.currentUser;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: context.pageBg,
        appBar: AppBar(
          backgroundColor: context.pageBg,
          elevation: 0,
          titleSpacing: 20,
          automaticallyImplyLeading: false,
          title: Text(
            'PROFILE',
            style: TextStyle(
              fontFamily: 'Cinzel',
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
              color: context.textPrimary,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(
                right: 16.0,
                top: 8.0,
                bottom: 8.0,
              ),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.cardBg,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.settings_outlined,
                    color: context.textPrimary,
                    size: 20,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).push(
                      PageRouteBuilder(
                        pageBuilder: (_, _, _) => const SettingsScreen(),
                        transitionsBuilder:
                            (context, animation, secondaryAnimation, child) {
                              return FadeTransition(
                                opacity: CurvedAnimation(
                                  parent: animation,
                                  curve: Curves.easeInOut,
                                ),
                                child: child,
                              );
                            },
                        transitionDuration: const Duration(milliseconds: 300),
                      ),
                    );
                  },
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
        ),
        body: currentUser == null
            ? _buildProfileContent(
                name: 'Guest User',
                email: 'Sign in to access full features',
                sessionsCompleted: '0',
                healthIndex: '--',
                daysActive: '0',
                isGuest: true,
              )
            : FutureBuilder<UserModel?>(
                future: FirebaseService.getUserProfile(currentUser.uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SafeArea(child: SkeletonPage());
                  }
                  final userModel = snapshot.data;

                  String resolvedName = 'User';
                  if (userModel?.name.isNotEmpty == true) {
                    resolvedName = userModel!.name;
                  } else if (currentUser.displayName?.isNotEmpty == true) {
                    resolvedName = currentUser.displayName!;
                  } else if (currentUser.email?.isNotEmpty == true) {
                    final prefix = currentUser.email!.split('@').first;
                    resolvedName = prefix.isNotEmpty
                        ? prefix[0].toUpperCase() + prefix.substring(1)
                        : 'User';
                  } else if (currentUser.phoneNumber?.isNotEmpty == true) {
                    resolvedName = currentUser.phoneNumber!;
                  }

                  final resolvedEmail = userModel?.email.isNotEmpty == true
                      ? userModel!.email
                      : (currentUser.email?.isNotEmpty == true
                            ? currentUser.email!
                            : (currentUser.phoneNumber ?? ''));

                  final sessionsCount =
                      userModel?.healthProfile.ruqyahAudioLogs.length
                          .toString() ??
                      '0';
                  final healthScore = userModel == null
                      ? '--'
                      : (HealthIndexService.compute(userModel.healthProfile)
                                .score
                                ?.toString() ??
                            '--');
                  final activeDays = userModel?.createdAt != null
                      ? '${DateTime.now().difference(userModel!.createdAt).inDays + 1}'
                      : '1';

                  return _buildProfileContent(
                    name: resolvedName,
                    email: resolvedEmail,
                    sessionsCompleted: sessionsCount,
                    healthIndex: healthScore,
                    daysActive: activeDays,
                    isGuest: false,
                    role: userModel?.role ?? 'patient',
                  );
                },
              ),
      ),
    );
  }

  Widget _buildProfileContent({
    required String name,
    required String email,
    required String sessionsCompleted,
    required String healthIndex,
    required String daysActive,
    required bool isGuest,
    String role = 'patient',
  }) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
      child: Column(
        children: [
          // 1. User Avatar & Identity Header
          _buildAvatarHeader(name, email),

          const SizedBox(height: 28),

          // 2. Statistics Bento Cards (3 Columns)
          _buildStatsBentoRow(
            sessionsCompleted: sessionsCompleted,
            healthIndex: healthIndex,
            daysActive: daysActive,
          ),

          const SizedBox(height: 24),

          // 3. Settings Options List Card
          _buildSettingsListCard(role),

          const SizedBox(height: 24),

          // 4. Logout or Sign-In Card
          isGuest ? _buildAuthCard() : _buildLogoutCard(),

          const SizedBox(height: 120),
        ],
      ),
    );
  }

  // 1. Avatar Header
  Widget _buildAvatarHeader(String name, String email) {
    return Column(
      children: [
        Stack(
          children: [
            // Circular Avatar Container with Golden Ring Border
            Container(
              width: 90,
              height: 90,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD49E35), width: 2.0),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(42),
                child: Image.asset(
                  'assets/logo/logo_app.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: const Color(0xFF1E3A2F),
                    child: const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 40,
                    ),
                  ),
                ),
              ),
            ),

            // Camera Badge at bottom right
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFD49E35),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.0),
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Text(
          name,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 21,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),

        const SizedBox(height: 2),

        Text(
          email,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            color: context.textSecondary,
          ),
        ),
      ],
    );
  }

  // 2. Statistics Bento Cards (3 Equal Columns)
  Widget _buildStatsBentoRow({
    required String sessionsCompleted,
    required String healthIndex,
    required String daysActive,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildBentoCard(
            number: sessionsCompleted,
            label: 'Sessions',
            subtitle: 'Completed',
            subtitleColor: context.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const HealthProfileDetailScreen(),
                ),
              );
            },
            child: _buildBentoCard(
              number: healthIndex,
              label: 'Health index',
              subtitle: 'Your wellbeing',
              subtitleColor: AppColors.success,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildBentoCard(
            number: daysActive,
            label: 'Days with us',
            subtitle: 'Since you joined',
            subtitleColor: context.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildBentoCard({
    required String number,
    required String label,
    required String subtitle,
    required Color subtitleColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            number,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: subtitleColor,
            ),
          ),
        ],
      ),
    );
  }

  // 3. Settings Options List Card
  Widget _buildSettingsListCard(String role) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          _buildSettingsTile(
            icon: Icons.tune_rounded,
            title: context.tr('personal_info'),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const ToastShowcaseScreen(),
                ),
              );
            },
          ),
          FutureBuilder<bool>(
            future: _isAdmin,
            builder: (context, snapshot) => snapshot.data == true
                ? Column(
                    children: [
                      _buildDivider(),
                      _buildSettingsTile(
                        icon: Icons.admin_panel_settings_outlined,
                        title: 'Admin panel',
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AdminHomeScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          // Practitioners see the journals patients have shared with them.
          if (kPractitionerRoles.contains(role)) ...[
            _buildDivider(),
            _buildSettingsTile(
              icon: Icons.medical_information_outlined,
              title: 'Patient journals',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PatientJournalsScreen(),
                ),
              ),
            ),
          ],
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.calendar_today_outlined,
            title: context.tr('my_appointments'),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).pushAndRemoveUntil(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) =>
                      MainNavigationShell(initialTab: NavigationTab.bookings),
                ),
                (route) => false,
              );
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.workspace_premium_rounded,
            title: context.tr('subscription_plans'),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const SubscriptionPlansScreen(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.wallpaper_rounded,
            title: 'Islamic wallpapers',
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const WallpapersScreen(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.credit_card_outlined,
            title: context.tr('payment_methods'),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.notifications_none_rounded,
            title: context.tr('notifications'),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const NotificationScreen(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.shield_outlined,
            title: context.tr('privacy_security'),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                PageRouteBuilder(
                  pageBuilder: (_, _, _) => const HealthProfileDetailScreen(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildSettingsTile(
            icon: Icons.help_outline_rounded,
            title: context.tr('help_support'),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    String? trailingText,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.isDarkMode
                      ? const Color(0xFF182E25)
                      : AppColors.tintMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    color: context.isDarkMode
                        ? const Color(0xFF81C784)
                        : const Color(0xFF0B4632),
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ),
              if (trailingText != null) ...[
                Text(
                  trailingText,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: context.textSecondary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 4. Guest Sign-In Action Card
  Widget _buildAuthCard() {
    return Column(
      children: [
        const FlatIllustration(kind: FlatIllustrationKind.guest, size: 120),
        const SizedBox(height: 4),
        Text(
          'Sign in to save your progress, bookings and health profile.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            height: 1.4,
            color: context.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        _buildAuthButton(),
      ],
    );
  }

  Widget _buildAuthButton() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E6B45),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E6B45).withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).pushAndRemoveUntil(
              PageRouteBuilder(pageBuilder: (_, _, _) => const SignInScreen()),
              (route) => false,
            );
          },
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.login_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Sign In / Register',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const Color _logoutRed = kLogoutRed;

  // 4. Logout Action Card
  Widget _buildLogoutCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => confirmAndLogout(context),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _logoutRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Icon(
                      Icons.logout_rounded,
                      color: _logoutRed,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Text(
                  context.tr('logout'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _logoutRed,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(height: 1, color: context.cardBorder),
    );
  }
}
