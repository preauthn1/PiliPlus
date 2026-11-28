import 'dart:async';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout, PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// An InkWell keeps its Material focus stop, semantics, splash and actions.
class TvInkWell extends InkWell {
  const TvInkWell({
    super.key, super.child, super.customBorder, super.onTap, super.onTapUp,
    super.onTapDown, super.onTapCancel, super.onLongPress, super.onSecondaryTap,
    super.onSecondaryTapUp, super.onFocusChange, super.mouseCursor,
    super.canRequestFocus, super.focusNode, super.focusColor, super.hoverColor,
    super.splashColor, super.autofocus, super.enableFeedback, super.statesController,
    super.borderRadius, super.overlayColor,
  });

  @override
  Widget build(BuildContext context) {
    final ink = super.build(context);
    if (!TvNavigation.enabledOf(context) || (onLongPress == null && onTapUp == null)) {
      return ink;
    }
    return _TvItemKeys(ownFocus: false, tap: onTap, tapDown: onTapDown,
        tapUp: onTapUp, more: onLongPress, child: ink);
  }
}

/// Adds one stop for a pointer-only action when using a remote.
class TvGestureDetector extends GestureDetector {
  TvGestureDetector({
    super.key, super.child, super.behavior, super.onTap, super.onTapUp,
    super.onLongPress, super.onSecondaryTap, super.onSecondaryTapUp,
    super.onVerticalDragStart, super.onVerticalDragUpdate, super.onVerticalDragEnd,
    super.onVerticalDragCancel,
  });

  @override
  Widget build(BuildContext context) {
    final touch = super.build(context);
    if (!TvNavigation.enabledOf(context) ||
        (onTap == null && onTapUp == null && onLongPress == null)) {
      return touch;
    }
    return _TvItemKeys(ownFocus: true, tap: onTap, tapUp: onTapUp,
        more: onLongPress, child: touch);
  }
}

class _TvItemKeys extends StatefulWidget {
  const _TvItemKeys({required this.ownFocus, required this.tap,
    this.tapDown, this.tapUp, this.more, required this.child});

  final bool ownFocus;
  final VoidCallback? tap, more;
  final GestureTapDownCallback? tapDown;
  final GestureTapUpCallback? tapUp;
  final Widget child;

  @override
  State<_TvItemKeys> createState() => _TvItemKeysState();
}

class _TvItemKeysState extends State<_TvItemKeys> {
  Timer? timer;
  LogicalKeyboardKey? pressed;
  bool opened = false;

  void _cancel() {
    timer?.cancel();
    pressed = null;
    opened = false;
  }

  Future<void> _more() async {
    final more = widget.more;
    if (more == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      requestFocus: true,
      builder: (context) => SimpleDialog(
        title: const Text('更多操作'),
        children: [
          TextButton(autofocus: true,
              onPressed: () => Navigator.pop(context, true), child: const Text('长按操作')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        ],
      ),
    );
    if (confirm == true && mounted && ModalRoute.isCurrentOf(context) != false) more();
  }

  void _activate(FocusNode focus) {
    final box = tvFocusBox(focus);
    if (box == null) return;
    if (widget.tap == null && widget.tapUp == null) {
      _more();
      return;
    }
    // Some settings anchor their menus to the position of a tap.
    final local = box.size.center(Offset.zero);
    final global = box.localToGlobal(local);
    widget.tapDown?.call(TapDownDetails(globalPosition: global, localPosition: local));
    widget.tapUp?.call(TapUpDetails(globalPosition: global, localPosition: local,
        kind: PointerDeviceKind.unknown));
    widget.tap?.call();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final focus = FocusManager.instance.primaryFocus;
    if (tvFocusBox(focus) == null ||
        (widget.ownFocus ? focus != node :
            focus!.context!.findAncestorStateOfType<_TvItemKeysState>() != this)) {
      return .ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.contextMenu && widget.more != null) {
      if (event is KeyDownEvent) _more();
      return .handled;
    }
    if (!tvActivationKeys.contains(key)) return .ignored;
    if (event is KeyDownEvent) {
      if (widget.more == null) {
        _activate(focus!);
      } else if (pressed == null) {
        pressed = key;
        timer = Timer(kLongPressTimeout, () {
          if (!mounted || !focus!.hasPrimaryFocus || tvFocusBox(focus) == null) return;
          opened = true;
          _more();
        });
      }
    } else if (event is KeyUpEvent && pressed == key) {
      final tap = !opened && !event.synthesized;
      _cancel();
      if (tap) _activate(focus!);
    }
    return .handled;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: widget.ownFocus,
    includeSemantics: false,
    onFocusChange: (value) { if (!value) _cancel(); },
    onKeyEvent: _key,
    child: widget.child,
  );
}
