import 'package:flutter/gestures.dart' show kBackMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

class BackDetector extends StatelessWidget {
  const BackDetector({
    super.key,
    required this.onBack,
    required this.child,
  });

  final Widget child;

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      onKeyEvent: (_, event) => _onKeyEvent(context, event),
      child: Listener(
        behavior: .translucent,
        onPointerDown: (event) => _onPointerDown(context, event),
        child: child,
      ),
    );
  }

  KeyEventResult _onKeyEvent(BuildContext context, KeyEvent event) {
    if (ModalRoute.isCurrentOf(context) == false) return .ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.browserBack || key == LogicalKeyboardKey.gameButtonB) {
      if (event is KeyDownEvent && !event.synthesized) onBack();
      return .handled;
    }
    return .ignored;
  }

  void _onPointerDown(BuildContext context, PointerDownEvent event) {
    if (event.buttons == kBackMouseButton && ModalRoute.isCurrentOf(context) != false) {
      onBack();
    }
  }
}
