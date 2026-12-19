import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/recitation_data.dart';
import '../../localization/app_localizations.dart';
import '../../models/appointment_model.dart';
import '../../models/recitation.dart';
import '../../services/booking_service.dart';
import '../../services/firebase_service.dart';
import '../../services/health_index_service.dart';
import '../../services/notification_center.dart';
import '../../services/prayer_location_service.dart';
import '../../services/prayer_times_service.dart';
import '../../services/recitation_playback.dart';
import '../../services/recitation_player_controller.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_theme.dart';
import '../../widgets/acupuncture_icon.dart';
import '../../widgets/acupressure_icon.dart';
import '../../widgets/ai_icon.dart';
import '../../widgets/animations/animations.dart';
import '../../widgets/health_index_builder.dart';
import '../../widgets/hijri_date_card.dart';
import '../../widgets/next_prayer_tile.dart';
import '../../widgets/hijama_cupping_icon.dart';
import '../../widgets/modern_card.dart';
import '../../widgets/prayer_location_sheet.dart';
import '../../widgets/prayer_times_knob_carousel.dart';
import '../../widgets/ruqyah_dua_icon.dart';
import '../../widgets/unani_tibb_icon.dart';
import '../../widgets/medicine_icon.dart';
import '../acupuncture_hub_screen.dart';
import '../wellness_hub_screen.dart';
import '../acupressure_hub_screen.dart';
import '../ai_symptom_guide_screen.dart';
import '../ayurvedic_hub_screen.dart';
import '../medicine_hub_screen.dart';
import '../unani_hub_screen.dart';
import '../book_appointment_screen.dart';
import '../daily_salah_screen.dart';
import '../../widgets/emergency_choice_sheet.dart';
import '../full_audio_player_screen.dart';
import '../health_profile_detail_screen.dart';
import '../hijama_hub_screen.dart';
import '../notification_screen.dart';
import '../pathology_hub_screen.dart';
import '../ruqyah_hub_screen.dart';
import '../therapist_marketplace_screen.dart';
import '../../widgets/islamic_pattern.dart';
import '../../widgets/skeletons.dart';

