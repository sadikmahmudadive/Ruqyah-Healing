import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../localization/app_localizations.dart';
import '../services/app_role.dart';
import '../services/symptom_journal.dart' show kPractitionerRoles;
import '../theme/app_theme.dart';
import '../widgets/animations/animations.dart';
import '../widgets/global_bottom_navbar.dart';
import 'tabs/bookings_tab.dart';
import 'tabs/home_tab.dart';
import 'tabs/learn_tab.dart';
import 'tabs/profile_tab.dart';
import 'practitioner/practitioner_shell.dart';
import 'tabs/services_tab.dart';
import '../widgets/app_background.dart';

/// The authenticated app's home: the practitioner tabs for practitioner
/// accounts, the patient tabs for everyone else (and for a practitioner who
/// chose to view the app as a patient).
class MainNavigationShell extends StatefulWidget {
  final NavigationTab initialTab;

  /// Where the role comes from; tests pass a fake.
  final RoleStream? roleStream;

  const MainNavigationShell({
    super.key,
    this.initialTab = NavigationTab.home,
    this.roleStream,
  });

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late final Stream<String> _role = (widget.roleStream ?? defaultRoleStream)();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String>(
      stream: _role,
      initialData: 'patient', // no flash of a spinner while the role loads
      builder: (context, snapshot) {
        final practitioner = kPractitionerRoles.contains(snapshot.data);
        return ValueListenableBuilder<bool>(
          valueListenable: viewAsPatient,
          builder: (context, asPatient, _) {
            if (!practitioner) return PatientShell(initialTab: widget.initialTab);
            if (!asPatient) return const PractitionerShell();
            return Column(
              children: [
                Material(
                  color: const Color(0xFF1F4D2E),
                  child: SafeArea(
                    bottom: false,
                    child: InkWell(
                      onTap: () => viewAsPatient.value = false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: Text(
                            context.tr('prac_back_to_practitioner'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(child: PatientShell(initialTab: widget.initialTab)),
              ],
            );
          },
        );
      },
    );
  }
}

/// The patient app's tabs.
///
/// Keeps every tab mounted (via [IndexedStack]) so scroll positions and
/// in-flight requests survive tab switches, but overlays an
/// [AnimatedSwitcher] so switches crossfade softly instead of
/// snapping.
class PatientShell extends StatefulWidget {
  final NavigationTab initialTab;

  const PatientShell({super.key, this.initialTab = NavigationTab.home});

  @override
  State<PatientShell> createState() => _PatientShellState();
}

class _PatientShellState extends State<PatientShell> {
  late NavigationTab _currentTab;

  final Map<NavigationTab, Widget> _tabPages = const {
    NavigationTab.home: HomeTab(),
    NavigationTab.services: ServicesTab(),
    NavigationTab.bookings: BookingsTab(),
    NavigationTab.learn: LearnTab(),
    NavigationTab.profile: ProfileTab(),
  };

  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
  }

  void _handleTabSelected(NavigationTab tab) {
    if (_currentTab != tab) {
      setState(() => _currentTab = tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasDarkHeader = _currentTab == NavigationTab.bookings ||
        _currentTab == NavigationTab.learn;

    final overlayStyle = hasDarkHeader
        ? context.darkHeaderOverlayStyle
        : context.systemOverlayStyle;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: AppScaffold(
        extendBody: true,
        body: AnimatedSwitcher(
          duration: AppMotion.base,
          switchInCurve: AppMotion.smooth,
          switchOutCurve: AppMotion.exit,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.015),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          layoutBuilder: (currentChild, previousChildren) {
            return Stack(
              alignment: Alignment.center,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            );
          },
          child: KeyedSubtree(
            key: ValueKey<NavigationTab>(_currentTab),
            child: _tabPages[_currentTab]!,
          ),
        ),
        bottomNavigationBar: GlobalBottomNavBar(
          currentTab: _currentTab,
          onTabSelected: _handleTabSelected,
        ),
      ),
    );
  }
}
