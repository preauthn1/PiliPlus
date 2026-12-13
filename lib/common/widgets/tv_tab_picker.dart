import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:flutter/material.dart';

/// One focus stop for a tab strip. The TabController remains the source of truth.
class TvTabPicker extends StatelessWidget {
  const TvTabPicker({
    super.key,
    required this.labels,
    required this.controller,
    required this.tooltip,
    this.onTap,
  });

  final List<String> labels;
  final TabController controller;
  final String tooltip;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => TvPopupMenuButton<int>(
        tooltip: tooltip,
        initialValue: controller.index,
        onSelected: (index) {
          controller.animateTo(index);
          onTap?.call(index);
        },
        itemBuilder: (_) => [
          for (final (index, label) in labels.indexed)
            PopupMenuItem(value: index, child: Text(label)),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  labels[controller.index],
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.expand_more),
            ],
          ),
        ),
      ),
    ),
  );
}
