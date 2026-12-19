import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../localization/app_localizations.dart';
import '../localization/phrases.dart';
import '../services/practitioner_listing.dart';
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/empty_state.dart';
import '../widgets/illustrations/ruqyah_illustrations.dart';
import 'tabs/bookings_tab.dart';
import 'therapist_profile_screen.dart';
import '../widgets/app_background.dart';

class TherapistMarketplaceScreen extends StatefulWidget {
  final String initialCategory;

  /// Where real practitioners' approved listings come from; tests pass a fake.
  final ListingRepository? listings;

  /// The Doctors screen: every provider, filtered by kind, not specialty.
  final bool byProviderType;

  const TherapistMarketplaceScreen({
    super.key,
    this.initialCategory = 'Ruqyah',
    this.listings,
  }) : byProviderType = false;

  const TherapistMarketplaceScreen.doctors({super.key, this.listings})
    : initialCategory = 'All',
      byProviderType = true;

  @override
  State<TherapistMarketplaceScreen> createState() =>
      _TherapistMarketplaceScreenState();
}

class _TherapistMarketplaceScreenState
    extends State<TherapistMarketplaceScreen> {
  late String _selectedCategory;
  bool _verifiedOnly = true;
  String _viewMode = 'List';
  final TextEditingController _searchController = TextEditingController();

  List<String> get _categories =>
      widget.byProviderType ? const ['All', ...kProviderTypes] : kSpecialties;

  bool _inCategory(Therapist t) {
    if (!widget.byProviderType) return t.category == _selectedCategory;
    return _selectedCategory == 'All' ||
        (t.providerType ?? providerTypeFor(t.category)) == _selectedCategory;
  }

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    // Real listings join the samples; if they cannot load, the samples remain.
    try {
      _listingsSub = (widget.listings ?? const FirestoreListingRepository())
          .approved()
          .listen(
            (models) {
              if (mounted) {
                setState(() => _real = models.map(toMarketplace).toList());
              }
            },
            onError: (_) {},
          );
    } catch (_) {}
  }

  List<Therapist> _real = const [];
  StreamSubscription<dynamic>? _listingsSub;

  final List<Therapist> _allTherapists = const [
    Therapist(
      id: 'ther_1',
      name: 'Dr. Salma Rahman',
      title: 'Ruqyah Specialist',
      rating: 4.9,
      reviewsCount: 126,
      experience: '8+ yrs exp',
      distance: '1.2 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Today, 10:30 AM',
      price: 1200,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Ruqyah',
      latitude: 23.8103,
      longitude: 90.4125,
    ),
    Therapist(
      id: 'ther_2',
      name: 'Mufti Arif Hussain',
      title: 'Ruqyah & Islamic Counselor',
      rating: 4.8,
      reviewsCount: 98,
      experience: '6+ yrs exp',
      distance: '2.4 km away',
      languages: ['Bangla'],
      nextSlot: 'Tomorrow, 9:00 AM',
      price: 1000,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Ruqyah',
      latitude: 23.7937,
      longitude: 90.4066,
    ),
    Therapist(
      id: 'ther_3',
      name: 'Hafiz Imran Hasan',
      title: 'Ruqyah Specialist',
      rating: 4.7,
      reviewsCount: 74,
      experience: '5+ yrs exp',
      distance: '3.6 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'May 21, 11:00 AM',
      price: 900,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Ruqyah',
      latitude: 23.8223,
      longitude: 90.4276,
    ),
    Therapist(
      id: 'ther_4',
      name: 'Dr. Tariqul Islam',
      title: 'Certified Hijama Practitioner',
      rating: 4.9,
      reviewsCount: 142,
      experience: '9+ yrs exp',
      distance: '1.8 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Today, 3:00 PM',
      price: 1500,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Hijama',
      latitude: 23.8153,
      longitude: 90.4225,
    ),
    Therapist(
      id: 'ther_5',
      name: 'Dr. Amina Begum',
      title: 'Acupuncture & Meridian Specialist',
      rating: 4.8,
      reviewsCount: 85,
      experience: '7+ yrs exp',
      distance: '2.1 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Tomorrow, 2:00 PM',
      price: 1300,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Acupuncture',
      latitude: 23.8053,
      longitude: 90.4025,
    ),
    Therapist(
      id: 'ther_6',
      name: 'Ustadh Farhan Ahmed',
      title: 'Certified Acupressure Therapist',
      rating: 4.85,
      reviewsCount: 94,
      experience: '6+ yrs exp',
      distance: '1.5 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Today, 4:30 PM',
      price: 1100,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Acupressure',
      latitude: 23.8010,
      longitude: 90.4150,
    ),
    Therapist(
      id: 'ther_7',
      name: 'Dr. Tanveer Kabir',
      title: 'Ayurvedic Herbal Physician',
      rating: 4.9,
      reviewsCount: 118,
      experience: '10+ yrs exp',
      distance: '2.8 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Tomorrow, 11:00 AM',
      price: 1400,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Ayurvedic',
      providerType: 'doctor',
      latitude: 23.7850,
      longitude: 90.3990,
    ),
    Therapist(
      id: 'ther_8',
      name: 'Hakim Maulana Zaid',
      title: 'Unani Tibb & Botanical Specialist',
      rating: 4.92,
      reviewsCount: 156,
      experience: '12+ yrs exp',
      distance: '2.0 km away',
      languages: ['Bangla', 'Urdu', 'English'],
      nextSlot: 'Today, 5:00 PM',
      price: 1350,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Unani',
      latitude: 23.7990,
      longitude: 90.4110,
    ),
    Therapist(
      id: 'ther_9',
      name: 'Dr. Shafiul Alam',
      title: 'Pathology Diagnostics Consultant',
      rating: 4.88,
      reviewsCount: 110,
      experience: '11+ yrs exp',
      distance: '1.9 km away',
      languages: ['Bangla', 'English'],
      nextSlot: 'Tomorrow, 8:30 AM',
      price: 800,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Pathology',
      latitude: 23.8080,
      longitude: 90.4180,
    ),
    Therapist(
      id: 'ther_10',
      name: 'Dr. Maryam Siddiqua',
      title: 'Prophetic & Natural Medicine Consultant',
      rating: 4.95,
      reviewsCount: 168,
      experience: '13+ yrs exp',
      distance: '1.4 km away',
      languages: ['Bangla', 'English', 'Arabic'],
      nextSlot: 'Today, 2:30 PM',
      price: 1250,
      isVerified: true,
      avatarUrl: 'assets/logo/logo_app.png',
      category: 'Medicine',
      latitude: 23.8040,
      longitude: 90.4130,
    ),
  ];

  // Null until the map has been created; the screen can close before then.
  GoogleMapController? _mapController;

  @override
  void dispose() {
    _listingsSub?.cancel();
    _searchController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredTherapists = [..._real, ..._allTherapists].where((therapist) {
      final matchesCategory = _inCategory(therapist);
      final matchesVerified = !_verifiedOnly || therapist.isVerified;
      final query = _searchController.text.toLowerCase().trim();
      final matchesQuery =
          query.isEmpty ||
          therapist.name.toLowerCase().contains(query) ||
          therapist.title.toLowerCase().contains(query) ||
          phrase(therapist.title).toLowerCase().contains(query);
      return matchesCategory && matchesVerified && matchesQuery;
    }).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: AppScaffold(
        body: Column(
          children: [
            _buildTopHeader(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * 0,
                      child: _buildCategoryRow(),
                    ),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                      delay: AppMotion.staggerStep * 1,
                      child: _buildFilterControlsRow(),
                    ),
                    const SizedBox(height: 16),
                    if (filteredTherapists.isEmpty)
                      EmptyState(
                        kind: FlatIllustrationKind.emptySearch,
                        title: phrase('No specialists found'),
                        message: phrase('Try another category or loosen the filters.'),
                      )
                    else if (_viewMode == 'Map')
                      _buildMapView(filteredTherapists)
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20.0),
                        itemCount: filteredTherapists.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final therapist = filteredTherapists[index];
                          return _buildTherapistCard(therapist);
                        },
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

  Widget _buildMapView(List<Therapist> therapists) {
    return Container(
      height: 450,
      margin: const EdgeInsets.symmetric(horizontal: 20.0),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GoogleMap(
          initialCameraPosition: const CameraPosition(
            target: LatLng(23.8103, 90.4125), // Dhaka center
            zoom: 12.0,
          ),
          markers: therapists.map((t) {
            return Marker(
              markerId: MarkerId(t.id),
              position: LatLng(t.latitude, t.longitude),
              infoWindow: InfoWindow(
                title: t.name,
                snippet: '${phrase(t.title)} • ৳${t.price}',
              ),
            );
          }).toSet(),
          onMapCreated: (controller) {
            _mapController = controller;
          },
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 16,
        bottom: 24,
        left: 20,
        right: 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                margin: EdgeInsets.only(right: 14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    color: context.headerInk,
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
                      phrase(
                        widget.byProviderType
                            ? 'Find a Practitioner'
                            : 'Therapist Marketplace',
                      ),
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: context.headerInk,
                      ),
                    ),
                    SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          color: context.headerGold,
                          size: 14,
                        ),
                        SizedBox(width: 4),
                        Text(
                          phrase('Dhaka, Bangladesh'),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 13,
                            color: context.headerInkSoft,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 20),
          Container(
            height: 52,
            padding: EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: AppColors.lightTextMuted,
                  size: 22,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.5,
                      color: context.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: phrase('Search specialists, services...'),
                      hintStyle: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 14,
                        color: AppColors.lightTextMuted,
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: context.isDarkMode
                        ? Color(0xFF182E25)
                        : AppColors.tintMint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    color: context.isDarkMode
                        ? context.headerMint
                        : Color(0xFF0B4632),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryRow() {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: _categories.length,
        separatorBuilder: (context, index) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          final isSelected = cat == _selectedCategory;

          return InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _selectedCategory = cat;
              });
            },
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFF0B4632) : context.cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF0B4632)
                      : context.cardBorder,
                  width: 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF0B4632)
                              .withValues(alpha: 0.20),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : [],
              ),
              child: Text(
                kProviderTypes.contains(cat) ? context.tr(cat) : phrase(cat),
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? Colors.white : context.textPrimary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterControlsRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0),
      child: Row(
        children: [
          Flexible(
            child: Text(
              phrase('Verified Only'),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Transform.scale(
            scale: 0.8,
            child: Switch(
              value: _verifiedOnly,
              activeThumbColor: Colors.white,
              activeTrackColor: const Color(0xFF0B4632),
              inactiveThumbColor: Colors.white,
              inactiveTrackColor: context.isDarkMode
                  ? const Color(0xFF182E25)
                  : AppColors.lightCardBorder,
              onChanged: (val) {
                HapticFeedback.selectionClick();
                setState(() {
                  _verifiedOnly = val;
                });
              },
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: context.isDarkMode
                  ? const Color(0xFF182E25)
                  : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.isDarkMode
                    ? const Color(0xFF233F33)
                    : AppColors.lightCardBorder,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                _buildSegmentButton('List'),
                _buildSegmentButton('Map'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentButton(String mode) {
    final isSelected = _viewMode == mode;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() {
          _viewMode = mode;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (context.isDarkMode
                    ? const Color(0xFF182E25)
                    : AppColors.tintMint)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          phrase(mode),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 12.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? (context.isDarkMode
                      ? const Color(0xFF81C784)
                      : const Color(0xFF0B4632))
                : context.textSecondary,
          ),
        ),
      ),
    );
  }

  // The listings store these as English text, such as "8+ yrs exp".
  String _experience(Therapist t) =>
      phrase('{n}+ yrs exp', t.experience.split('+').first);

  String _distance(Therapist t) =>
      phrase('{n} km away', t.distance.split(' ').first);

  /// "Today, 10:30 AM" with the day and time in the app's language.
  String _slot(String slot) {
    final match = RegExp(r'^(.+), (\d+):(\d+) (AM|PM)$').firstMatch(slot);
    if (match == null) return slot;
    final formats = MaterialLocalizations.of(context);
    var day = match[1]!;
    final date = RegExp(r'^May (\d+)$').firstMatch(day);
    day = date == null
        ? phrase(day)
        : formats.formatShortMonthDay(DateTime(2024, 5, int.parse(date[1]!)));
    final time = TimeOfDay(
      hour: int.parse(match[2]!) % 12 + (match[4] == 'PM' ? 12 : 0),
      minute: int.parse(match[3]!),
    );
    return '$day, ${formats.formatTimeOfDay(time)}';
  }

  Widget _buildTherapistCard(Therapist therapist) {
    return Container(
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
                pageBuilder: (context, animation, secondaryAnimation) =>
                    TherapistProfileScreen(therapist: therapist),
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
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        width: 58,
                        height: 58,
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
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  therapist.name,
                                  style: TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (therapist.isVerified) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: context.isDarkMode
                                        ? const Color(0xFF382B14)
                                        : AppColors.tintSand,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_rounded,
                                        color: Color(0xFFD49E35),
                                        size: 12,
                                      ),
                                      SizedBox(width: 2),
                                      Text(
                                        phrase('Verified'),
                                        style: TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFFD49E35),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            phrase(therapist.title),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12.5,
                              color: context.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: Color(0xFFD49E35),
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${therapist.rating} ',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  phrase('({n} reviews) • ', therapist.reviewsCount),
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: context.textSecondary,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  _experience(therapist),
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 12,
                                    color: context.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(height: 1, color: context.cardBorder),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                color: context.textSecondary,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${_distance(therapist)} • ${therapist.languages.map(phrase).join(', ')}',
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 11.5,
                                    color: context.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text.rich(
                            TextSpan(
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 12,
                                color: context.textSecondary,
                              ),
                              children: [
                                TextSpan(text: phrase('Next: ')),
                                TextSpan(
                                  text: _slot(therapist.nextSlot),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: context.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '৳${therapist.price}',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: context.textPrimary,
                          ),
                        ),
                        Text(
                          phrase('per session'),
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11,
                            color: context.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
