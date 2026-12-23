import 'package:material_ui/material_ui.dart';

/// FocusPath design system palette matching `Frontend/style.css` CSS variables
/// and `focuspath_flutter_migration_spec.md` design tokens.
class FocusPathColors {
  const FocusPathColors._();

  // Brand Greens (style.css: --green #58b368, --deep #277b4b, --pale #e9f7e9)
  static const Color primaryGreen = Color(0xFF2E7D32);
  static const Color deepForestGreen = Color(0xFF1B5E20);
  static const Color webDeepGreen = Color(0xFF277B4B);
  static const Color freshLeafGreen = Color(0xFF58B368);
  static const Color leafShadowGreen = Color(0xFF378B4B);
  static const Color softMint = Color(0xFFE8F5E9);
  static const Color paleSage = Color(0xFFE9F7E9);
  static const Color secondaryButtonBg = Color(0xFFEDF7E9);
  static const Color secondaryButtonShadow = Color(0xFFD6E8CF);
  static const Color heroGradientStart = Color(0xFFE6F7DF);
  static const Color heroGradientEnd = Color(0xFFF5F9E7);
  static const Color heroBorder = Color(0xFFD8EBD1);

  // Warm Cream & Sage Surfaces (style.css: --cream #fbfcf7, --line #dce8db)
  static const Color creamBackground = Color(0xFFFBFCF7);
  static const Color softSageBackground = Color(0xFFF6F9F4);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color subtleSurface = Color(0xFFF3F8EE);
  static const Color horizonSurface = Color(0xFFFBFDF8);
  static const Color readonlySurface = Color(0xFFF9FCF7);
  static const Color emptySurface = Color(0xFFF7FAF4);
  static const Color borderLine = Color(0xFFDCE8DB);
  static const Color subtleBorder = Color(0xFFE2EAE0);
  static const Color dashedBorder = Color(0xFFCBDCC7);
  static const Color milestoneBorder = Color(0xFFD8E7D4);
  static const Color logAccent = Color(0xFFB7DCB0);
  static const Color progressTrack = Color(0xFFEDF2E9);
  static const Color connectorDots = Color(0xFFCDDFC9);

  // Typography Ink (style.css: --ink #20372d, --muted #738178)
  static const Color ink = Color(0xFF20372D);
  static const Color mutedInk = Color(0xFF66776B);
  static const Color subtleMuted = Color(0xFF738178);
  static const Color heroSubtitle = Color(0xFF5E7464);

  // Focus Shield Dark Canvas
  static const Color focusShieldCanvas = Color(0xFF1E3524);
  static const Color focusShieldSurface = Color(0xFF26422E);
  static const Color focusShieldOnCanvas = Color(0xFFFFFFFF);
  static const Color focusShieldMuted = Color(0xFFD4E3D6);

  // Gamification, Roadmap & Quote Highlights
  static const Color streakBackground = Color(0xFFFFF4D8);
  static const Color streakBorder = Color(0xFFF7E5AD);
  static const Color streakForeground = Color(0xFFF57F17);
  static const Color highlightAmber = Color(0xFFF5C95C);
  static const Color highlightAmberShadow = Color(0xFFD7A93E);
  static const Color highlightAmberInk = Color(0xFF5C4610);
  static const Color highlightAmberRing = Color(0xFFFFF4CC);

  static const Color quoteBackground = Color(0xFFFFF7DE);
  static const Color quoteBorder = Color(0xFFF2E5B7);
  static const Color quoteTitle = Color(0xFF51451F);
  static const Color quoteBody = Color(0xFF6B5C2E);

  static const Color xpBackground = Color(0xFFE8F5E9);
  static const Color xpBorder = Color(0xFFCFE4C8);
  static const Color xpForeground = Color(0xFF2E7D32);

  static const Color weekDotActiveBg = Color(0xFFDFF3D8);
  static const Color weekDotIdleBg = Color(0xFFEFF3EC);
  static const Color weekDotIdleInk = Color(0xFFA0ADA0);

  // Priority Tags
  static const Color priorityHighBg = Color(0xFFFFEBEE);
  static const Color priorityHighFg = Color(0xFFC62828);
  static const Color priorityMediumBg = Color(0xFFFFF3E0);
  static const Color priorityMediumFg = Color(0xFFEF6C00);
  static const Color priorityLowBg = Color(0xFFE8F5E9);
  static const Color priorityLowFg = Color(0xFF2E7D32);

  // Shared Goal Badge
  static const Color sharedGoalBg = Color(0xFFE0F2F1);
  static const Color sharedGoalFg = Color(0xFF00695C);

  // Semantic Feedback
  static const Color errorCoral = Color(0xFFC62828);
  static const Color errorSurface = Color(0xFFFFEBEE);

  // Card Soft Shadow (style.css: 0 12px 30px #28432a0d)
  static const Color cardShadow = Color(0x0D28432A);
}
