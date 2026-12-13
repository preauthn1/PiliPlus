import 'package:PiliPlus/common/widgets/view_safe_area.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart';

class AppBarAni extends StatelessWidget {
  const AppBarAni({
    super.key,
    required this.child,
    required this.controller,
    required this.isTop,
    required this.isFullScreen,
    required this.removeSafeArea,
  });

  final Widget child;
  final AnimationController controller;
  final bool isTop;
  final bool isFullScreen;
  final bool removeSafeArea;

  static final _topPos = Tween<Offset>(
    begin: const Offset(0.0, -1.0),
    end: Offset.zero,
  );

  static const _topDecoration = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: <Color>[
      Colors.transparent,
      Color(0xBF000000),
    ],
    tileMode: TileMode.mirror,
  );

  static final _bottomPos = Tween<Offset>(
    begin: const Offset(0, 1.2),
    end: Offset.zero,
  );

  static const _bottomDecoration = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[
      Colors.transparent,
      Color(0xBF000000),
    ],
    tileMode: TileMode.mirror,
  );

  @override
  Widget build(BuildContext context) {
    final tv = TvNavigation.enabledOf(context);
    // Do not inset the whole player surface on TV. The old overscan padding
    // created a black frame around the full-screen video and its OSD.
    final inset = EdgeInsets.zero;
    final content = inset == EdgeInsets.zero
        ? child
        : Padding(
            padding: inset.copyWith(
              top: isTop ? inset.top : 0,
              bottom: isTop ? 0 : inset.bottom,
            ),
            child: child,
          );
    final bar = SlideTransition(
      position: controller.drive(isTop ? _topPos : _bottomPos),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isTop ? _topDecoration : _bottomDecoration,
        ),
        child: removeSafeArea
            ? content
            : ViewSafeArea(
                left: isFullScreen,
                right: isFullScreen,
                child: content,
              ),
      ),
    );
    if (!tv) return bar;
    return ListenableBuilder(
      listenable: controller,
      child: bar,
      builder: (context, child) => ExcludeFocus(
        excluding:
            controller.isDismissed ||
            controller.status == AnimationStatus.reverse,
        child: child!,
      ),
    );
  }
}
