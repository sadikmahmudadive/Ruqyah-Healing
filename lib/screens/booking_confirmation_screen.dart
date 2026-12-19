import 'package:flutter/material.dart';

import '../widgets/illustrations/ruqyah_illustrations.dart';

import 'package:flutter/services.dart';

import '../models/appointment_model.dart';
import '../services/booking_service.dart';
import '../theme/app_gradients.dart';
import '../widgets/app_toast.dart';
import 'main_navigation_shell.dart';
import '../localization/phrases.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';

class BookingConfirmationScreen extends StatefulWidget {
  final String doctorName;
  final String serviceName;
  final String date;
  final String time;
  final String location;
  final int sessionFee;
  final int serviceCharge;

  final String therapistId;
  final String therapyType;

  /// Tomorrow at 10:30 when not given.
  final DateTime? scheduledTime;
  final BookingRepository repository;

  const BookingConfirmationScreen({
    super.key,
    this.therapistId = '',
    this.therapyType = 'Ruqyah_Physical',
    this.scheduledTime,
    this.repository = const FirestoreBookingRepository(),
    this.doctorName = 'Dr. Salma Rahman',
    this.serviceName = 'Ruqyah Healing (In-person)',
    this.date = 'Mon, May 20, 2024',
    this.time = '10:30 AM (45 min)',
    this.location = 'Ruqyah Healing Clinic, Mirpur 10, Dhaka, Bangladesh',
    this.sessionFee = 1200,
    this.serviceCharge = 60,
  });

  @override
  State<BookingConfirmationScreen> createState() =>
      _BookingConfirmationScreenState();
}

class _BookingConfirmationScreenState extends State<BookingConfirmationScreen> {
  String _selectedPaymentMethod = 'bKash'; // 'bKash', 'Nagad', 'Card'
  final TextEditingController _couponController = TextEditingController();
  bool _agreedToTerms = true;
  bool _isCouponApplied = false;
  int _discount = 0;
  bool _saving = false;

  /// One id per screen, so trying again cannot book twice.
  String? _appointmentId;

  @override
  void dispose() {
    _couponController.dispose();
    super.dispose();
  }

  void _handleApplyCoupon() {
    final code = _couponController.text.trim().toUpperCase();
    if (code.isEmpty) return;

    HapticFeedback.lightImpact();
    setState(() {
      if (code == 'RUQYAH10' || code == 'HEALING') {
        _discount = 120;
        _isCouponApplied = true;
        AppToast.show(
          context,
          title: phrase('Coupon Applied'),
          message: phrase('৳{n} discount successfully applied.', 120),
          type: ToastType.success,
        );
      } else {
        AppToast.show(
          context,
          title: phrase('Code not recognised'),
          message: phrase('Please check the code and try again whenever you like.'),
          type: ToastType.info,
        );
      }
    });
  }

