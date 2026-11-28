import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/widgets.dart';

/// Announces a mode change to pages that were already mounted when a remote
/// was discovered. Pages can also use this outside the app shell in previews.
class TvNavigation extends StatelessWidget {
  const TvNavigation({super.key, required this.child});

  final Widget child;

  static bool enabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TvMode>()?.enabled ??
      PlatformUtils.isTV;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: PlatformUtils.tvMode,
    child: child,
    builder: (context, enabled, child) =>
        _TvMode(enabled: enabled, child: child!),
  );
}

class _TvMode extends InheritedWidget {
  const _TvMode({required this.enabled, required super.child});

  final bool enabled;

  @override
  bool updateShouldNotify(_TvMode oldWidget) => enabled != oldWidget.enabled;
}
