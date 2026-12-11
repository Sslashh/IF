import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/categories.dart';

class CategoryBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const CategoryBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  State<CategoryBar> createState() => _CategoryBarState();
}

class _CategoryBarState extends State<CategoryBar> {
  final ScrollController _scrollController = ScrollController();
  final List<GlobalKey> _pillKeys =
      List.generate(kFeedCategories.length, (_) => GlobalKey());

  @override
  void didUpdateWidget(covariant CategoryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _scrollToSelected(widget.selectedIndex);
    }
  }

  void _scrollToSelected(int index) {
    final ctx = _pillKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: 0.35,
      );
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: kFeedCategories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 7),
        itemBuilder: (context, index) {
          final cat = kFeedCategories[index];
          final isSelected = index == widget.selectedIndex;

          return GestureDetector(
            key: _pillKeys[index],
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onSelected(index);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: isSelected ? 12 : 10,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppPalette.electricIndigo
                    : AppPalette.onyxSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? AppPalette.tropicalMint.withValues(alpha: 0.7)
                      : Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppPalette.electricIndigo.withValues(alpha: 0.38),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : const [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    cat.icon,
                    size: 13.5,
                    color: isSelected
                        ? AppPalette.tropicalMint
                        : AppPalette.tropicalMint.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    cat.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected
                          ? Colors.white
                          : const Color(0xFFD0D0E2),
                      letterSpacing: 0.15,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
