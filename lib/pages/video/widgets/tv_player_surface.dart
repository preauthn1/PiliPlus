import 'dart:async';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/pages/video/widgets/tv_playback_bar.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Limits playback bindings to the video surface. The surrounding details
/// page and controls inside the player keep their own activation actions.
class TvPlayerSurface extends StatefulWidget {
  const TvPlayerSurface({
    super.key,
    this.focusNode,
    required this.fullScreen,
    required this.controlsVisible,
    required this.toggle,
    required this.holdSpeed,
    required this.seek,
    required this.volume,
    required this.showControls,
    required this.child,
  });

  final TvPlayerFocusNode? focusNode;
  final bool fullScreen;
  final ValueGetter<bool> controlsVisible;
  final VoidCallback toggle, showControls;
  final ValueChanged<bool> holdSpeed, seek, volume;
  final Widget child;

  @override
  State<TvPlayerSurface> createState() => _TvPlayerSurfaceState();
}

class _TvPlayerSurfaceState extends State<TvPlayerSurface> {
  Timer? timer;
  LogicalKeyboardKey? pressed;
  bool holding = false;

  void _release() {
    timer?.cancel();
    pressed = null;
    if (holding) widget.holdSpeed(false);
    holding = false;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus) return .ignored;
    final key = event.logicalKey;
    if (tvActivationKeys.contains(key)) {
      if (event is KeyDownEvent && pressed == null) {
        pressed = key;
        timer = Timer(kLongPressTimeout, () {
          if (tvFocusBox(node) == null || !node.hasPrimaryFocus) return;
          holding = true;
          widget.holdSpeed(true);
        });
      } else if (event is KeyUpEvent && pressed == key) {
        final shortPress = !holding && !event.synthesized;
        _release();
        if (shortPress) {
          if (widget.fullScreen && !widget.controlsVisible()) {
            widget.showControls();
          } else {
            widget.toggle();
          }
        }
      }
      return .handled;
    }
    if (key == LogicalKeyboardKey.contextMenu) {
      if (event is KeyDownEvent) widget.showControls();
      return .handled;
    }
    // The transport sits inside the surface's rect. Directional traversal
    // normally considers only nodes beyond that rect.
    if (key == LogicalKeyboardKey.arrowDown &&
        !widget.fullScreen &&
        !widget.controlsVisible()) {
      if (event is KeyDownEvent) widget.showControls();
      return .handled;
    }
    if (key == LogicalKeyboardKey.arrowDown && widget.controlsVisible()) {
      if (event is KeyDownEvent) {
        final controls = node.traversalDescendants.where(
          (n) => tvFocusBox(n) != null,
        );
        final first =
            controls
                .where(
                  (n) =>
                      n.context!
                          .findAncestorWidgetOfExactType<TvPlaybackBar>() !=
                      null,
                )
                .firstOrNull ??
            controls.firstOrNull;
        if (first != null) {
          first.requestFocus();
          return .handled;
        }
      }
      return .ignored;
    }
    if (widget.fullScreen &&
        !widget.controlsVisible() &&
        tvDirections.containsKey(key)) {
      if (event is! KeyUpEvent) {
        switch (key) {
          case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
            widget.seek(key == LogicalKeyboardKey.arrowRight);
          default:
            widget.volume(key == LogicalKeyboardKey.arrowUp);
        }
      }
      return .handled;
    }
    return .ignored;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!TvNavigation.enabledOf(context)) return widget.child;
    widget.focusNode?.fullScreen = widget.fullScreen;
    return Focus(
      focusNode: widget.focusNode,
      autofocus: true,
      onKeyEvent: _key,
      onFocusChange: (focused) {
        if (!focused) _release();
      },
      child: widget.child,
    );
  }
}
