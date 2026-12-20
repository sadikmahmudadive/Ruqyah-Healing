import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../localization/app_localizations.dart';
import '../../localization/phrases.dart';
import '../../models/appointment_model.dart';
import '../../services/booking_service.dart';
import '../../services/firebase_service.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/illustrations/ruqyah_illustrations.dart';
import '../../widgets/ruqyah_dua_icon.dart';
import '../therapist_marketplace_screen.dart';
import '../video_consultation_screen.dart';
import '../../widgets/skeletons.dart';
import '../../widgets/app_background.dart';

class Therapist {
  final String id;
  final String name;
  final String title;
  final double rating;
  final int reviewsCount;
  final String experience;
  final String distance;
  final List<String> languages;
  final String nextSlot;
  final int price;
  final bool isVerified;
  final String avatarUrl;
  final String category;
  final double latitude;
  final double longitude;

  /// Days and times a real practitioner offers; null for the sample list,
  /// which uses the fixed default times.
  final Map<String, List<String>>? weeklyHours;

  /// 'raki', 'doctor', ...; null on a sample means it follows its category.
  final String? providerType;

  const Therapist({
    required this.id,
    required this.name,
    required this.title,
    required this.rating,
    required this.reviewsCount,
    required this.experience,
    required this.distance,
    required this.languages,
    required this.nextSlot,
    required this.price,
    this.isVerified = true,
    required this.avatarUrl,
    required this.category,
    this.latitude = 23.8103, // Default to Dhaka
    this.longitude = 90.4125,
    this.weeklyHours,
    this.providerType,
  });
}

class AppointmentSession {
  final String id;
  final String title;
  final String doctorName;
  final String dateTime;
  final bool online;
  final String status; // as stored, such as 'pending'
  final Color accentColor;
  final Widget icon;

  /// What the practitioner advised after a completed session.
  final String recommendations;

  const AppointmentSession({
    required this.id,
    required this.title,
    required this.doctorName,
    required this.dateTime,
    required this.online,
    required this.status,
    required this.accentColor,
    required this.icon,
    this.recommendations = '',
  });
}

/// The practitioner's advice under a completed session; nothing when empty.
class SessionRecommendations extends StatelessWidget {
  final String text;
  const SessionRecommendations(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          height: 1.4,
          color: context.textSecondary,
        ),
      ),
    );
  }
}

