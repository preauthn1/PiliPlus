import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart';

class ViewSafeArea extends StatelessWidget {
  const ViewSafeArea({
    super.key,
    this.top = false,
    this.left = true,
    this.right = true,
    required this.child,
  });

  final bool top;
  final bool left;
  final bool right;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Android TV has no system gesture/status inset to reserve. Applying the
    // phone safe-area values on the root TV window creates a frame around the
    // entire app, which is perceived as letterboxing.
    final padding = TvNavigation.enabledOf(context)
        ? EdgeInsets.zero
        : MediaQuery.viewPaddingOf(context);
    return Padding(
      padding: .only(
        top: top ? padding.top : 0.0,
        left: left ? padding.left : 0.0,
        right: right ? padding.right : 0.0,
      ),
      child: child,
    );
  }
}