  Future<void> _handleConfirmAndPay() async {
    if (_saving) return;
    if (!_agreedToTerms) {
      AppToast.show(
        context,
        title: phrase('One more step'),
        message: phrase(
          'Please agree to the Terms & Privacy Policy to continue.',
        ),
        type: ToastType.info,
      );
      return;
    }
    final user = widget.repository.user;
    if (user == null) {
      AppToast.show(
        context,
        title: phrase('Sign in to book'),
        message: phrase('Sign in so the appointment is saved to your account.'),
        type: ToastType.info,
      );
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _saving = true);
    var sent = true;
    try {
      final now = DateTime.now();
      final appointment = AppointmentModel(
        appointmentId: _appointmentId ??= widget.repository.newId(),
        patientId: user.uid,
        therapistId: widget.therapistId,
        therapistName: widget.doctorName,
        therapyType: widget.therapyType,
        scheduledTime:
            widget.scheduledTime ??
            DateTime(now.year, now.month, now.day + 1, 10, 30),
        status: kStatusPending,
        patientName: user.name,
        paymentId: '',
        fee: widget.sessionFee + widget.serviceCharge - _discount,
        createdAt: now,
      );
      // Offline, the write is queued and only completes once back online.
      await widget.repository
          .save(appointment)
          .timeout(const Duration(seconds: 10), onTimeout: () => sent = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.show(
        context,
        title: phrase('Booking failed'),
        message: phrase('Nothing was saved. Please try again.'),
        type: ToastType.info,
      );
      return;
    }
    if (!mounted) return;

    // Show Success Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: Colors.white,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FlatIllustration(
              kind: FlatIllustrationKind.bookingSuccess,
              size: 120,
              dark: false, // the dialog is always white
            ),
            const SizedBox(height: 8),
            Text(
              phrase('Booking request saved'),
              style: TextStyle(
                fontFamily: 'Cinzel',
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              phrase(
                sent
                    ? 'Your request for {n} is pending. No payment has been taken.'
                    : 'You seem to be offline. Your request for {n} will be sent when you reconnect.',
                widget.doctorName,
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13.5,
                color: AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0B4632),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.of(context).pushAndRemoveUntil(
                    PageRouteBuilder(
                      pageBuilder: (_, _, _) => const MainNavigationShell(),
                    ),
                    (route) => false,
                  );
                },
                child: Text(
                  phrase('Go to Home'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.sessionFee + widget.serviceCharge - _discount;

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
            phrase('Confirm Booking'),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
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
                  color: AppColors.lightCardBg,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.lightCardBorder,
                    width: 1.0,
                  ),
                ),
                child: IconButton(
                  icon: const Icon(
                    Icons.access_time_rounded,
                    color: Color(0xFF0B4632),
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
        ),
        body: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Appointment Summary Card
              _buildAppointmentSummaryCard(),

              const SizedBox(height: 20),

              // 2. Payment Method Section Header
              Text(
                phrase('Payment Method'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),

              const SizedBox(height: 12),

              // Payment Options
              _buildBKashOption(),
              const SizedBox(height: 10),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 0,
                child: _buildNagadOption(),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                delay: AppMotion.staggerStep * 1,
                child: _buildCardOption(),
              ),

              const SizedBox(height: 20),

              // 3. Coupon Code Section
              _buildCouponSection(),

              const SizedBox(height: 20),

              // 4. Pricing Breakdown Card
              _buildPricingCard(total),

              const SizedBox(height: 16),

              // 5. Terms & Privacy Agreement Checkbox
              _buildTermsCheckbox(),

              const SizedBox(height: 20),

              // 6. Confirm & Pay Primary Action Button
              _buildConfirmAndPayButton(total),

              const SizedBox(height: 12),

              // Encrypted Footer Tag
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.lightTextMuted,
                      size: 13,
                    ),
                    SizedBox(width: 4),
                    Text(
                      phrase('No payment is taken in the app yet.'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppColors.lightTextMuted,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // 1. Appointment Summary Card
  Widget _buildAppointmentSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.lightCardBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: APPOINTMENT SUMMARY + Add to Calendar Button
          Row(
            children: [
              Expanded(
                child: Text(
                  phrase('APPOINTMENT SUMMARY'),
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: AppColors.lightTextMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  AppToast.show(
                    context,
                    title: phrase('Calendar Updated'),
                    message: phrase('Appointment added to your device calendar.'),
                    type: ToastType.success,
                  );
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.tintMint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_rounded,
                        color: Color(0xFF0B4632),
                        size: 13,
                      ),
                      SizedBox(width: 4),
                      Text(
                        phrase('Add to Calendar'),
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0B4632),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Doctor Row: Avatar + Name + Green Service Tag
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Color(0xFF1E3A2F),
                    image: DecorationImage(
                      image: AssetImage('assets/logo/logo_app.png'),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.doctorName,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tintMint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        widget.serviceName,
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF0B4632),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.lightCardBorder),
          const SizedBox(height: 14),

          // Details List
          _buildSummaryDetailRow(
            icon: Icons.calendar_today_outlined,
            text: widget.date,
          ),
          const SizedBox(height: 10),
          _buildSummaryDetailRow(
            icon: Icons.access_time_rounded,
            text: widget.time,
          ),
          const SizedBox(height: 10),
          _buildSummaryDetailRow(
            icon: Icons.location_on_outlined,
            text: widget.location,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryDetailRow({
    required IconData icon,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppColors.tintMint,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF0B4632), size: 16),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: Text(
              text,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
                height: 1.3,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Payment Method Options
  Widget _buildBKashOption() {
    final isSelected = _selectedPaymentMethod == 'bKash';

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPaymentMethod = 'bKash');
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.lightCardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0B4632)
                : AppColors.lightCardBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            // Active Radio Indicator
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0B4632)
                      : AppColors.lightCardBorderStrong,
                  width: 2.0,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF0B4632),
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            const Text(
              'bKash',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
            const Spacer(),
            // bKash Logo Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE91E63), Color(0xFFC2185B)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'bKash',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNagadOption() {
    final isSelected = _selectedPaymentMethod == 'Nagad';

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPaymentMethod = 'Nagad');
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.lightCardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0B4632)
                : AppColors.lightCardBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0B4632)
                      : AppColors.lightCardBorderStrong,
                  width: 2.0,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF0B4632),
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            const Text(
              'Nagad',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
            const Spacer(),
            // Nagad Logo Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE65100), Color(0xFFF57C00)],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Nagad',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardOption() {
    final isSelected = _selectedPaymentMethod == 'Card';

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPaymentMethod = 'Card');
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.lightCardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF0B4632)
                : AppColors.lightCardBorder,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0B4632)
                      : AppColors.lightCardBorderStrong,
                  width: 2.0,
                ),
              ),
              child: isSelected
                  ? Center(
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF0B4632),
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
              phrase('Credit / Debit Card'),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextPrimary,
              ),
            ),
            ),
            const SizedBox(width: 8),
            // VISA / Mastercard Badges
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A237E),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'VISA',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB4503F),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'MC',
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 3. Coupon Section
  Widget _buildCouponSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          phrase('Have a coupon code?'),
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: AppColors.lightTextPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.lightCardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.lightCardBorder,
                    width: 1.0,
                  ),
                ),
                child: TextField(
                  controller: _couponController,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14.5,
                    color: AppColors.lightTextPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: phrase('Enter coupon code'),
                    hintStyle: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      color: AppColors.lightTextMuted,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF0B4632),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _handleApplyCoupon,
                  borderRadius: BorderRadius.circular(14),
                  child: Center(
                    child: Text(
                      phrase('Apply'),
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // 4. Pricing Card
  Widget _buildPricingCard(int total) {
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
                '৳${widget.sessionFee}',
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

          Row(
            children: [
              Text(
                phrase('Service Charge'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  color: AppColors.lightTextMuted,
                ),
              ),
              const Spacer(),
              Text(
                '৳${widget.serviceCharge}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),

          if (_isCouponApplied) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  phrase('Discount'),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    color: Color(0xFF2ECC71),
                  ),
                ),
                const Spacer(),
                Text(
                  '-৳$_discount',
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2ECC71),
                  ),
                ),
              ],
            ),
          ],

          const SizedBox(height: 12),
          Container(height: 1, color: AppColors.lightCardBorder),
          const SizedBox(height: 12),

          Row(
            children: [
              Text(
                phrase('Total Amount'),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.lightTextPrimary,
                ),
              ),
              const Spacer(),
              Text(
                '৳$total',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0B4632),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // 5. Terms Checkbox
  Widget _buildTermsCheckbox() {
    return GestureDetector(
      onTap: () {
        setState(() {
          _agreedToTerms = !_agreedToTerms;
        });
      },
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              color: _agreedToTerms
                  ? const Color(0xFF0B4632)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: _agreedToTerms
                    ? const Color(0xFF0B4632)
                    : AppColors.lightTextMuted,
                width: 1.5,
              ),
            ),
            child: _agreedToTerms
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                : null,
          ),

          const SizedBox(width: 10),

          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12.5,
                  color: AppColors.lightTextSecondary,
                  height: 1.35,
                ),
                children: [
                  TextSpan(text: phrase('I agree to the ')),
                  TextSpan(
                    text: phrase('Terms of Service'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                  TextSpan(text: phrase(' and ')),
                  TextSpan(
                    text: phrase('Privacy Policy'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                  TextSpan(text: phrase('.')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 6. Confirm & Pay Primary Action Button
  Widget _buildConfirmAndPayButton(int total) {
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
          onTap: _handleConfirmAndPay,
          borderRadius: BorderRadius.circular(18),
          splashColor: Colors.white.withValues(alpha: 0.15),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_rounded, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                phrase('Confirm Booking ৳{n}', total),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  letterSpacing: 0.2,
                ),
              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
