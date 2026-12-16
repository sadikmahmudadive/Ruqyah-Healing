import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../services/notification_prefs.dart';
import 'notification_settings_screen.dart';
import '../theme/app_gradients.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/app_toast.dart';
import '../widgets/islamic_pattern.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    NotificationPrefs.instance.addListener(_onNotificationPrefs);
  }

  @override
  void dispose() {
    NotificationPrefs.instance.removeListener(_onNotificationPrefs);
    super.dispose();
  }

  void _onNotificationPrefs() {
    if (mounted) setState(() {});
  }

  String _textSize = 'Medium';
  bool _highContrast = false;
  bool _reduceMotion = false;
  String _audioDownloads = 'Wi-Fi Only';
  bool _biometricLock = true;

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

            // 2. Scrollable Settings Groups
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
                    // Group 1: PREFERENCES
                    _buildSectionHeader(context.tr('preferences')),
                    const SizedBox(height: 8),
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * 0,
                      child: _buildPreferencesCard(),
                    ),

                    const SizedBox(height: 20),

                    // Group 2: SECURITY & PRIVACY
                    _buildSectionHeader(context.tr('security_privacy')),
                    const SizedBox(height: 8),
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * 1,
                      child: _buildSecurityPrivacyCard(),
                    ),

                    const SizedBox(height: 20),

                    // Group 3: ABOUT & LEGAL
                    _buildSectionHeader(context.tr('about_legal')),
                    const SizedBox(height: 8),
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * 2,
                      child: _buildAboutLegalCard(),
                    ),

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

  // Top Dark Green Header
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

          const Text(
            'Settings',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AppColors.lightTextMuted,
      ),
    );
  }

  // Group 1: PREFERENCES Card
  Widget _buildPreferencesCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _buildSettingItem(
            title: context.tr('theme_mode'),
            trailingText: _getThemeModeLabel(AppTheme.themeModeNotifier.value),
            isTrailingActive: true,
            onTap: _showThemeModeDialog,
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('language'),
            trailingText: AppLocalizations.getLanguageName(
              AppLocalizations.currentLocale.languageCode,
            ),
            isTrailingActive: true,
            onTap: _showLanguageDialog,
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('text_size'),
            trailingText: _textSize,
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('display'),
            trailingText: _highContrast
                ? 'High Contrast On'
                : 'High Contrast Off',
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _highContrast = !_highContrast);
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('reduce_motion'),
            trailingText: _reduceMotion ? 'On' : 'Off',
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _reduceMotion = !_reduceMotion);
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('prayer_reminders'),
            hasActiveDot: true,
            trailingText: NotificationPrefs.instance.prayerEnabled
                ? 'On'
                : 'Off',
            isTrailingActive: NotificationPrefs.instance.prayerEnabled,
            onTap: () {
              HapticFeedback.selectionClick();
              NotificationPrefs.instance.setPrayerEnabled(
                !NotificationPrefs.instance.prayerEnabled,
              );
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('audio_downloads'),
            trailingText: _audioDownloads,
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
        ],
      ),
    );
  }

  // Group 2: SECURITY & PRIVACY Card
  Widget _buildSecurityPrivacyCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _buildSettingItem(
            title: context.tr('biometric_lock'),
            hasActiveDot: true,
            trailingText: _biometricLock ? 'On' : 'Off',
            isTrailingActive: _biometricLock,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _biometricLock = !_biometricLock);
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('connected_devices'),
            badgeText: '2 devices',
            badgeBg: AppColors.tintMint,
            badgeColor: const Color(0xFF0B4632),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('health_connect'),
            badgeText: 'Connected',
            badgeBg: AppColors.tintMint,
            badgeColor: const Color(0xFF0B4632),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('notification_settings'),
            trailingText: 'Manage alerts',
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const NotificationSettingsScreen(),
                ),
              );
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('export_my_data'),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('delete_account'),
            isDestructive: true,
            onTap: () {
              HapticFeedback.lightImpact();
              _showDeleteAccountDialog();
            },
          ),
        ],
      ),
    );
  }

  // Group 3: ABOUT & LEGAL Card
  Widget _buildAboutLegalCard() {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          _buildSettingItem(
            title: context.tr('privacy_policy'),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('terms_of_service'),
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
          _buildDivider(),
          _buildSettingItem(
            title: context.tr('about_ruqyah'),
            trailingText: 'v1.2.0',
            onTap: () {
              HapticFeedback.selectionClick();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSettingItem({
    required String title,
    bool hasActiveDot = false,
    String? trailingText,
    bool isTrailingActive = false,
    String? badgeText,
    Color? badgeBg,
    Color? badgeColor,
    bool isDestructive = false,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              if (hasActiveDot) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF0B4632),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: isDestructive
                        ? const Color(0xFFC4604F)
                        : context.textPrimary,
                  ),
                ),
              ),
              if (badgeText != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg ?? AppColors.tintMint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor ?? const Color(0xFF0B4632),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (trailingText != null) ...[
                Text(
                  trailingText,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: isTrailingActive
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: isTrailingActive
                        ? const Color(0xFF0B4632)
                        : AppColors.lightTextMuted,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: isDestructive
                    ? const Color(0xFFC4604F)
                    : AppColors.lightTextMuted,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getThemeModeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return 'System';
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
    }
  }

  void _showThemeModeDialog() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightCardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Select Theme Mode',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _buildThemeRadioOption('System Default (Auto)', ThemeMode.system),
              _buildThemeRadioOption('Light Mode', ThemeMode.light),
              _buildThemeRadioOption('Dark Mode', ThemeMode.dark),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThemeRadioOption(String label, ThemeMode mode) {
    final isSelected = AppTheme.themeModeNotifier.value == mode;

    return ListTile(
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 15,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected
              ? const Color(0xFF0B4632)
              : AppColors.lightTextPrimary,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: Color(0xFF0B4632))
          : null,
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          AppTheme.themeModeNotifier.value = mode;
        });
        Navigator.of(context).pop();
      },
    );
  }

  void _showLanguageDialog() {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final currentCode = AppLocalizations.currentLocale.languageCode;

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x33E6E6E6),
                  borderRadius: BorderRadius.circular(21),
                  border: Border.all(
                    color: const Color(0xFFBCBCBC),
                    width: 2.0,
                  ),
                ),
                // Scrolls on short screens or with large text.
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Choose your language',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildLanguageDialogCard(
                        'English',
                        'English',
                        'en',
                        currentCode,
                        dialogContext,
                      ),
                      const SizedBox(height: 10),
                      _buildLanguageDialogCard(
                        'বাংলা',
                        'Bangla',
                        'bn',
                        currentCode,
                        dialogContext,
                      ),
                      const SizedBox(height: 10),
                      _buildLanguageDialogCard(
                        'العربية',
                        'Arabic',
                        'ar',
                        currentCode,
                        dialogContext,
                      ),
                      const SizedBox(height: 10),
                      _buildLanguageDialogCard(
                        'اردو',
                        'Urdu',
                        'ur',
                        currentCode,
                        dialogContext,
                      ),
                      const SizedBox(height: 10),
                      _buildLanguageDialogCard(
                        'Bahasa Indonesia',
                        'Indonesian',
                        'id',
                        currentCode,
                        dialogContext,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLanguageDialogCard(
    String nativeName,
    String englishName,
    String code,
    String currentCode,
    BuildContext dialogContext,
  ) {
    final isSelected = code == currentCode;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          AppLocalizations.setLocale(code);
        });
        Navigator.of(dialogContext).pop();
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: isSelected ? 0.60 : 0.35),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            // Radio Circle Indicator
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? const Color(0xFF082F21)
                    : Colors.transparent,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF082F21)
                      : Colors.white.withValues(alpha: 0.60),
                  width: 2.0,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),

            const SizedBox(width: 14),

            // Native Name
            Expanded(
              child: Text(
                nativeName,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),

            // English Subtitle
            Text(
              englishName,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete your account?',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),
        content: const Text(
          'This will permanently remove your account and all your health data. It cannot be undone, so please take a moment to be sure.',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            color: AppColors.lightTextSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Keep my account'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC4604F),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              AppToast.show(
                context,
                title: 'Account Deletion Requested',
                message: 'Account deletion request submitted to support.',
                type: ToastType.warning,
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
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
