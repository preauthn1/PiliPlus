import 'package:PiliPlus/common/widgets/tv_tab_picker.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:flutter/material.dart';

/// The active channel doubles as the switcher; the remote crosses one stop.
class TvChannelPicker extends StatelessWidget {
  const TvChannelPicker({
    super.key,
    required this.tabs,
    required this.controller,
    this.onReselect,
  });

  final List<HomeTabType> tabs;
  final TabController controller;
  final VoidCallback? onReselect;

  @override
  Widget build(BuildContext context) => TvTabPicker(
    labels: [for (final tab in tabs) tab.label],
    controller: controller,
    tooltip: '切换频道',
    onTap: (_) {
      if (!controller.indexIsChanging) onReselect?.call();
    },
  );
}
