import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart';

mixin ReorderMixin<T extends StatefulWidget> on State<T> {
  late ColorScheme scheme;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    scheme = ColorScheme.of(context);
  }

  Widget reorderRow({
    required Widget child,
    required int index,
    required int length,
    int firstMovable = 0,
    required ReorderCallback move,
  }) {
    if (!TvNavigation.enabledOf(context)) return child;
    return Row(
      key: child.key,
      children: [
        Expanded(child: child),
        IconButton(tooltip: '上移', icon: const Icon(Icons.arrow_upward),
            onPressed: index > firstMovable ? () => move(index, index - 1) : null),
        IconButton(tooltip: '下移', icon: const Icon(Icons.arrow_downward),
            onPressed: index >= firstMovable && index + 1 < length
                ? () => move(index, index + 1) : null),
      ],
    );
  }

  Widget proxyDecorator(Widget child, _, _) {
    return ColoredBox(
      color: scheme.onInverseSurface,
      child: child,
    );
  }
}
