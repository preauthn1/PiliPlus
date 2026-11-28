import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart';

/// Gives the selected option initial focus even if it is below the fold.
Future<T?> showTvMenu<T>(
  BuildContext context,
  List<PopupMenuEntry<T>> entries,
  T? selected,
) async {
  final items = entries.whereType<PopupMenuItem<T>>().where(
    (item) => item.enabled,
  );
  final initial =
      items.where((item) => item.represents(selected)).firstOrNull ??
      items.firstOrNull;
  final picked = await showDialog<PopupMenuItem<T>>(
    context: context,
    requestFocus: true,
    builder: (context) => SimpleDialog(
      children: [
        for (final entry in entries)
          if (entry is PopupMenuItem<T>)
            ListTile(
              autofocus: identical(entry, initial),
              enabled: entry.enabled,
              selected: selected != null && entry.represents(selected),
              title: entry.child,
              onTap: () => Navigator.pop(context, entry),
            )
          else
            entry,
      ],
    ),
  );
  picked?.onTap?.call();
  return picked?.value;
}

class TvPopupMenuButton<T> extends PopupMenuButton<T> {
  const TvPopupMenuButton({
    super.key,
    required super.itemBuilder,
    super.initialValue,
    super.onSelected,
    super.tooltip,
    super.padding,
    super.icon,
    super.position,
    super.borderRadius,
    super.color,
    super.iconSize,
    super.iconColor,
    super.child,
    super.requestFocus,
  });

  @override
  PopupMenuButtonState<T> createState() => _TvPopupMenuButtonState<T>();
}

class _TvPopupMenuButtonState<T> extends PopupMenuButtonState<T> {
  @override
  Future<void> showButtonMenu() async {
    if (!TvNavigation.enabledOf(context)) {
      super.showButtonMenu();
      return;
    }
    final items = widget.itemBuilder(context);
    if (items.isEmpty) return;
    final result = await showTvMenu(context, items, widget.initialValue);
    if (mounted && result != null) widget.onSelected?.call(result);
  }
}
