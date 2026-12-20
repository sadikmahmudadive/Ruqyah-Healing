import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/app_toast.dart';
import '../widgets/hijama_cupping_icon.dart';
import '../localization/phrases.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/app_background.dart';

class HijamaSessionDetailScreen extends StatefulWidget {
  const HijamaSessionDetailScreen({super.key});

  @override
  State<HijamaSessionDetailScreen> createState() =>
      _HijamaSessionDetailScreenState();
}

class _HijamaSessionDetailScreenState extends State<HijamaSessionDetailScreen> {
  final List<String> _supplies = const [
    'Cups (Various Sizes)',
    'Sterile Lancets',
    'Alcohol Swabs',
    'Gloves',
    'Gauze & Cotton',
  ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: AppScaffold(
        alwaysLight: true,
        appBar: AppBar(
          elevation: 0,
          leading: Padding(
            padding: EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
            child: Container(
              decoration: BoxDecoration(
                color: context.headerInk,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.lightCardBorder,
                  width: 1.0,
                ),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.arrow_back_rounded,
                  color: AppColors.lightTextPrimary,
                  size: 20,
                ),
                onPressed: () => Navigator.of(context).pop(),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
          centerTitle: true,
          title: Column(
            children: [
              Text(
                phrase('Session Detail & Log'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: context.headerInk,
                ),
              ),
              SizedBox(height: 2),
              Text(
                '${phrase('Wet Cupping')} • ${MaterialLocalizations.of(context).formatMediumDate(DateTime(2024, 5, 20))}',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  color: context.headerInkSoft,
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: EdgeInsets.only(
                right: 16.0,
                top: 8.0,
                bottom: 8.0,
              ),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.headerInk,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.lightCardBorder,
                    width: 1.0,
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: AppColors.lightTextPrimary,
                    size: 20,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                  },
                  padding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
          toolbarHeight: 68,
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeSlideIn(
                delay: AppMotion.staggerStep * 0,
                child: _buildPractitionerCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 1,
                child: _buildDateTimeStatusRow(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 2,
                child: _buildProcedureTypeCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 3,
                child: _buildTreatedPointsCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 4,
                child: _buildBloodVolumeCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 5,
                child: _buildSuppliesCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildSessionNotesCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildBeforeAfterPhotosCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildClinicalReportCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildAmountInputCard(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildActionBentoRow(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildScheduledFollowUpBanner(),
              ),
              const SizedBox(height: 14),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 6,
                child: _buildProfessionalDisclaimerBanner(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // 1. Practitioner Info Card
  Widget _buildPractitionerCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: Color(0xFF1E3A2F),
                image: DecorationImage(
                  image: AssetImage('assets/logo/logo_app.png'),
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dr. Saifur Rahman',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  phrase('Ruqyah & Hijama Specialist'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.star_rounded,
                      color: Color(0xFFD49E35),
                      size: 15,
                    ),
                    SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        '4.9 ',
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        phrase('({n} sessions)', 126),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          color: AppColors.lightTextMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: AppColors.tintMint,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: Icon(
                Icons.phone_outlined,
                color: context.greenInk,
                size: 20,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
              },
            ),
          ),
        ],
      ),
    );
  }

  // 2. Date, Time & Status Bento Row
  Widget _buildDateTimeStatusRow() {
    return Row(
      children: [
        // Date Box
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightCardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phrase('DATE'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextMuted,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  MaterialLocalizations.of(context).formatMediumDate(DateTime(2024, 5, 20)),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Time Box
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightCardBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phrase('TIME'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextMuted,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  MaterialLocalizations.of(context).formatTimeOfDay(const TimeOfDay(hour: 10, minute: 30)),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(width: 10),

        // Status Box
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.tintMint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phrase('STATUS'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: context.greenInk,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  phrase('Completed'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: context.greenInk,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // 3. Procedure Type Card
  Widget _buildProcedureTypeCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.tintMint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(
              child: HijamaCuppingIcon(color: Color(0xFF1F4D2E), size: 24),
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phrase('PROCEDURE TYPE'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.lightTextMuted,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  phrase('Wet Cupping (Hijama)'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  phrase('Detox & Relief Plan • {n} cups applied', 6),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 4. Treated Points Anatomy Card
  Widget _buildTreatedPointsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Flexible(child: Text(
                phrase('Treated Points'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              )),
              Spacer(),
              Flexible(child: Text(
                phrase('{n} Points', 6),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFD49E35),
                ),
              )),],
          ),

          const SizedBox(height: 10),

          // Legend
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _DotLegend(color: Color(0xFF1F4D2E), label: phrase('Primary')),
              _DotLegend(color: Color(0xFF2ECC71), label: phrase('Secondary')),
              _DotLegend(color: Color(0xFFD49E35), label: phrase('Previous')),
            ],
          ),

          const SizedBox(height: 16),

          // Miniature Body Silhouettes (Front & Back)
          Container(
            height: 180,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.lightBackground,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Front Body View with Points
                Stack(
                  alignment: Alignment.center,
                  children: const [
                    CustomPaint(
                      size: Size(80, 150),
                      painter: _MiniAnatomyPainter(isBack: false),
                    ),
                    Positioned(
                      top: 30,
                      left: 20,
                      child: _PointDot(color: Color(0xFF1F4D2E)),
                    ),
                    Positioned(
                      top: 55,
                      right: 18,
                      child: _PointDot(color: Color(0xFF2ECC71)),
                    ),
                    Positioned(
                      bottom: 40,
                      left: 15,
                      child: _PointDot(color: Color(0xFFD49E35)),
                    ),
                  ],
                ),

                // Back Body View with Points
                Stack(
                  alignment: Alignment.center,
                  children: const [
                    CustomPaint(
                      size: Size(80, 150),
                      painter: _MiniAnatomyPainter(isBack: true),
                    ),
                    Positioned(
                      top: 25,
                      right: 22,
                      child: _PointDot(color: Color(0xFF1F4D2E)),
                    ),
                    Positioned(
                      top: 45,
                      left: 20,
                      child: _PointDot(color: Color(0xFF1F4D2E)),
                    ),
                    Positioned(
                      bottom: 50,
                      right: 18,
                      child: _PointDot(color: Color(0xFFD49E35)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.lightCardBorder),
          const SizedBox(height: 12),

          // Consent Signed Row
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: context.greenInk,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                phrase('Consent'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              Spacer(),
              Text(
                phrase('Signed'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 5. Blood Volume Record Card
  Widget _buildBloodVolumeCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase('Blood Volume Record'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              _buildStatBox(label: phrase('VOLUME'), value: '45 ml'),
              const SizedBox(width: 10),
              _buildStatBox(label: phrase('COLOR'), value: phrase('Dark Red')),
              const SizedBox(width: 10),
              _buildStatBox(label: phrase('CUPS'), value: '6'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox({required String label, required String value}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.lightBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 6. Supplies Checklist Card
  Widget _buildSuppliesCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase('Supplies (Sterile & Single Use)'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),

          const SizedBox(height: 12),

          ..._supplies.map((item) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: context.greenInk,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: Text(
                    phrase(item),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      color: AppColors.lightTextSecondary,
                    ),
                  )),],
              ),
            );
          }),
        ],
      ),
    );
  }

  // 7. Session Notes Card
  Widget _buildSessionNotesCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase('Session Notes'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
          SizedBox(height: 8),
          Text(
            phrase('Well tolerated. Moderate cups used on upper back and shoulders. Good response noted. Patient reported relief post-session.'),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              color: AppColors.lightTextSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // 8. Before & After Photos Card
  Widget _buildBeforeAfterPhotosCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase('Before & After'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 110,
                      decoration: BoxDecoration(
                        color: AppColors.lightBackground,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.camera_alt_outlined,
                          color: AppColors.lightTextMuted,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      phrase('Before'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 110,
                      decoration: BoxDecoration(
                        color: AppColors.lightBackground,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.camera_alt_outlined,
                          color: AppColors.lightTextMuted,
                          size: 32,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      phrase('After'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Icon(
                Icons.photo_library_outlined,
                color: AppColors.lightTextMuted,
                size: 16,
              ),
              SizedBox(width: 6),
              Flexible(
                child: Text(
                  phrase('{n} photos attached to this session', 2),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 9. Clinical Report Card
  Widget _buildClinicalReportCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  phrase('Clinical Report'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  AppToast.show(
                    context,
                    title: phrase('Downloading Report'),
                    message: phrase('Clinical session report PDF is downloading.'),
                    type: ToastType.info,
                  );
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tintMint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    phrase('Download PDF'),
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: context.greenInk,
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Flexible(
                child: Text(
                  phrase('Aftercare Provided'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ),
              Spacer(),
              Flexible(
                child: Text(
                  phrase('Yes – Guidance shared'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          Row(
            children: [
              Flexible(child: Text(
                phrase('Plan Type'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: AppColors.lightTextSecondary,
                ),
              )),
              Spacer(),
              Flexible(child: Text(
                phrase('Detox & Relief'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              )),],
          ),

          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.lightCardBorder),
          const SizedBox(height: 12),

          Row(
            children: [
              Text(
                phrase('Total Cost'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              Spacer(),
              Text(
                '৳1,500',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 10. Amount Input Card
  Widget _buildAmountInputCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phrase('Amount (Optional)'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.lightBackground,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: const [
                Expanded(
                  child: Text(
                    '1500',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                ),
                Text(
                  'BDT',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 11. Quick Action Bento Cards Row
  Widget _buildActionBentoRow() {
    return Row(
      children: [
        // Aftercare Provided
        Expanded(
          child: _buildBentoCard(
            icon: Icons.description_outlined,
            title: phrase('Aftercare Provided'),
            subtitle: phrase('Guidance shared'),
          ),
        ),
        const SizedBox(width: 12),
        // Photos
        Expanded(
          child: _buildBentoCard(
            icon: Icons.camera_alt_outlined,
            title: phrase('Photos'),
            subtitle: phrase('{n} photos', 2),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoCard({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.tintMint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: context.greenInk, size: 20),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11,
              color: AppColors.lightTextMuted,
            ),
          ),
        ],
      ),
    );
  }

  // 12. Scheduled Follow-up Banner Card
  Widget _buildScheduledFollowUpBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.tintMint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF1F4D2E).withValues(alpha: 0.20),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFF1F4D2E),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),

          const SizedBox(width: 14),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phrase('Scheduled Follow–up'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: context.greenInk,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  phrase('Check-in on {n}', MaterialLocalizations.of(context).formatMediumDate(DateTime(2024, 5, 22))),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12.5,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 13. Professional Disclaimer Banner
  Widget _buildProfessionalDisclaimerBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF6EEE2),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFD49E35).withValues(alpha: 0.30),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.spa_outlined, color: Color(0xFFB8862B), size: 18),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              phrase('For your safety, this app does not give instructions for invasive procedures.'),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: Color(0xFF576760),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DotLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _DotLegend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.lightTextSecondary,
          ),
        ),
      ],
    );
  }
}

class _PointDot extends StatelessWidget {
  final Color color;

  const _PointDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(color: color.withValues(alpha: 0.40), blurRadius: 6),
        ],
      ),
    );
  }
}

class _MiniAnatomyPainter extends CustomPainter {
  final bool isBack;

  const _MiniAnatomyPainter({required this.isBack});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.lightTextMuted.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final fillPaint = Paint()
      ..color = AppColors.lightCardBorder.withValues(alpha: 0.40)
      ..style = PaintingStyle.fill;

    final centerX = size.width / 2;

    final Path bodyPath = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(centerX, size.height * 0.12),
          radius: 10,
        ),
      )
      ..moveTo(centerX - 4, size.height * 0.18)
      ..lineTo(centerX - 18, size.height * 0.24)
      ..lineTo(centerX - 22, size.height * 0.48)
      ..lineTo(centerX - 18, size.height * 0.48)
      ..lineTo(centerX - 12, size.height * 0.32)
      ..lineTo(centerX - 10, size.height * 0.58)
      ..lineTo(centerX - 8, size.height * 0.90)
      ..lineTo(centerX - 2, size.height * 0.90)
      ..lineTo(centerX, size.height * 0.58)
      ..lineTo(centerX + 2, size.height * 0.90)
      ..lineTo(centerX + 8, size.height * 0.90)
      ..lineTo(centerX + 10, size.height * 0.58)
      ..lineTo(centerX + 12, size.height * 0.32)
      ..lineTo(centerX + 18, size.height * 0.48)
      ..lineTo(centerX + 22, size.height * 0.48)
      ..lineTo(centerX + 18, size.height * 0.24)
      ..lineTo(centerX + 4, size.height * 0.18)
      ..close();

    canvas.drawPath(bodyPath, fillPaint);
    canvas.drawPath(bodyPath, paint);
  }

  @override
  bool shouldRepaint(covariant _MiniAnatomyPainter oldDelegate) => false;
}
