import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';

/// FocusPath signature green squircle logo (`↗`) adapted from `Frontend/style.css`.
class FocusPathBrandMark extends StatelessWidget {
  const FocusPathBrandMark({
    super.key,
    this.size = 40,
    this.showTitle = true,
  });

  final double size;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: FocusPathColors.primaryGreen,
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: const [
          BoxShadow(
            color: FocusPathColors.deepForestGreen,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.north_east_rounded,
        color: Colors.white,
        size: size * 0.58,
      ),
    );

    if (!showTitle) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'FocusPath',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: size <= 34 ? 17 : 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.5,
                  color: FocusPathColors.ink,
                ),
          ),
        ),
      ],
    );
  }
}
