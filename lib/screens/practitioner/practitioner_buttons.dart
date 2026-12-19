import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// The solid green button of the practitioner screens. The theme's default
/// label colour is dark in dark mode, so both colours are set here, with a
/// lighter green that stands out from the dark page.
ButtonStyle practitionerFilledStyle(
  BuildContext context, {
  Size? minimumSize,
}) => FilledButton.styleFrom(
  backgroundColor: context.isDarkMode
      ? const Color(0xFF1A7F5A)
      : AppColors.primaryGreen,
  foregroundColor: Colors.white,
  minimumSize: minimumSize,
);

/// The secondary (outlined) button, readable on either page.
ButtonStyle practitionerOutlinedStyle(BuildContext context) =>
    OutlinedButton.styleFrom(foregroundColor: context.textPrimary);
