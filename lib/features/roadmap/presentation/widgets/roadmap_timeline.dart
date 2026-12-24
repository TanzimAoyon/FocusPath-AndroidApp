import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';
import '../../../state/domain/app_state_model.dart';
import '../../domain/roadmap_stage.dart';

/// Vertical 7-stage FocusPath learning path mirroring `.roadmap`, `.stage`,
/// `.node`, and `.stage-info` from `Frontend/style.css` using clean vector icons.
class RoadmapTimeline extends StatelessWidget {
  const RoadmapTimeline({
    super.key,
    required this.activeGoal,
    required this.completedStages,
    required this.onStageTap,
    this.maxStages,
  });

  final GoalSummary? activeGoal;
  final List<int> completedStages;
  final ValueChanged<RoadmapStage> onStageTap;
  final int? maxStages;

  @override
  Widget build(BuildContext context) {
    final stages = maxStages != null
        ? RoadmapStage.all.take(maxStages!).toList()
        : RoadmapStage.all;
    final nextSuggested = RoadmapStage.nextSuggestedIndex(
      activeGoal,
      completedStages,
    );

    return Column(
      children: [
        for (var i = 0; i < stages.length; i++)
          _RoadmapStageRow(
            stage: stages[i],
            isDone: completedStages.contains(stages[i].index),
            isUnlocked: RoadmapStage.isUnlocked(stages[i].index, activeGoal),
            isCurrent: nextSuggested == stages[i].index,
            showConnector: i < stages.length - 1,
            onTap: () => onStageTap(stages[i]),
          ),
      ],
    );
  }
}

class _RoadmapStageRow extends StatelessWidget {
  const _RoadmapStageRow({
    required this.stage,
    required this.isDone,
    required this.isUnlocked,
    required this.isCurrent,
    required this.showConnector,
    required this.onTap,
  });

  final RoadmapStage stage;
  final bool isDone;
  final bool isUnlocked;
  final bool isCurrent;
  final bool showConnector;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final Color nodeBg;
    final Color nodeLip;
    final Color nodeIconColor;

    if (isDone) {
      nodeBg = FocusPathColors.freshLeafGreen;
      nodeLip = FocusPathColors.leafShadowGreen;
      nodeIconColor = Colors.white;
    } else if (isCurrent && isUnlocked) {
      nodeBg = FocusPathColors.highlightAmber;
      nodeLip = FocusPathColors.highlightAmberShadow;
      nodeIconColor = FocusPathColors.highlightAmberInk;
    } else if (!isUnlocked) {
      nodeBg = const Color(0xFFF0F3EE);
      nodeLip = const Color(0xFFDCE3DA);
      nodeIconColor = const Color(0xFF9EAAA0);
    } else {
      nodeBg = const Color(0xFFEDF2EA);
      nodeLip = const Color(0xFFD7E1D3);
      nodeIconColor = FocusPathColors.webDeepGreen;
    }

    final IconData statusIcon;
    final String statusText;
    final Color statusColor;

    if (isDone) {
      statusIcon = Icons.check_circle_rounded;
      statusText = 'COMPLETED';
      statusColor = FocusPathColors.webDeepGreen;
    } else if (!isUnlocked) {
      statusIcon = Icons.lock_outline_rounded;
      statusText = 'LOCKED BY MILESTONE PROGRESS';
      statusColor = const Color(0xFF9BA69D);
    } else if (isCurrent) {
      statusIcon = Icons.play_arrow_rounded;
      statusText = 'NEXT SUGGESTED · ${stage.durationLabel.toUpperCase()}';
      statusColor = FocusPathColors.webDeepGreen;
    } else {
      statusIcon = Icons.radio_button_unchecked_rounded;
      statusText = 'AVAILABLE · ${stage.durationLabel.toUpperCase()}';
      statusColor = FocusPathColors.webDeepGreen;
    }

    return Padding(
      padding: EdgeInsets.only(bottom: showConnector ? 10 : 0),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 64,
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: onTap,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: nodeBg,
                            border: isCurrent && isUnlocked
                                ? Border.all(
                                    color: FocusPathColors.highlightAmberRing,
                                    width: 4,
                                  )
                                : null,
                            boxShadow: [
                              BoxShadow(
                                color: nodeLip,
                                offset: const Offset(0, 4),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            stage.icon,
                            size: 24,
                            color: nodeIconColor,
                          ),
                        ),
                        if (isDone)
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 21,
                              height: 21,
                              decoration: BoxDecoration(
                                color: FocusPathColors.webDeepGreen,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          )
                        else if (!isUnlocked)
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 21,
                              height: 21,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: FocusPathColors.borderLine,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.lock_rounded,
                                size: 11,
                                color: FocusPathColors.ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (showConnector)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            size: const Size(4, double.infinity),
                            painter: _DottedLinePainter(),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Material(
                color: isCurrent && isUnlocked
                    ? context.fp.paleSage
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: isCurrent && isUnlocked
                            ? const Color(0xFFD7EBD0)
                            : Colors.transparent,
                      ),
                    ),
                    child: Opacity(
                      opacity: isDone ? 0.82 : 1.0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            stage.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: FocusPathColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            stage.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12.5,
                              color: FocusPathColors.mutedInk,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(statusIcon, size: 13, color: statusColor),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  statusText,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10,
                                    letterSpacing: 0.7,
                                    fontWeight: FontWeight.w900,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = FocusPathColors.connectorDots
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    const dashGap = 9.0;
    double y = 2;
    while (y < size.height - 2) {
      canvas.drawCircle(Offset(size.width / 2, y), 2, paint);
      y += dashGap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
