import 'package:flutter/material.dart';
import '../theme/astralith_colors.dart';
import '../utils/haptics.dart';
import 'astralith_icon.dart';

/// Smooth physically-sliding Segmented Control (v1.6.0).
/// Used for Send/Request, All/My accounts, Weekly/Monthly/Yearly, Sign In/Sign Up,
/// Language & Currency toggles so switching is buttery smooth.
class SmoothSegmentedControl extends StatelessWidget {
  const SmoothSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    this.icons,
    this.awesomeIcons,
    this.leadingBuilder,
    this.isLightSurface = false,
    this.height = 44,
    this.padding = 4,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;
  final List<AwesomeIcon>? awesomeIcons;
  final Widget Function(int index, bool selected, Color foregroundColor)?
      leadingBuilder;
  final bool isLightSurface;
  final double height;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final count = labels.length;
    final clampedIndex = selectedIndex.clamp(0, count - 1);
    final p = AstralithPalette.of(context);
    final useLight = isLightSurface || !p.isDark;

    final trackColor = useLight
        ? (isLightSurface ? AstralithColors.softGrayPill : p.pillBg)
        : const Color(0xFF18181C);
    final thumbColor = AstralithColors.pureWhite;
    final selectedTextColor = const Color(0xFF111114);
    final unselectedTextColor = useLight
        ? p.inkSecondary
        : AstralithColors.mutedDarkText;

    return Container(
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(height / 2),
        border: useLight
            ? Border.all(color: Colors.black.withOpacity(0.05))
            : Border.all(color: Colors.white.withOpacity(0.09)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / count;
          return Stack(
            children: [
              // Physically sliding pill thumb
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: clampedIndex * itemWidth,
                top: 0,
                bottom: 0,
                width: itemWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: thumbColor,
                    borderRadius: BorderRadius.circular((height - padding * 2) / 2),
                    boxShadow: isLightSurface
                        ? const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
              Row(
                children: List.generate(count, (i) {
                  final selected = i == clampedIndex;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i != clampedIndex) {
                          AstralithHaptics.light();
                          onChanged(i);
                        }
                      },
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (leadingBuilder != null) ...[
                                  leadingBuilder!(
                                    i,
                                    selected,
                                    selected
                                        ? selectedTextColor
                                        : unselectedTextColor,
                                  ),
                                  const SizedBox(width: 6),
                                ] else if (awesomeIcons != null &&
                                    i < awesomeIcons!.length) ...[
                                  AstralithIcon(
                                    awesomeIcons![i],
                                    size: 14.5,
                                    color: selected
                                        ? selectedTextColor
                                        : unselectedTextColor,
                                  ),
                                  const SizedBox(width: 5),
                                ] else if (icons != null &&
                                    i < icons!.length) ...[
                                  Icon(
                                    icons![i],
                                    size: 14.5,
                                    color: selected
                                        ? selectedTextColor
                                        : unselectedTextColor,
                                  ),
                                  const SizedBox(width: 5),
                                ],
                                AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutCubic,
                                  style: TextStyle(
                                    color: selected
                                        ? selectedTextColor
                                        : unselectedTextColor,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  child: Text(
                                    labels[i],
                                    maxLines: 1,
                                    softWrap: false,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          );
        },
      ),
    );
  }
}
