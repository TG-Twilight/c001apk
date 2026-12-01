import 'package:flutter/material.dart';

/// Single-select connected button group (M3 Expressive), replacing the
/// baseline segmented button: 2dp gaps, round outer ends, small inner corners,
/// and the selected button morphs into a full pill.
class ExpressiveButtonGroup<T> extends StatelessWidget {
  const ExpressiveButtonGroup({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.height = 36,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final unselected = colors.surfaceContainerHighest == colors.surface
        ? Color.alphaBlend(
            colors.onSurface.withValues(alpha: .1), colors.surface)
        : colors.surfaceContainerHighest;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final outer = Radius.circular(height / 2);
    const inner = Radius.circular(8);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Builder(builder: (context) {
            final (value, label) = options[i];
            final isSelected = value == selected;
            final shape = RoundedRectangleBorder(
              borderRadius: isSelected
                  ? BorderRadius.all(outer)
                  : BorderRadius.horizontal(
                      left: i == 0 ? outer : inner,
                      right: i == options.length - 1 ? outer : inner,
                    ),
            );
            return Semantics(
              selected: isSelected,
              button: true,
              inMutuallyExclusiveGroup: true,
              child: Material(
                color: isSelected ? colors.primary : unselected,
                shape: shape,
                animationDuration: duration,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: shape,
                  onTap: () {
                    if (!isSelected) onSelected(value);
                  },
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: height, minWidth: 48),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: isSelected
                                ? colors.onPrimary
                                : colors.onSurfaceVariant,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}
