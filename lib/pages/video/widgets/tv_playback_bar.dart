import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The transport and overflow stay reachable even in a narrow details pane.
class TvPlaybackBar extends StatelessWidget {
  const TvPlaybackBar({
    super.key,
    required this.play,
    this.status,
    this.episodes,
    required this.fullscreen,
    required this.more,
  });

  final Widget play, fullscreen;
  final Widget? status, episodes;
  final PopupMenuItemBuilder<void> more;

  @override
  Widget build(BuildContext context) => FocusScope(
    onKeyEvent: (scope, event) {
      if (event is! KeyDownEvent ||
          (event.logicalKey != LogicalKeyboardKey.arrowLeft &&
              event.logicalKey != LogicalKeyboardKey.arrowRight)) {
        return KeyEventResult.ignored;
      }
      final nodes = scope.traversalDescendants
          .where((node) => tvFocusBox(node) != null)
          .toList();
      if (nodes.isEmpty) return KeyEventResult.ignored;
      final current = FocusManager.instance.primaryFocus;
      final index = current == null ? -1 : nodes.indexOf(current);
      final delta = event.logicalKey == LogicalKeyboardKey.arrowRight ? 1 : -1;
      final nextIndex = index < 0
          ? (delta > 0 ? 0 : nodes.length - 1)
          : index + delta;
      if (nextIndex < 0 || nextIndex >= nodes.length) {
        return KeyEventResult.ignored;
      }
      nodes[nextIndex].requestFocus();
      return KeyEventResult.handled;
    },
    child: FocusTraversalGroup(
      policy: ReadingOrderTraversalPolicy(),
      child: Row(
        children: [
          play,
          Expanded(child: status ?? const SizedBox.shrink()),
          ?episodes,
          fullscreen,
          TvPopupMenuButton<void>(
            tooltip: '更多播放选项',
            iconColor: Colors.white,
            icon: const Icon(Icons.more_horiz),
            itemBuilder: more,
          ),
        ],
      ),
    ),
  );
}
