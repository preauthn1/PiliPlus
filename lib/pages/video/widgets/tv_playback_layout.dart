import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart';

class TvPlaybackLayout extends StatelessWidget {
  const TvPlaybackLayout({
    super.key,
    required this.fullScreen,
    required this.player,
    required this.details,
  });

  final bool fullScreen;
  final Widget Function(double width, double height) player;
  final WidgetBuilder details;

  @override
  Widget build(BuildContext context) => Material(
    child: Padding(
      padding: EdgeInsets.zero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 2,
            child: LayoutBuilder(
              builder: (_, bounds) => player(bounds.maxWidth, bounds.maxHeight),
            ),
          ),
          if (!fullScreen) Expanded(child: Builder(builder: details)),
        ],
      ),
    ),
  );
}