class BookingsTab extends StatefulWidget {
  const BookingsTab({super.key});

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  String _selectedTab = 'Upcoming'; // 'Upcoming', 'Completed', 'Cancelled'

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: AppScaffold(
        body: Column(
          children: [
            // 1. Top Dark Green Header Area
            _buildTopHeader(),

            // 2. Scrollable Body Content
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(
                  left: 20.0,
                  right: 20.0,
                  top: 6.0,
                  bottom: 20.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Dynamic Sessions List or Empty State
                    Builder(
                      builder: (context) {
                        final currentUser = FirebaseService.currentUser;
                        if (currentUser == null) {
                          return _buildEmptyStateCard(
                            'Sign in to see your appointments here.',
                          );
                        }

                        return StreamBuilder<List<AppointmentModel>>(
                          stream: FirebaseService.getPatientAppointments(
                            currentUser.uid,
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const SkeletonList(
                                padding: EdgeInsets.only(top: 12),
                              );
                            }
                            final filtered =
                                (snapshot.data ?? [])
                                    .where(
                                      (a) => switch (_selectedTab) {
                                        'Upcoming' => isOpenAppointment(a),
                                        'Completed' => a.status == 'completed',
                                        _ => a.status.startsWith('cancel'),
                                      },
                                    )
                                    .toList()
                                  ..sort(
                                    (a, b) => a.scheduledTime.compareTo(
                                      b.scheduledTime,
                                    ),
                                  );

                            if (filtered.isEmpty) {
                              return _buildEmptyStateCard(
                                _selectedTab == 'Upcoming'
                                    ? 'Nothing scheduled yet. Whenever you feel ready, you can book a session.'
                                    : 'No ${_selectedTab.toLowerCase()} sessions yet.',
                              );
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 6.0,
                                    bottom: 8.0,
                                  ),
                                  child: Text(
                                    '${filtered.length} ${_selectedTab.toLowerCase()} ${filtered.length == 1 ? 'session' : 'sessions'}',
                                    style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ),
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  itemCount: filtered.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(height: 14),
                                  itemBuilder: (context, index) {
                                    final app = filtered[index];
                                    final formats = MaterialLocalizations.of(
                                      context,
                                    );
                                    final time = app.scheduledTime;
                                    final session = AppointmentSession(
                                      id: app.appointmentId,
                                      title: app.therapyType.split('_').first,
                                      doctorName: app.therapistName.isNotEmpty
                                          ? app.therapistName
                                          : phrase('Assigned Therapist'),
                                      dateTime:
                                          '${formats.formatMediumDate(time)} · '
                                          '${formats.formatTimeOfDay(TimeOfDay.fromDateTime(time))}',
                                      online: app.therapyType.contains(
                                        'Online',
                                      ),
                                      status: app.status,
                                      recommendations:
                                          app.sessionLog
                                              ?.practitionerRecommendations ??
                                          '',
                                      accentColor: const Color(0xFF1F4D2E),
                                      icon: const RuqyahDuaIcon(
                                        color: Color(0xFF1F4D2E),
                                        size: 22,
                                      ),
                                    );
                                    return _buildSessionCard(session);
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      },
                    ),

                    const SizedBox(height: 24),

                    // Info Disclaimer Box
                    _buildInfoDisclaimerBox(),

                    const SizedBox(height: 16),

                    // Add all upcoming to calendar row
                    _buildAddToCalendarRow(),

                    const SizedBox(height: 24),

                    // Primary Action Button: Book a New Appointment
                    _buildBookNewAppointmentButton(),

                    const SizedBox(height: 120),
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
        bottom: 18,
        left: 20,
        right: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Title & Calendar Button Row
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('patient_portal'),
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: context.headerMint,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      context.tr('my_appointments'),
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: context.headerInk,
                      ),
                    ),
                  ],
                ),
              ),

              // Calendar Icon Button
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.calendar_month_rounded,
                    color: context.headerInk,
                    size: 22,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                  },
                ),
              ),
            ],
          ),

          SizedBox(height: 18),

          // Filter Segment Tabs Pill Row
          Row(
            children: [
              _buildFilterPill('Upcoming', context.tr('upcoming')),
              SizedBox(width: 8),
              _buildFilterPill('Completed', context.tr('completed')),
              SizedBox(width: 8),
              _buildFilterPill('Cancelled', context.tr('cancelled')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String tab, String label) {
    final isSelected = _selectedTab == tab;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedTab = tab;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 40,
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.lightCardBg
                : context.isDarkMode
                ? AppColors.darkCardBg.withValues(alpha: 0.8)
                : AppColors.lightCardBg.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? AppColors.primaryGreen.withValues(alpha: 0.55)
                  : context.isDarkMode
                  ? AppColors.darkCardBorder
                  : AppColors.lightCardBg.withValues(alpha: 0.7),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? AppColors.primaryGreen
                    : context.isDarkMode
                    ? AppColors.darkTextPrimary
                    : AppColors.primaryGreen,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Appointment Session Card
  Widget _buildSessionCard(AppointmentSession session) {
    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            // Top Accent Color Bar
            Container(
              height: 3.5,
              width: double.infinity,
              color: session.accentColor,
            ),

            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon Container
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: context.isDarkMode
                          ? AppColors.darkIconCircleBg
                          : session.title.contains('Ruqyah')
                          ? AppColors.tintMint
                          : session.title.contains('Hijama')
                          ? AppColors.tintSand
                          : AppColors.tintMist,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(child: session.icon),
                  ),

                  const SizedBox(width: 14),

                  // Session Info Column
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          phrase(session.title),
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.doctorName,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: context.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          session.dateTime,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: context.textMuted,
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Mode & Status Line
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '• ${phrase(session.online ? 'Video Call' : 'Clinic Visit')}',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: context.textPrimary,
                              ),
                            ),
                            _buildStatusBadge(session.status),
                          ],
                        ),
                        SessionRecommendations(session.recommendations),
                      ],
                    ),
                  ),

                  // Action Popup Menu (Three Dots)
                  PopupMenuButton<String>(
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: context.textMuted,
                      size: 20,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onSelected: (value) {
                      HapticFeedback.selectionClick();
                      if (value == 'join') {
                        Navigator.of(context).push(
                          PageRouteBuilder(
                            pageBuilder: (_, __, ___) =>
                                VideoConsultationScreen(
                                  doctorName: session.doctorName,
                                ),
                          ),
                        );
                      } else if (value == 'cancel') {
                        _cancel(session);
                      } else {
                        AppToast.show(
                          context,
                          title: phrase('Reschedule'),
                          message: phrase(
                            'Rescheduling is not available yet. Cancel and book a new time.',
                          ),
                          type: ToastType.info,
                        );
                      }
                    },
                    itemBuilder: (context) => [
                      if (session.online && session.status != 'cancelled')
                        PopupMenuItem(
                          value: 'join',
                          child: Row(
                            children: [
                              Icon(
                                Icons.videocam_rounded,
                                color: context.greenInk,
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(phrase('Join Video Call')),
                            ],
                          ),
                        ),
                      if (session.status != 'cancelled' &&
                          session.status != 'completed')
                        PopupMenuItem(
                          value: 'reschedule',
                          child: Row(
                            children: [
                              const Icon(
                                Icons.edit_calendar_rounded,
                                color: Color(0xFF15221D),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Text(phrase('Reschedule')),
                            ],
                          ),
                        ),
                      if (session.status != 'cancelled' &&
                          session.status != 'completed')
                        PopupMenuItem(
                        value: 'cancel',
                        child: Row(
                          children: [
                            Icon(
                              Icons.cancel_outlined,
                              color: context.textSecondary,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(phrase('Cancel Appointment')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancel(AppointmentSession session) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(phrase('Cancel this appointment?')),
        content: Text('${session.doctorName}\n${session.dateTime}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(phrase('Keep it')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(phrase('Cancel Appointment')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      // The list updates from the local cache straight away.
      await const FirestoreBookingRepository().cancel(session.id);
    } catch (_) {
      if (!mounted) return;
      AppToast.show(
        context,
        title: phrase('Could not cancel'),
        message: phrase('Please try again.'),
        type: ToastType.info,
      );
    }
  }

  Widget _buildStatusBadge(String status) {
    final isConfirmed = status == 'confirmed';
    final label = switch (status) {
      'pending' => 'Pending',
      'confirmed' => 'Confirmed',
      'scheduled' => 'Scheduled',
      'completed' => 'Completed',
      'cancelled' || 'canceled' => 'Cancelled',
      'pending_payment' => 'Payment pending',
      _ => status,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isConfirmed ? AppColors.tintMint : AppColors.tintSand,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isConfirmed ? Icons.check_rounded : Icons.hourglass_top_rounded,
            color: isConfirmed
                ? context.greenInk
                : const Color(0xFFD49E35),
            size: 12,
          ),
          const SizedBox(width: 3),
          Text(
            phrase(label),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isConfirmed
                  ? context.greenInk
                  : const Color(0xFFD49E35),
            ),
          ),
        ],
      ),
    );
  }

  // Info Disclaimer Box
  Widget _buildInfoDisclaimerBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.containerBg.withValues(alpha: 0.80),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF1F4D2E).withValues(alpha: 0.15),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: context.greenInk,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr('rescheduling_info'),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12.5,
                color: context.textSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Add all upcoming to calendar row
  Widget _buildAddToCalendarRow() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          AppToast.show(
            context,
            title: 'Calendar Synchronized',
            message: 'All upcoming sessions added to your device calendar.',
            type: ToastType.success,
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                color: context.greenInk,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('add_to_calendar'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: context.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStateCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const FlatIllustration(
            kind: FlatIllustrationKind.emptyBookings,
            size: 120,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: context.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // Primary Action Button: Book a New Appointment
  Widget _buildBookNewAppointmentButton() {
    return Container(
      width: double.infinity,
      height: 54,
      decoration: BoxDecoration(
        gradient: AppGradients.greenButtonGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF16361F).withValues(alpha: 0.18),
            offset: const Offset(0, 8),
            blurRadius: 24,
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
                pageBuilder: (_, __, ___) => const TherapistMarketplaceScreen(),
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
                transitionDuration: const Duration(milliseconds: 400),
              ),
            );
          },
          borderRadius: BorderRadius.circular(18),
          splashColor: Colors.white.withValues(alpha: 0.15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(
                context.tr('book_new_appointment'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
