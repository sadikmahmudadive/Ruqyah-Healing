import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// The page background: darker at the top, settling into one flat colour.
class AppBackground extends StatefulWidget {
  static const light = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF3D4B3F),
      Color(0xFF606F5E),
      Color(0xFF809178),
      Color(0xFF9AAD8F),
      Color(0xFFAFC2A0),
      Color(0xFFC0D3AF),
      Color(0xFFCDE0BA),
      Color(0xFFDDF1C7),
      Color(0xFFE8FCD1),
      Color(0xFFEBFFD4),
    ],
    stops: [0, .05, .1, .15, .2, .25, .3, .4, .55, 1],
  );

  static const dark = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF3E4E40),
      Color(0xFF364338),
      Color(0xFF2E392F),
      Color(0xFF273129),
      Color(0xFF232B24),
      Color(0xFF1C221C),
      Color(0xFF171B18),
      Color(0xFF151916),
      Color(0xFF151916),
    ],
    stops: [0, .05, .1, .15, .2, .3, .45, .65, 1],
  );

  /// For screens that are drawn light in both themes.
  final bool alwaysLight;
  final Widget child;

  const AppBackground({
    super.key,
    this.alwaysLight = false,
    required this.child,
  });

  /// How far the page scrolls before the dark band at the top is gone.
  static const fadeDistance = 160.0;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

/// How far the background of the screen on show has faded (0 to 1), and
/// whether it is the light one. Kept above the Navigator, so headers that are
/// built above their own [AppBackground] still follow it.
final ValueNotifier<(double, bool)> backgroundFade = ValueNotifier((0.0, true));

/// Puts [backgroundFade] where headers can listen to it. Use as (or inside)
/// `MaterialApp.builder`.
class BackgroundFadeScope extends InheritedNotifier<ValueNotifier<(double, bool)>> {
  BackgroundFadeScope({super.key, required super.child})
    : super(notifier: backgroundFade);

  static Widget wrap(BuildContext context, Widget? child) =>
      BackgroundFadeScope(child: child ?? const SizedBox.shrink());
}

class _AppBackgroundState extends State<AppBackground>
    with SingleTickerProviderStateMixin {
  // Glides toward where the scroll position says it should be, so a quick
  // flick (most noticeably back to the top) eases the band in and out.
  late final AnimationController _fade = AnimationController(vsync: this)
    ..addListener(_publish);
  double _target = 0;
  bool _light = true;

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      final t = Curves.easeInOut.transform(
        (n.metrics.pixels / AppBackground.fadeDistance).clamp(0.0, 1.0),
      );
      if (t != _target) {
        _target = t;
        _fade.animateTo(
          t,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      }
    }
    return false;
  }

  /// Hands this screen's fade to the headers, if this screen is the one on top.
  void _publish() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    final v = (_fade.value, _light);
    if (backgroundFade.value != v) backgroundFade.value = v;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _light = !context.isDarkMode || widget.alwaysLight;
    // Coming back to this screen (or a theme change): headers follow it again.
    ModalRoute.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _publish());
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final light = _light;
    final g = light ? AppBackground.light : AppBackground.dark;
    final flat = g.colors.last;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ValueListenableBuilder<double>(
        valueListenable: _fade,
        builder: (context, t, child) {
          final darkIcons = light && t > 0.5;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness:
                  darkIcons ? Brightness.dark : Brightness.light,
              statusBarBrightness:
                  darkIcons ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness:
                  light ? Brightness.dark : Brightness.light,
            ),
            child: DecoratedBox(
              key: const ValueKey('app_background'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: g.begin,
                  end: g.end,
                  stops: g.stops,
                  colors: [for (final c in g.colors) Color.lerp(c, flat, t)!],
                ),
              ),
              child: child,
            ),
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Colours for headers drawn straight on the background. Light over the dark
/// band; in light mode they turn dark as the band fades away on scroll.
extension BackgroundInk on BuildContext {
  double get _scrolledOnLight {
    final scope = dependOnInheritedWidgetOfExactType<BackgroundFadeScope>();
    if (scope == null) return 0;
    final (t, light) = scope.notifier!.value;
    return light ? t : 0;
  }

  Color get headerInk =>
      Color.lerp(Colors.white, AppColors.lightTextPrimary, _scrolledOnLight)!;
  Color get headerInkSoft => Color.lerp(
    Colors.white70,
    AppColors.lightTextSecondary,
    _scrolledOnLight,
  )!;
  Color get headerGold => Color.lerp(
    const Color(0xFFFFE3A3),
    const Color(0xFF7A5200),
    _scrolledOnLight,
  )!;
  Color get headerMint => Color.lerp(
    const Color(0xFFDCF5DD),
    AppColors.primaryGreen,
    _scrolledOnLight,
  )!;
}

/// A [Scaffold] over [AppBackground]; its app bar lets the background through.
class AppScaffold extends StatelessWidget {
  final PreferredSizeWidget? appBar;
  final Widget? body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBody;
  final bool? resizeToAvoidBottomInset;
  final bool alwaysLight;

  const AppScaffold({
    super.key,
    this.appBar,
    this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.extendBody = false,
    this.resizeToAvoidBottomInset,
    this.alwaysLight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppBackground(
      alwaysLight: alwaysLight,
      child: Theme(
        data: theme.copyWith(
          appBarTheme: theme.appBarTheme.copyWith(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            // Titles sit on the dark top of the background in both themes.
            foregroundColor: Colors.white,
            titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
              color: Colors.white,
            ),
            iconTheme: const IconThemeData(color: Colors.white),
          ),
        ),
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar == null
              ? null
              : PreferredSize(
                  preferredSize: appBar!.preferredSize,
                  child: Builder(
                    builder: (context) {
                      final ink = context.headerInk;
                      final t = Theme.of(context);
                      return Theme(
                        data: t.copyWith(
                          appBarTheme: t.appBarTheme.copyWith(
                            foregroundColor: ink,
                            titleTextStyle: t.appBarTheme.titleTextStyle
                                ?.copyWith(color: ink),
                            iconTheme: IconThemeData(color: ink),
                            actionsIconTheme: IconThemeData(color: ink),
                          ),
                        ),
                        child: appBar!,
                      );
                    },
                  ),
                ),
          body: body,
          bottomNavigationBar: bottomNavigationBar,
          floatingActionButton: floatingActionButton,
          extendBody: extendBody,
          resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        ),
      ),
    );
  }
}