/// Modern Home tab.
///
/// Design changes vs. the previous version:
///   - Every section fades + slides in on first render (staggered).
///   - Health Index is computed from the user's profile and counts up from 0.
///   - Health Index gets an animated gradient fill bar below the number.
///   - The "Next Appointment" card uses the emerald gradient instead of
///     a flat primary color, with a sweeping shine overlay.
///   - Service icons pulse-scale on tap and have a soft glow.
///   - Active prayer slot gets a breathing pulse ring.
///   - Audio play button bounces between play/pause with a scale swap.
///   - Scrolls with a stretch overscroll effect (BouncingScrollPhysics
///     with alwaysScrollable).
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  // Held in state so rebuilds don't re-hit the network; replaced on refresh.
  late Future<PrayerTimesModel> _prayerTimesFuture;

  @override
  void initState() {
    super.initState();
    _prayerTimesFuture = PrayerTimesService.fetchPrayerTimes();
    PrayerLocationService.instance.locationNotifier.addListener(
      _onLocationChanged,
    );
    // Load the saved place, then follow the phone's location when it is on.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(PrayerLocationService.instance.start());
    });
  }

  @override
  void dispose() {
    PrayerLocationService.instance.locationNotifier.removeListener(
      _onLocationChanged,
    );
    super.dispose();
  }

  /// A different place was chosen or detected: load its prayer times.
  void _onLocationChanged() {
    if (!mounted) return;
    setState(() {
      _prayerTimesFuture = PrayerTimesService.fetchPrayerTimes();
    });
  }

  /// Pull-to-refresh: re-fetch prayer times. Health index and appointments
  /// are live Firestore streams, so they are already current.
  Future<void> _onRefresh() async {
    // Pick up a changed phone location first (no permission prompt here).
    await PrayerLocationService.instance.syncAuto();
    final future = PrayerTimesService.fetchPrayerTimes();
    setState(() {
      _prayerTimesFuture = future;
    });
    // Keep the scheduled prayer alerts on the freshly fetched times.
    unawaited(NotificationCenter.resync());
    // Keep the spinner up long enough to read as a deliberate refresh.
    await Future.wait<void>([
      future.then<void>((_) {}).catchError((_) {}),
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseService.currentUser;
    String userName = 'Guest User';
    if (currentUser != null) {
      if (currentUser.displayName?.isNotEmpty == true) {
        userName = currentUser.displayName!;
      } else if (currentUser.email?.isNotEmpty == true) {
        final emailPrefix = currentUser.email!.split('@').first;
        userName = emailPrefix.isNotEmpty
            ? emailPrefix[0].toUpperCase() + emailPrefix.substring(1)
            : 'User';
      } else if (currentUser.phoneNumber?.isNotEmpty == true) {
        userName = currentUser.phoneNumber!;
      } else {
        userName = 'User';
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: context.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: context.pageBg,
        body: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              AppRefreshSliver(onRefresh: _onRefresh),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20.0,
                  vertical: 12.0,
                ),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // 1. Header
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 0),
                      child: _buildHeader(userName),
                    ),

                    const SizedBox(height: 18),

                    // Hijri date
                    const FadeSlideIn(
                      delay: Duration(milliseconds: 40),
                      child: HijriDateCard(),
                    ),

                    const SizedBox(height: 14),

                    // Next prayer: bento hero tile
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 60),
                      child: NextPrayerTile(
                        future: _prayerTimesFuture,
                        onTap: () => Navigator.of(context).push(
                          AppPageRoute.sharedAxis(const DailySalahScreen()),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // 2. Bento row: Health + Next Appointment
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 80),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: _buildHealthIndexCard()),
                            const SizedBox(width: 14),
                            Expanded(child: _buildNextAppointmentCard()),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 3. Holistic services
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 160),
                      child: _buildSectionHeader(
                        context.tr('holistic_services'),
                      ),
                    ),

                    const SizedBox(height: 2),

                    FadeSlideIn(
                      delay: const Duration(milliseconds: 200),
                      beginOffset: const Offset(0.05, 0),
                      child: _buildServicesRow(),
                    ),

                    const SizedBox(height: 24),

                    // 4. Best doctors
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 240),
                      child: _buildSectionHeader(context.tr('best_doctors')),
                    ),

                    const SizedBox(height: 12),

                    FadeSlideIn(
                      delay: const Duration(milliseconds: 280),
                      child: _RotatingPager(
                        count: _bestDoctors.length,
                        itemBuilder: (context, i) =>
                            _buildSpecialistCard(_bestDoctors[i]),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 5. Audio player
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 320),
                      child: _buildAudioPlayerCard(),
                    ),

                    const SizedBox(height: 24),

                    // 6. Today's prayer times
                    FadeSlideIn(
                      delay: const Duration(milliseconds: 360),
                      child: _buildPrayerTimesCard(),
                    ),

                    const SizedBox(height: 120),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────────────── Header ─────────────────────────────
  Widget _buildHeader(String userName) {
    return Row(
      children: [
        // Avatar with soft ring
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.cardBorder, width: 2.0),
            boxShadow: AppElevation.subtle,
            image: const DecorationImage(
              image: AssetImage('assets/logo/logo_app.png'),
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(width: 12),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Assalamu Alaikum,',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                userName,
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),

        _CircleIconButton(
          icon: Icons.notifications_none_rounded,
          onTap: () =>
              Navigator.of(context)
                  .push(AppPageRoute.sharedAxis(const NotificationScreen())),
        ),
        const SizedBox(width: 8),
        _CircleIconButton(
          customChild: AiIcon(color: context.textPrimary, size: 22),
          onTap: () =>
              Navigator.of(context)
                  .push(AppPageRoute.sharedAxis(const AISymptomGuideScreen())),
        ),
        const SizedBox(width: 8),
        _buildHeaderEmergencyButton(),
      ],
    );
  }

  Widget _buildHeaderEmergencyButton() {
    final isDark = context.isDarkMode;
    return PressScale(
      onTap: () {
        HapticFeedback.mediumImpact();
        showEmergencyChoice(context);
      },
      child: Tooltip(
        message: context.tr('emergency_support'),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF331515) : const Color(0xFFFDE8E8),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFE53935).withValues(alpha: 0.45),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE53935).withValues(alpha: 0.20),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const BreathingPulse(
            maxScale: 1.08,
            child: Icon(
              Icons.health_and_safety_rounded,
              color: Color(0xFFE53935),
              size: 21,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.accentGold,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: context.textPrimary,
          ),
        ),
      ],
    );
  }

  // ─────────────────── Health Index Card ────────────────────────────
  Widget _buildHealthIndexCard() {
    return HealthIndexBuilder(
      builder: (context, health) => _buildHealthIndexCardBody(health),
    );
  }

  Widget _buildHealthIndexCardBody(HealthIndexResult health) {
    final score = health.score;
    final toneColor = health.tone.color;
    return ModernCard(
      onTap: () =>
          Navigator.of(context)
              .push(AppPageRoute.sharedAxis(const HealthProfileDetailScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  context.tr('health_index'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondary,
                  ),
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.wb_sunny_outlined,
                color: Color(0xFFD49E35),
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              score == null
                  ? Text(
                      '--',
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: context.textSecondary,
                        height: 1.0,
                      ),
                    )
                  : AnimatedCounter(
                      value: score,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                        height: 1.0,
                      ),
                    ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  score == null ? 'Not started yet' : health.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: score == null ? context.textSecondary : toneColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Animated bar fill
          AnimatedBarFill(
            value: (score ?? 0) / 100,
            height: 5,
            color: toneColor,
          ),
          const SizedBox(height: 10),
          Text(
            score == null
                ? 'A gentle daily check-in will show your index'
                : 'Overall physical & spiritual wellness',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: context.textSecondary,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────── Next Appointment Card ────────────────────────
  Widget _buildNextAppointmentCard() {
    final currentUser = FirebaseService.currentUser;

    if (currentUser == null) {
      return _buildAppointmentCardUI(
        dateText: 'Nothing scheduled',
        timeText: 'Explore sessions when you are ready',
        doctorText: 'Browse Therapists',
        onTap: () => Navigator.of(context)
            .push(AppPageRoute.sharedAxis(const TherapistMarketplaceScreen())),
      );
    }

    return StreamBuilder<List<AppointmentModel>>(
      stream: FirebaseService.getPatientAppointments(currentUser.uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: SkeletonList(count: 1),
          );
        }
        final nextApp = nextAppointment(snapshot.data ?? [], DateTime.now());
        if (nextApp == null) {
          return _buildAppointmentCardUI(
            dateText: 'Nothing scheduled',
            timeText: 'Book a session when you are ready',
            doctorText: 'Book a Therapist',
            onTap: () => Navigator.of(
              context,
            ).push(AppPageRoute.sharedAxis(const TherapistMarketplaceScreen())),
          );
        }

        final formats = MaterialLocalizations.of(context);
        final time = nextApp.scheduledTime;
        return _buildAppointmentCardUI(
          dateText: formats.formatMediumDate(time),
          timeText: formats.formatTimeOfDay(TimeOfDay.fromDateTime(time)),
          doctorText: nextApp.therapistName.isNotEmpty
              ? nextApp.therapistName
              : nextApp.therapyType.replaceAll('_', ' '),
          onTap: () {},
        );
      },
    );
  }

  Widget _buildAppointmentCardUI({
    required String dateText,
    required String timeText,
    required String doctorText,
    required VoidCallback onTap,
  }) {
    return PressScale(
      onTap: onTap,
      hapticType: HapticFeedbackType.selection,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        // A Stack would loosen the height the row gives us, leaving this card
        // shorter than the Health Index card beside it; a Container fills it.
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          foregroundDecoration: IslamicPatternDecoration(),
          decoration: BoxDecoration(
            gradient: AppGradients.emeraldGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('next_appointment'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Colors.white.withValues(alpha: 0.70),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                dateText,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                timeText,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: Colors.white.withValues(alpha: 0.15)),
              const SizedBox(height: 10),
              Text(
                doctorText,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD49E35),
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ───────────────────── Audio Player Card ──────────────────────────
  Widget _buildAudioPlayerCard() {
    // Shares one controller with the full player, so playback started here
    // carries over when the card is opened (and back).
    return ListenableBuilder(
      listenable: RecitationPlayback.instance,
      builder: (context, _) {
        final controller = RecitationPlayback.instance.controller;
        if (controller == null) {
          return _buildAudioPlayerCardBody(
            kRecitationTracks[RecitationPlayback.defaultTrackId]!,
            null,
          );
        }
        return ListenableBuilder(
          listenable: controller,
          builder: (context, _) =>
              _buildAudioPlayerCardBody(controller.content, controller),
        );
      },
    );
  }

  void _onMiniPlayerPlayTap(RecitationPlayerController? controller) {
    if (controller == null) {
      // Nothing loaded yet: load the default recitation and start it.
      RecitationPlayback.instance.open(RecitationPlayback.defaultTrackId);
    } else {
      controller.togglePlayPause();
    }
  }

  String _clock(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  Widget _buildAudioPlayerCardBody(
    RecitationContent content,
    RecitationPlayerController? controller,
  ) {
    final playing = controller?.playing ?? false;
    final loading = controller?.loading ?? false;
    final failed = controller?.error != null;

    // "Surah Al-Baqarah · Ayah 2:3" once loaded, plain title before that.
    final subtitle = controller == null
        ? content.title
        : '${content.title} · Ayah ${controller.currentAyah.ref}';

    return ModernCard(
      padding: const EdgeInsets.all(18),
      onTap: () => Navigator.of(context).push(
        AppPageRoute.sharedAxis(
          FullAudioPlayerScreen(
            title: content.title,
            verses: '${content.ayahs.length} ayahs',
            trackId: content.id,
            // Opening the card must not restart or change what is playing.
            autoplay: false,
            continueInBackground: true,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      content.arabicTitle,
                      style: const TextStyle(
                        fontFamily: 'Cinzel',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      failed
                          ? "Couldn't load audio. Tap play to retry."
                          : 'Recited by Sheikh Al-Afasy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: failed
                            ? AppColors.danger
                            : context.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              // Play button with swap animation + ring glow when playing
              PressScale(
                hapticType: HapticFeedbackType.medium,
                onTap: () => _onMiniPlayerPlayTap(controller),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (playing)
                        const PulseRing(
                          color: AppColors.primaryGreen,
                          maxRadius: 28,
                          child: SizedBox(width: 48, height: 48),
                        ),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.primaryGreen,
                          shape: BoxShape.circle,
                          boxShadow: AppElevation.glow(
                            AppColors.primaryGreen,
                            strength: 0.3,
                          ),
                        ),
                        child: loading
                            ? const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : SwapReveal(
                                duration: AppMotion.fast,
                                child: Icon(
                                  playing
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  key: ValueKey<bool>(playing),
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Progress + times follow the playhead; tap the bar to jump to
          // that part of the recitation (by ayah).
          if (controller == null)
            _buildMiniProgress(content, null)
          else
            ValueListenableBuilder<Duration>(
              valueListenable: controller.position,
              builder: (context, _, _) =>
                  _buildMiniProgress(content, controller),
            ),
        ],
      ),
    );
  }

  Widget _buildMiniProgress(
    RecitationContent content,
    RecitationPlayerController? controller,
  ) {
    final total = controller?.estimatedTotal ?? Duration.zero;
    final timeStyle = TextStyle(
      fontFamily: 'Inter',
      fontSize: 11,
      color: context.textSecondary,
    );

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: controller == null
                ? null
                : (d) {
                    final n = content.ayahs.length;
                    final i = (d.localPosition.dx / constraints.maxWidth * n)
                        .floor()
                        .clamp(0, n - 1);
                    controller.playAyah(i);
                  },
            // Taller hit area than the 4px bar so it is easy to hit.
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AnimatedBarFill(
                value: controller?.overallProgress ?? 0,
                height: 4,
                color: AppColors.primaryGreen,
                duration: const Duration(milliseconds: 250),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Text(
              _clock(controller?.elapsed ?? Duration.zero),
              style: timeStyle,
            ),
            const Spacer(),
            Text(
              total == Duration.zero ? '--:--' : _clock(total),
              style: timeStyle,
            ),
          ],
        ),
      ],
    );
  }

  // ───────────────────── Services Row ───────────────────────────────
  Widget _buildServicesRow() {
    final isDark = context.isDarkMode;
    Color g(Color light) => isDark ? AppColors.accentGold : light;

    final services = <_ServiceSpec>[
      _ServiceSpec(
        label: context.tr('ruqyah'),
        customIcon: RuqyahDuaIcon(color: g(AppColors.primaryGreen), size: 30),
        bgColor: AppColors.tintMint,
        iconColor: g(AppColors.primaryGreen),
        target: const RuqyahHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('hijama'),
        customIcon: HijamaCuppingIcon(color: g(AppColors.warning), size: 30),
        bgColor: AppColors.tintSand,
        iconColor: g(AppColors.warning),
        target: const HijamaHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('acupuncture'),
        customIcon: AcupunctureIcon(color: g(AppColors.info), size: 30),
        bgColor: AppColors.tintMist,
        iconColor: g(AppColors.info),
        target: const AcupunctureHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('acupressure'),
        customIcon: AcupressureIcon(
          color: g(const Color(0xFFC86D51)),
          size: 30,
        ),
        bgColor: AppColors.tintRose,
        iconColor: g(const Color(0xFFC86D51)),
        target: const AcupressureHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('ayurvedic'),
        icon: Icons.spa_outlined,
        bgColor: AppColors.tintSage,
        iconColor: g(AppColors.accentSage),
        target: const AyurvedicHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('unani'),
        customIcon: UnaniTibbIcon(color: g(const Color(0xFFC59236)), size: 30),
        bgColor: const Color(0xFFFBF4E6),
        iconColor: g(const Color(0xFFC59236)),
        target: const UnaniHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('medicine'),
        customIcon: MedicineIcon(color: g(const Color(0xFF16A085)), size: 30),
        bgColor: const Color(0xFFEAF5F2),
        iconColor: g(const Color(0xFF16A085)),
        target: const MedicineHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('pathology'),
        icon: Icons.biotech_outlined,
        bgColor: AppColors.tintLilac,
        iconColor: g(AppColors.accentLilac),
        target: const PathologyHubScreen(),
      ),
      _ServiceSpec(
        label: context.tr('physiotherapy'),
        icon: Icons.accessibility_new_rounded,
        bgColor: AppColors.tintMist,
        iconColor: g(AppColors.info),
        target: const WellnessHubScreen.physiotherapy(),
      ),
      _ServiceSpec(
        label: context.tr('psychology'),
        icon: Icons.psychology_outlined,
        bgColor: AppColors.tintLilac,
        iconColor: g(AppColors.accentLilac),
        target: const WellnessHubScreen.psychology(),
      ),
    ];

    // Full-bleed row: cancels the page's 20px horizontal inset so the list
    // scrolls edge-to-edge. Padding lives inside the ListView so the circle
    // shadows have room before the viewport clips them.
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox(
        height: 116,
        child: OverflowBox(
          minWidth: constraints.maxWidth + 40,
          maxWidth: constraints.maxWidth + 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            itemCount: services.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final s = services[i];
              return FadeSlideIn(
                delay: Duration(milliseconds: 60 * i),
                beginOffset: const Offset(0.15, 0),
                child: _buildServiceIconCard(s),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildServiceIconCard(_ServiceSpec s) {
    return PressScale(
      onTap: () =>
          Navigator.of(context).push(AppPageRoute.sharedAxis(s.target)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: context.isDarkMode
                  ? AppColors.darkIconCircleBg
                  : s.bgColor,
              shape: BoxShape.circle,
              boxShadow: context.isDarkMode
                  ? []
                  : [
                      BoxShadow(
                        color: s.iconColor.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Center(
              child: s.customIcon ?? Icon(s.icon, color: s.iconColor, size: 30),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            s.label,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: context.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────── Prayer Times Card ──────────────────────────
  Widget _buildPrayerTimesCard() {
    return ModernCard(
      // Opens the full daily salah screen.
      onTap: () =>
          Navigator.of(context)
              .push(AppPageRoute.sharedAxis(const DailySalahScreen())),
      // No horizontal padding here: the slot list spans the full card width so
      // the active slot's glow isn't clipped; the header re-applies the inset.
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Flexible(
                  flex: 2,
                  child: Text(
                    context.tr('prayer_times'),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // Tap to choose where prayer times are for.
                Flexible(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showPrayerLocationSheet(context);
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 6,
                        ),
                        child: ListenableBuilder(
                          listenable: Listenable.merge([
                            PrayerLocationService.instance,
                            PrayerLocationService.instance.locationNotifier,
                          ]),
                          builder: (context, _) {
                            final svc = PrayerLocationService.instance;
                            final accent = context.isDarkMode
                                ? AppColors.accentGold
                                : AppColors.primaryGreen;
                            final following =
                                svc.autoDetect &&
                                svc.status == AutoLocationStatus.detected;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  following
                                      ? Icons.my_location_rounded
                                      : Icons.location_on_rounded,
                                  size: 14,
                                  color: accent,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    svc.current.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: accent,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: accent,
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<PrayerTimesModel>(
            future: _prayerTimesFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SkeletonList(count: 2);
              }
              final times = snapshot.data ?? PrayerTimesModel.fallback();

              final prayers = <(String, String)>[
                ('Fajr', times.fajr),
                ('Dhuhr', times.dhuhr),
                ('Asr', times.asr),
                ('Maghrib', times.maghrib),
                ('Isha', times.isha),
                ('Jummah', times.jummah),
              ];

              // Re-evaluated on a timer so the highlighted prayer moves on as
              // the day goes by, without needing to leave and reopen the tab.
              return _MinuteTicker(
                builder: (context) => PrayerTimesKnobCarousel(
                  prayers: prayers,
                  activePrayer: PrayerTimesService.getActivePrayerName(times),
                  onOpenFullSchedule: () => Navigator.of(context)
                      .push(AppPageRoute.sharedAxis(const DailySalahScreen())),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ───────────────────── Specialist Card ────────────────────────────
  static const List<_Doctor> _bestDoctors = [
    _Doctor(
      name: 'Dr. Salma Rahman',
      title: 'Licensed Ruqyah Specialist',
      rating: '4.9',
      reviews: 120,
      price: 1200,
      useLogo: true,
    ),
    _Doctor(
      name: 'Dr. Abdullah Karim',
      title: 'Hijama & Acupuncture',
      rating: '4.8',
      reviews: 96,
      price: 1000,
    ),
    _Doctor(
      name: 'Dr. Nusrat Jahan',
      title: 'Homeopathy & Naturopathy',
      rating: '4.7',
      reviews: 84,
      price: 800,
    ),
  ];

  Widget _buildSpecialistCard(_Doctor doctor) {
    return ModernCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF1E3A2F),
                image: doctor.useLogo
                    ? const DecorationImage(
                        image: AssetImage('assets/logo/logo_app.png'),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: doctor.useLogo
                  ? null
                  : Text(
                      doctor.initials,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.accentGold,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  doctor.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  doctor.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: context.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                // Scales down instead of overflowing when text is very large.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFD49E35),
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${doctor.rating} ',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD49E35),
                        ),
                      ),
                      Text(
                        '(${doctor.reviews} reviews)',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: context.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _GradientButton(
            label: 'Book',
            onTap: () => Navigator.of(context).push(
              AppPageRoute.sharedAxis(
                BookAppointmentScreen(
                  therapistName: doctor.name,
                  basePrice: doctor.price,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Internal pieces ──────────────────────────

/// A one-card-at-a-time pager that moves to the next page every 5 seconds and
/// can be swiped by hand. Touching it pauses the auto-advance until the finger
/// lifts, and it stays still when the system asks for reduced motion.
class _RotatingPager extends StatefulWidget {
  final int count;
  final IndexedWidgetBuilder itemBuilder;
  const _RotatingPager({required this.count, required this.itemBuilder});

  static const Duration interval = Duration(seconds: 5);

  @override
  State<_RotatingPager> createState() => _RotatingPagerState();
}

class _RotatingPagerState extends State<_RotatingPager> {
  final PageController _controller = PageController();
  Timer? _timer;
  int _page = 0;
  bool _touching = false;

  @override
  void initState() {
    super.initState();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (widget.count < 2) return;
    _timer = Timer.periodic(_RotatingPager.interval, (_) => _advance());
  }

  void _advance() {
    if (!mounted || _touching || !_controller.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) return;
    final next = (_page + 1) % widget.count;
    if (next == 0) {
      _controller.animateToPage(
        0,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The card is a fixed 58px avatar plus padding; grow with the text size so
    // larger fonts are not clipped.
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final height = 100.0 + (scale > 1 ? (scale - 1) * 100 : 0);
    final accent = context.isDarkMode
        ? AppColors.accentGold
        : AppColors.primaryGreen;

    return Column(
      children: [
        SizedBox(
          height: height,
          child: Listener(
            onPointerDown: (_) => _touching = true,
            onPointerUp: (_) {
              _touching = false;
              _restartTimer(); // a full 5s after the last touch
            },
            onPointerCancel: (_) {
              _touching = false;
              _restartTimer();
            },
            child: PageView.builder(
              controller: _controller,
              itemCount: widget.count,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => widget.itemBuilder(context, i),
            ),
          ),
        ),
        if (widget.count > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? accent : accent.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Mock data for the "Best Doctors" list on Home.
class _Doctor {
  final String name;
  final String title;
  final String rating;
  final int reviews;
  final int price;
  final bool useLogo;
  const _Doctor({
    required this.name,
    required this.title,
    required this.rating,
    required this.reviews,
    required this.price,
    this.useLogo = false,
  });

  /// "Dr. Abdullah Karim" -> "AK".
  String get initials {
    final parts = name
        .replaceFirst(RegExp(r'^Dr\.?\s*'), '')
        .split(' ')
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

/// Rebuilds its child every 30 seconds so time-of-day state stays current.
class _MinuteTicker extends StatefulWidget {
  final WidgetBuilder builder;
  const _MinuteTicker({required this.builder});

  @override
  State<_MinuteTicker> createState() => _MinuteTickerState();
}

class _MinuteTickerState extends State<_MinuteTicker> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class _CircleIconButton extends StatelessWidget {
  final IconData? icon;
  final Widget? customChild;
  final VoidCallback onTap;
  const _CircleIconButton({this.icon, this.customChild, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: context.cardBg,
          shape: BoxShape.circle,
          boxShadow: AppElevation.subtle,
        ),
        alignment: Alignment.center,
        child: customChild ?? Icon(icon, color: context.textPrimary, size: 22),
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _GradientButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PressScale(
      hapticType: HapticFeedbackType.medium,
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          gradient: AppGradients.greenButtonGradient,
          borderRadius: BorderRadius.circular(12),
          boxShadow: AppElevation.glow(AppColors.primaryGreen, strength: 0.25),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ServiceSpec {
  final String label;
  final IconData? icon;
  final Widget? customIcon;
  final Color bgColor;
  final Color iconColor;
  final Widget target;

  const _ServiceSpec({
    required this.label,
    this.icon,
    this.customIcon,
    required this.bgColor,
    required this.iconColor,
    required this.target,
  });
}
