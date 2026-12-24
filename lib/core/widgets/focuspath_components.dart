import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';

enum FocusPathButtonVariant { primary, secondary, ghost }

/// Tactile FocusPath button mirroring `.btn`, `.btn.secondary`, and `.btn.ghost`
/// from `Frontend/style.css` with subtle bottom-edge depth and crisp typography.
class FocusPathButton extends StatelessWidget {
  const FocusPathButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = FocusPathButtonVariant.primary,
    this.isLoading = false,
    this.compact = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final FocusPathButtonVariant variant;
  final bool isLoading;
  final bool compact;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final disabled = onPressed == null || isLoading;
    final fp = context.fp;

    final Color bg;
    final Color fg;
    final Color? lipColor;
    final BorderSide? borderSide;

    switch (variant) {
      case FocusPathButtonVariant.primary:
        bg = disabled
            ? FocusPathColors.freshLeafGreen.withValues(alpha: 0.48)
            : FocusPathColors.freshLeafGreen;
        fg = Colors.white;
        lipColor = disabled
            ? FocusPathColors.leafShadowGreen.withValues(alpha: 0.35)
            : FocusPathColors.leafShadowGreen;
        borderSide = null;
      case FocusPathButtonVariant.secondary:
        bg = fp.secondaryButtonBg;
        fg = fp.accentGreen;
        lipColor = fp.secondaryButtonShadow;
        borderSide = null;
      case FocusPathButtonVariant.ghost:
        bg = fp.card;
        fg = fp.accentGreen;
        lipColor = null;
        borderSide = BorderSide(color: fp.border);
    }

    final horizontalPad = compact ? 13.0 : 18.0;
    final verticalPad = compact ? 9.0 : 12.0;

    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading) ...[
          SizedBox(
            width: 15,
            height: 15,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: fg,
            ),
          ),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          Icon(icon, size: compact ? 15 : 17, color: fg),
          const SizedBox(width: 7),
        ],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: disabled && variant != FocusPathButtonVariant.primary
                      ? fg.withValues(alpha: 0.5)
                      : fg,
                  fontSize: compact ? 12.5 : 14,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(13),
        border: borderSide != null ? Border.fromBorderSide(borderSide) : null,
        boxShadow: lipColor != null
            ? [
                BoxShadow(
                  color: lipColor,
                  offset: Offset(0, compact ? 2.5 : 3.5),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: disabled ? null : onPressed,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPad,
              vertical: verticalPad,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Mirrors `.card` from `Frontend/style.css` (`#fff`, `1px solid #dce8db`,
/// `border-radius: 20px`, `box-shadow: 0 12px 30px #28432a0d`).
class FocusPathCard extends StatelessWidget {
  const FocusPathCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? fp.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? fp.border),
        boxShadow: [
          BoxShadow(
            color: fp.cardShadow,
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Mirrors `.hero` from `Frontend/style.css` (`linear-gradient(120deg,#e6f7df,#f5f9e7)`,
/// `border: 1px solid #d8ebd1`, `border-radius: 24px`) using a clean vector emblem badge.
class FocusPathHeroBanner extends StatelessWidget {
  const FocusPathHeroBanner({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.icon,
    this.actions,
  });

  final String eyebrow;
  final String title;
  final String description;
  final IconData icon;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            fp.heroStart,
            fp.heroEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: fp.heroBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      eyebrow.toUpperCase(),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 11,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w900,
                        color: fp.accentGreen,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                        color: fp.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: fp.isDark
                      ? FocusPathColors.darkSubtleSurface
                      : Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: fp.heroBorder),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  color: fp.accentGreen,
                  size: 25,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: fp.heroSubtitle,
              height: 1.5,
              fontSize: 13.5,
            ),
          ),
          if (actions != null) ...[
            const SizedBox(height: 16),
            actions!,
          ],
        ],
      ),
    );
  }
}

/// Mirrors `.progressbar` from `Frontend/style.css` (`height: 10px`, `#edf2e9` track, `#58b368` fill).
class FocusPathProgressBar extends StatelessWidget {
  const FocusPathProgressBar({
    super.key,
    required this.value,
    this.height = 10,
    this.fillColor = FocusPathColors.freshLeafGreen,
  });

  /// Normalized value from `0.0` to `1.0`.
  final double value;
  final double height;
  final Color fillColor;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0);
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Container(
          height: height,
          width: double.infinity,
          color: context.fp.progressTrack,
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clamped),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) {
              return FractionallySizedBox(
                widthFactor: animatedValue,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: fillColor,
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Mirrors `.quote` from `Frontend/style.css` (`#fff7de` background, `#f2e5b7` border).
class FocusPathQuoteCard extends StatelessWidget {
  const FocusPathQuoteCard({
    super.key,
    required this.title,
    required this.body,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fp.quoteBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fp.quoteBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: fp.isDark
                  ? const Color(0xFF3E341A)
                  : FocusPathColors.highlightAmberRing,
              borderRadius: BorderRadius.circular(11),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.format_quote_rounded,
              color: fp.quoteTitle,
              size: 19,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: fp.quoteTitle,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fp.quoteBody,
                    height: 1.5,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mirrors `.goal-status` and `.category-pill` badges.
class FocusPathBadge extends StatelessWidget {
  const FocusPathBadge({
    super.key,
    required this.label,
    this.icon,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final IconData? icon;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    final bg = backgroundColor ?? fp.paleSage;
    final fg = foregroundColor ?? fp.accentGreen;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                    letterSpacing: 0.2,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Priority tag (`HIGH`, `MEDIUM`, `LOW`) matching FocusPath's semantic palette.
class FocusPathPriorityBadge extends StatelessWidget {
  const FocusPathPriorityBadge({super.key, required this.priority});

  final String priority;

  @override
  Widget build(BuildContext context) {
    final normalized = priority.toLowerCase();
    final isDark = context.fp.isDark;
    final (bg, fg) = switch (normalized) {
      'high' => (
          isDark ? const Color(0xFF3E1F22) : FocusPathColors.priorityHighBg,
          isDark ? const Color(0xFFF48C8C) : FocusPathColors.priorityHighFg,
        ),
      'low' => (
          isDark ? const Color(0xFF1A3525) : FocusPathColors.priorityLowBg,
          isDark ? const Color(0xFF7AD088) : FocusPathColors.priorityLowFg,
        ),
      _ => (
          isDark ? const Color(0xFF3A2B16) : FocusPathColors.priorityMediumBg,
          isDark ? const Color(0xFFF5BA62) : FocusPathColors.priorityMediumFg,
        ),
    };

    return FocusPathBadge(
      label: normalized.toUpperCase(),
      backgroundColor: bg,
      foregroundColor: fg,
    );
  }
}

/// Mirrors `.empty-state` from `Frontend/style.css` (`#f7faf4`, subtle border, calm messaging).
class FocusPathEmptyState extends StatelessWidget {
  const FocusPathEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
      decoration: BoxDecoration(
        color: fp.subtleSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: fp.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: fp.paleSage,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 26, color: fp.accentGreen),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: fp.ink,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: fp.mutedInk,
              height: 1.5,
              fontSize: 13,
            ),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}
