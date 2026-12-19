import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/booking_service.dart';
import '../services/practitioner_listing.dart' show kWeekdays;
import '../theme/app_gradients.dart';
import '../widgets/app_toast.dart';
import 'booking_confirmation_screen.dart';
import '../localization/phrases.dart';
import '../theme/app_theme.dart';

class BookAppointmentScreen extends StatefulWidget {
  final String therapistName;
  final int basePrice;

  final String therapistId;

  /// The therapist's specialty, used to preselect the service.
  final String category;

  /// The practitioner's own days and times (`Mon` to `Sun`); null offers the
  /// fixed default times used for the sample therapists.
  final Map<String, List<String>>? weeklyHours;

  const BookAppointmentScreen({
    super.key,
    this.therapistName = 'Dr. Salma Rahman',
    this.basePrice = 1200,
    this.therapistId = '',
    this.category = '',
    this.weeklyHours,
  });

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  late String _selectedService;
  String _consultationMode = 'In-person'; // 'In-person' or 'Video Call'
  late DateTime _selectedDay;
  late DateTime _month;
  String? _selectedSlot;
  final _repository = const FirestoreBookingRepository();
  final TextEditingController _reasonController = TextEditingController();

  final List<String> _services = const [
    'Ruqyah Healing (In-person)',
    'Hijama Therapy (In-person)',
    'Acupuncture Consultation',
    'Online Ruqyah Video Session',
  ];

  final List<String> _timeSlots = const [
    '9:00 AM',
    '10:30 AM',
    '12:30 PM',
    '3:00 PM',
    '4:30 PM',
    '6:00 PM',
  ];

