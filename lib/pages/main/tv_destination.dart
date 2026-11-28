import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/widgets.dart';

/// Kept-alive pages in a PageView can still have attached focus nodes.
class TvDestination extends StatefulWidget {
  const TvDestination({
    super.key,
    required this.selected,
    required this.afterSwitch,
    required this.child,
  });
  final bool selected, afterSwitch;
  final Widget child;

  @override
  State<TvDestination> createState() => _TvDestinationState();
}

class _TvDestinationState extends State<TvDestination> {
  final group = FocusNode(canRequestFocus: false);
  int generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.selected && widget.afterSwitch) _transfer();
  }

  @override
  void didUpdateWidget(TvDestination oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected == oldWidget.selected) return;
    ++generation;
    if (widget.selected) _transfer();
  }

  void _transfer() {
    final ticket = ++generation;
    final origin = FocusManager.instance.primaryFocus;
    void transfer(int remaining) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            generation != ticket ||
            ModalRoute.isCurrentOf(context) == false) {
          return;
        }
        final focus = FocusManager.instance.primaryFocus;
        if (focus != origin && tvFocusBox(focus) != null) return;
        for (final node in group.traversalDescendants) {
          if (tvFocusBox(node) == null) continue;
          node.requestFocus();
          Scrollable.ensureVisible(
            node.context!,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          );
          return;
        }
        if (remaining > 1) transfer(remaining - 1);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }

    transfer(24);
  }

  @override
  void dispose() {
    group.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: group,
    canRequestFocus: false,
    descendantsAreFocusable: widget.selected,
    includeSemantics: false,
    child: widget.child,
  );
}
