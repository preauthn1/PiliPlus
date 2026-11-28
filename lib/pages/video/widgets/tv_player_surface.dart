import 'package:flutter/widgets.dart';

/// Limits playback bindings to the video surface. The surrounding details
/// page and controls inside the player keep their own activation actions.
class TvPlayerSurface extends StatelessWidget {
  const TvPlayerSurface({
    super.key,
    required this.fullScreen,
    required this.controlsVisible,
    required this.toggle,
    required this.holdSpeed,
    required this.seek,
    required this.volume,
    required this.showControls,
    required this.child,
  });

  final bool fullScreen;
  final ValueGetter<bool> controlsVisible;
  final VoidCallback toggle, showControls;
  final ValueChanged<bool> holdSpeed, seek, volume;
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
