import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/focuspath_colors.dart';
import 'focus_mascot_widget.dart';
import 'focuspath_components.dart';

/// Displays a snappy, Duolingo-style session celebration dialog where
/// FocusPath's chibi dragonfly mascot pops in and performs a random
/// encouraging gesture after a natural Focus Timer `00:00` completion or
/// Practice session completion.
///
/// Zero heavy bitmaps, zero `BackdropFilter` blur, clean dark/light contrast,
/// and automatic disposal of animations on dismiss.
Future<void> showMascotCelebrationOverlay(
  BuildContext context, {
  required String sessionLabel,
  required int xpEarned,
  String? taskTitle,
  MascotGesture? forcedGesture,
  math.Random? random,
}) async {
  final gesture = forcedGesture ?? MascotGesture.pickRandom(random);
  final line = gesture.pickLine(random);

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      final fp = dialogContext.fp;
      final theme = Theme.of(dialogContext);

      return Dialog(
        backgroundColor: fp.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: fp.border),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FocusPathBadge(
                label: sessionLabel.toUpperCase(),
                icon: Icons.auto_awesome_rounded,
              ),
              const SizedBox(height: 12),
              FocusMascotWidget(
                size: 112,
                gesture: gesture,
              ),
              const SizedBox(height: 10),
              Text(
                gesture.headline,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (taskTitle != null && taskTitle.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  taskTitle.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: fp.accentGreen,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                line,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
              ),
              if (xpEarned > 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: fp.xpBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: fp.xpBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 17,
                        color: fp.xpFg,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '+$xpEarned XP earned',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: fp.xpFg,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 18),
              FocusPathButton(
                label: 'Keep going',
                icon: Icons.arrow_forward_rounded,
                expand: true,
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}
