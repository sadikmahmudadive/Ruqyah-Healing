import 'package:flutter/material.dart';

import '../../theme/app_gradients.dart';
import '../../theme/app_theme.dart';
import '../../widgets/islamic_pattern.dart';

/// The green patterned header of the main app's tabs, with an optional block
/// under the title (stats, a search field).
class PractitionerHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Widget? leading;
  final Widget? child;

  const PractitionerHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.leading,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 14,
        20,
        20,
      ),
      foregroundDecoration: IslamicPatternDecoration(),
      decoration: const BoxDecoration(
        gradient: AppGradients.greenHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                        color: Color(0xFF81C784),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (child != null) ...[const SizedBox(height: 18), child!],
        ],
      ),
    );
  }
}

/// A tab: the header stays put and [children] scroll under it, clear of the
/// floating bar.
class PractitionerPage extends StatelessWidget {
  final Widget header;
  final List<Widget> children;

  const PractitionerPage({
    super.key,
    required this.header,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      body: Column(
        children: [
          header,
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeading extends StatelessWidget {
  final String text;
  const SectionHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: 'PlusJakartaSans',
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: context.textPrimary,
      ),
    ),
  );
}

/// A person's initial in a tinted circle.
class PersonAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool onHeader;

  const PersonAvatar(
    this.name, {
    super.key,
    this.size = 46,
    this.onHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final accent = onHeader
        ? Colors.white
        : context.isDarkMode
        ? const Color(0xFF81C784)
        : AppColors.primaryGreen;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.14),
        ),
        child: Text(
          trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ),
    );
  }
}

/// Rounded, filled text fields for the practitioner forms.
ThemeData practitionerFormTheme(BuildContext context) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  final line = context.textSecondary.withValues(alpha: 0.22);
  final accent = context.isDarkMode
      ? const Color(0xFF81C784)
      : AppColors.primaryGreen;
  return Theme.of(context).copyWith(
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: context.cardBg,
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(accent, 1.6),
      labelStyle: TextStyle(color: context.textSecondary),
      floatingLabelStyle: TextStyle(color: accent),
    ),
  );
}