  @override
  void initState() {
    super.initState();
    _selectedService = _services.firstWhere(
      (s) => widget.category.isNotEmpty && s.startsWith(widget.category),
      orElse: () => _services.first,
    );
    // Today, unless every slot has already passed. A practitioner with their
    // own hours starts on the first day (within two weeks) that has a free time.
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!_slotsFor(day).any((s) => _isFree(day, s))) {
      final next = [
        for (var i = 1; i < 14; i++) DateTime(now.year, now.month, now.day + i),
      ].where((d) => _slotsFor(d).any((s) => _isFree(d, s))).firstOrNull;
      day = next ?? DateTime(now.year, now.month, now.day + 1);
    }
    _month = DateTime(day.year, day.month);
    _selectDay(day);
  }

  /// The times offered on [day], earliest first.
  List<String> _slotsFor(DateTime day) {
    final hours = widget.weeklyHours;
    if (hours == null) return _timeSlots;
    return [...?hours[kWeekdays[day.weekday - 1]]].where(isValidSlot).toList()
      ..sort((a, b) => slotTime(day, a).compareTo(slotTime(day, b)));
  }

  bool _isFree(DateTime day, String slot) =>
      slotTime(day, slot).isAfter(DateTime.now());

  void _selectDay(DateTime day) {
    _selectedDay = day;
    _selectedSlot = keepOrPickSlot(
      _selectedSlot,
      _slotsFor(day),
      (s) => _isFree(day, s),
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _showServiceDropdown() {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Material(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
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
              Text(
                phrase('Select Therapy Service'),
                style: TextStyle(
                  fontFamily: 'Cinzel',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              const SizedBox(height: 14),
              ..._services.map((service) {
                final isSelected = service == _selectedService;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  title: Text(
                    phrase(service),
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? const Color(0xFF0B4632)
                          : AppColors.lightTextPrimary,
                    ),
                  ),
                  trailing: isSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: Color(0xFF0B4632),
                        )
                      : null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _selectedService = service;
                    });
                    Navigator.of(context).pop();
                  },
                );
              }),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  void _handleContinue() {
    final slot = _selectedSlot;
    if (slot == null || !_isFree(_selectedDay, slot)) {
      AppToast.show(
        context,
        title: phrase('Choose another time'),
        message: _slotsFor(_selectedDay).isEmpty
            ? phrase('No times available this day')
            : phrase('That time has passed. Please pick a later one.'),
        type: ToastType.info,
      );
      return;
    }
    HapticFeedback.lightImpact();
    final online =
        _consultationMode == 'Video Call' ||
        _selectedService.startsWith('Online');
    var service = phrase(_selectedService);
    if (online && _selectedService.contains('In-person')) {
      service = service.replaceAll(RegExp(r'\s*\([^)]*\)$'), '');
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            BookingConfirmationScreen(
              doctorName: widget.therapistName,
              serviceName: service,
              date: MaterialLocalizations.of(
                context,
              ).formatFullDate(_selectedDay),
              time: '${localTime(context, slot)} ${phrase('({n} min)', 45)}',
              location: phrase(
                online
                    ? 'Online Session'
                    : 'Ruqyah Healing Clinic, Mirpur 10, Dhaka, Bangladesh',
              ),
              sessionFee: widget.basePrice,
              serviceCharge: 60,
              therapistId: widget.therapistId,
              therapyType: therapyTypeFor(_selectedService, online: online),
              scheduledTime: slotTime(_selectedDay, slot),
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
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
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.lightBackground,
        appBar: AppBar(
          backgroundColor: AppColors.lightBackground,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.lightCardBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.lightCardBorder,
                  width: 1.0,
                ),
              ),
              child: IconButton(
                icon: const Icon(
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
          title: Text(
            phrase('Book Appointment'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Select Service Dropdown Card
              _buildSelectServiceCard(),

              const SizedBox(height: 16),

              // 2. Consultation Mode Segmented Toggle (In-person vs Video Call)
              _buildConsultationModeSegment(),

              const SizedBox(height: 20),

              // 3. Calendar Card
              _buildCalendarCard(),

              const SizedBox(height: 20),

              // 4. Available Slots Section
              _buildAvailableSlotsSection(),

              const SizedBox(height: 20),

              // 5. Pricing & Patient Profile Summary Card
              _buildSummaryCard(),

              const SizedBox(height: 20),

              // 6. Reason for Visit Input Field
              _buildReasonInputSection(),

              const SizedBox(height: 24),

              // 7. Bottom Primary Action Button: Continue
              _buildContinueButton(),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // 1. Select Service Dropdown Card
  Widget _buildSelectServiceCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _showServiceDropdown,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                // Crescent Moon Icon Container
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFF0B4632),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.nights_stay_rounded,
                      color: AppColors.lightCardBorder,
                      size: 24,
                    ),
                  ),
                ),

                const SizedBox(width: 14),

                // Text Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        phrase('Select Service'),
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        phrase(_selectedService),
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

                // Dropdown Arrow
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppColors.lightTextSecondary,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // 2. Consultation Mode Segmented Toggle (In-person / Video Call)
  Widget _buildConsultationModeSegment() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightCardBorder, width: 1.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegmentOption(
              label: phrase('In-person'),
              icon: null,
              isSelected: _consultationMode == 'In-person',
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _consultationMode = 'In-person');
              },
            ),
          ),
          Expanded(
            child: _buildSegmentOption(
              label: phrase('Video Call'),
              icon: Icons.desktop_windows_outlined,
              isSelected: _consultationMode == 'Video Call',
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _consultationMode = 'Video Call');
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentOption({
    required String label,
    required IconData? icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 44,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF0B4632) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : AppColors.lightTextSecondary,
              ),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected
                      ? Colors.white
                      : AppColors.lightTextSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3. Calendar Card
  Widget _buildCalendarCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          // Month Navigation Header
          Row(
            children: [
              Expanded(
                child: Text(
                MaterialLocalizations.of(context).formatMonthYear(_month),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              ),
              _buildCalendarNavArrow(
                icon: Icons.chevron_left_rounded,
                onTap: () => _moveMonth(-1),
              ),
              const SizedBox(width: 8),
              _buildCalendarNavArrow(
                icon: Icons.chevron_right_rounded,
                onTap: () => _moveMonth(1),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Days of Week Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  phrase('SUN'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('MON'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('TUE'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('WED'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('THU'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('FRI'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  phrase('SAT'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Calendar Days Grid (5 Rows x 7 Days)
          _buildCalendarGrid(),
        ],
      ),
    );
  }

  Widget _buildCalendarNavArrow({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.lightBackground,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.lightTextPrimary, size: 20),
      ),
    );
  }

  /// Never back past the current month.
  void _moveMonth(int by) {
    final month = DateTime(_month.year, _month.month + by);
    final now = DateTime.now();
    if (month.isBefore(DateTime(now.year, now.month))) return;
    HapticFeedback.selectionClick();
    setState(() => _month = month);
  }

  Widget _buildCalendarGrid() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Weeks start on Sunday.
    final leading = _month.weekday % 7;
    final days = DateTime(_month.year, _month.month + 1, 0).day;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: ((leading + days) / 7).ceil() * 7,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        final dayNum = index - leading + 1;
        if (dayNum < 1 || dayNum > days) return const SizedBox.shrink();

        final date = DateTime(_month.year, _month.month, dayNum);
        final isPast = date.isBefore(today);
        final isToday = date == today;
        final isSelected = date == _selectedDay;

        return GestureDetector(
          onTap: isPast
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectDay(date));
                },
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? const Color(0xFF0B4632) : Colors.transparent,
              border: isToday && !isSelected
                  ? Border.all(color: const Color(0xFF0B4632), width: 1.5)
                  : null,
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: const Color(0xFF0B4632).withValues(alpha: 0.30),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            child: Center(
              child: Text(
                '$dayNum',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14,
                  fontWeight: isSelected || isToday
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : isPast
                      ? AppColors.lightCardBorderStrong
                      : AppColors.lightTextPrimary,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // 4. Available Slots Section
  Widget _buildAvailableSlotsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          phrase(
            'Available on {n}',
            MaterialLocalizations.of(context)
                .formatMediumDate(_selectedDay),
          ),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),

        const SizedBox(height: 12),

        // Grid of slots (3 columns), or a note when the day has none.
        if (_slotsFor(_selectedDay).isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              phrase('No times available this day'),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13.5,
                color: AppColors.lightTextSecondary,
              ),
            ),
          )
        else
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _slotsFor(_selectedDay).length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisExtent: 46,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
          ),
          itemBuilder: (context, index) {
            final slot = _slotsFor(_selectedDay)[index];
            final isSelected = slot == _selectedSlot;
            final isFree = _isFree(_selectedDay, slot);

            return InkWell(
              onTap: !isFree
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedSlot = slot);
                    },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF0B4632) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF0B4632)
                        : AppColors.lightCardBorder,
                    width: 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: const Color(0xFF0B4632)
                                .withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : [],
                ),
                child: Center(
                  child: Text(
                    localTime(context, slot),
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : isFree
                          ? AppColors.lightTextSecondary
                          : AppColors.lightCardBorderStrong,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  String get _patientName {
    final name = _repository.user?.name ?? '';
    return name.isEmpty ? phrase('You') : name;
  }

  // 5. Pricing & Patient Profile Summary Card
  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          // Session Fee Row
          Row(
            children: [
              Text(
                phrase('Session Fee'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppColors.lightTextMuted,
                ),
              ),
              const Spacer(),
              Text(
                '৳${widget.basePrice}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Duration Row
          Row(
            children: [
              Text(
                phrase('Duration'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppColors.lightTextMuted,
                ),
              ),
              Spacer(),
              Text(
                phrase('{n} minutes', 45),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.lightCardBorder),
          const SizedBox(height: 12),

          // Patient Profile Row
          Row(
            children: [
              Flexible(
                child: Text(
                  phrase('Patient Profile'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                },
                child: Row(
                  children: [
                    Text(
                      _patientName,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0B4632),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: Color(0xFF0B4632),
                      size: 16,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 6. Reason for Visit Input Field
  Widget _buildReasonInputSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          phrase('Reason for Visit'),
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 15.5,
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.lightCardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightCardBorder, width: 1.0),
          ),
          child: TextField(
            controller: _reasonController,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 14.5,
              color: AppColors.lightTextPrimary,
            ),
            decoration: InputDecoration(
              hintText: phrase('e.g., Anxiety, Jinn, Evil Eye'),
              hintStyle: TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                color: AppColors.lightTextMuted,
              ),
              border: InputBorder.none,
              isDense: true,
            ),
          ),
        ),
      ],
    );
  }

  // 7. Bottom Primary Action Button: Continue
  Widget _buildContinueButton() {
    return Container(
      width: double.infinity,
      height: 56,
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
          onTap: _handleContinue,
          borderRadius: BorderRadius.circular(18),
          splashColor: Colors.white.withValues(alpha: 0.15),
          child: Center(
            child: Text(
              phrase('Continue'),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
