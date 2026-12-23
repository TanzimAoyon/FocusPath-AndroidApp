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

  // Deep Forest-Slate Dark Mode Palette
  static const Color darkCanvas = Color(0xFF0F1A14);
  static const Color darkSoftCanvas = Color(0xFF132119);
  static const Color darkCardSurface = Color(0xFF17261E);
  static const Color darkSubtleSurface = Color(0xFF1E3227);
  static const Color darkBorder = Color(0xFF2A4235);
  static const Color darkSubtleBorder = Color(0xFF23382C);
  static const Color darkInk = Color(0xFFECF5EE);
  static const Color darkMutedInk = Color(0xFFA5BCAE);
  static const Color darkSubtleMuted = Color(0xFF839B8D);
  static const Color darkAccentGreen = Color(0xFF7AD088);
  static const Color darkPaleSage = Color(0xFF1E3829);
  static const Color darkSecondaryButtonBg = Color(0xFF213A2C);
  static const Color darkSecondaryButtonShadow = Color(0xFF13231A);
  static const Color darkHeroStart = Color(0xFF1A3124);
  static const Color darkHeroEnd = Color(0xFF213827);
  static const Color darkHeroBorder = Color(0xFF2E4D3B);
  static const Color darkQuoteBg = Color(0xFF2B2516);
  static const Color darkQuoteBorder = Color(0xFF4B3F21);
  static const Color darkQuoteTitle = Color(0xFFF5D882);
  static const Color darkQuoteBody = Color(0xFFE0CD96);
  static const Color darkStreakBg = Color(0xFF332813);
  static const Color darkStreakBorder = Color(0xFF5A451E);
  static const Color darkStreakFg = Color(0xFFF6C24C);
  static const Color darkXpBg = Color(0xFF1B3325);
  static const Color darkXpBorder = Color(0xFF2E523D);
  static const Color darkProgressTrack = Color(0xFF253B2E);
  static const Color darkCardShadow = Color(0x38050A07);
}

/// Adaptive theme-aware FocusPath color tokens resolved from `Theme.of(context)`.
class FocusPathAdaptiveColors {
  const FocusPathAdaptiveColors._(this.isDark);

  final bool isDark;

  Color get canvas =>
      isDark ? FocusPathColors.darkCanvas : FocusPathColors.creamBackground;
  Color get softCanvas => isDark
      ? FocusPathColors.darkSoftCanvas
      : FocusPathColors.softSageBackground;
  Color get card =>
      isDark ? FocusPathColors.darkCardSurface : FocusPathColors.cardSurface;
  Color get subtleSurface => isDark
      ? FocusPathColors.darkSubtleSurface
      : FocusPathColors.subtleSurface;
  Color get readonlySurface => isDark
      ? FocusPathColors.darkSubtleSurface
      : FocusPathColors.readonlySurface;
  Color get completedSurface =>
      isDark ? const Color(0xFF1A3024) : const Color(0xFFF5FAF1);
  Color get border =>
      isDark ? FocusPathColors.darkBorder : FocusPathColors.borderLine;
  Color get subtleBorder =>
      isDark ? FocusPathColors.darkSubtleBorder : FocusPathColors.subtleBorder;
  Color get ink => isDark ? FocusPathColors.darkInk : FocusPathColors.ink;
  Color get mutedInk =>
      isDark ? FocusPathColors.darkMutedInk : FocusPathColors.mutedInk;
  Color get subtleMuted =>
      isDark ? FocusPathColors.darkSubtleMuted : FocusPathColors.subtleMuted;
  Color get accentGreen =>
      isDark ? FocusPathColors.darkAccentGreen : FocusPathColors.webDeepGreen;
  Color get paleSage =>
      isDark ? FocusPathColors.darkPaleSage : FocusPathColors.paleSage;
  Color get secondaryButtonBg => isDark
      ? FocusPathColors.darkSecondaryButtonBg
      : FocusPathColors.secondaryButtonBg;
  Color get secondaryButtonShadow => isDark
      ? FocusPathColors.darkSecondaryButtonShadow
      : FocusPathColors.secondaryButtonShadow;
  Color get heroStart =>
      isDark ? FocusPathColors.darkHeroStart : FocusPathColors.heroGradientStart;
  Color get heroEnd =>
      isDark ? FocusPathColors.darkHeroEnd : FocusPathColors.heroGradientEnd;
  Color get heroBorder =>
      isDark ? FocusPathColors.darkHeroBorder : FocusPathColors.heroBorder;
  Color get heroSubtitle =>
      isDark ? FocusPathColors.darkMutedInk : FocusPathColors.heroSubtitle;
  Color get quoteBg =>
      isDark ? FocusPathColors.darkQuoteBg : FocusPathColors.quoteBackground;
  Color get quoteBorder =>
      isDark ? FocusPathColors.darkQuoteBorder : FocusPathColors.quoteBorder;
  Color get quoteTitle =>
      isDark ? FocusPathColors.darkQuoteTitle : FocusPathColors.quoteTitle;
  Color get quoteBody =>
      isDark ? FocusPathColors.darkQuoteBody : FocusPathColors.quoteBody;
  Color get streakBg =>
      isDark ? FocusPathColors.darkStreakBg : FocusPathColors.streakBackground;
  Color get streakBorder =>
      isDark ? FocusPathColors.darkStreakBorder : FocusPathColors.streakBorder;
  Color get streakFg =>
      isDark ? FocusPathColors.darkStreakFg : FocusPathColors.streakForeground;
  Color get xpBg =>
      isDark ? FocusPathColors.darkXpBg : FocusPathColors.xpBackground;
  Color get xpBorder =>
      isDark ? FocusPathColors.darkXpBorder : FocusPathColors.xpBorder;
  Color get xpFg =>
      isDark ? FocusPathColors.darkAccentGreen : FocusPathColors.xpForeground;
  Color get progressTrack => isDark
      ? FocusPathColors.darkProgressTrack
      : FocusPathColors.progressTrack;
  Color get cardShadow =>
      isDark ? FocusPathColors.darkCardShadow : FocusPathColors.cardShadow;
  Color get weekDotActiveBg => isDark
      ? FocusPathColors.darkPaleSage
      : FocusPathColors.weekDotActiveBg;
  Color get weekDotIdleBg =>
      isDark ? FocusPathColors.darkSubtleSurface : FocusPathColors.weekDotIdleBg;
  Color get weekDotIdleInk =>
      isDark ? FocusPathColors.darkSubtleMuted : FocusPathColors.weekDotIdleInk;
}

extension FocusPathColorsContext on BuildContext {
  FocusPathAdaptiveColors get fp =>
      FocusPathAdaptiveColors._(Theme.of(this).brightness == Brightness.dark);
}
