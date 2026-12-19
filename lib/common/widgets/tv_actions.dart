import 'dart:async';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/gestures.dart'
    show kLongPressTimeout, PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// An InkWell keeps its Material focus stop, semantics, splash and actions.
class TvInkWell extends InkWell {
  const TvInkWell({
    super.key,
    super.child,
    super.customBorder,
    super.onTap,
    super.onTapUp,
    super.onTapDown,
    super.onTapCancel,
    super.onLongPress,
    this.opensMenu = false,
    this.longPressLabel,
    super.onSecondaryTap,
    super.onSecondaryTapUp,
    super.onFocusChange,
    super.mouseCursor,
    super.canRequestFocus,
    super.focusNode,
    super.focusColor,
    super.hoverColor,
    super.splashColor,
    super.autofocus,
    super.enableFeedback,
    super.statesController,
    super.borderRadius,
    super.overlayColor,
  });

  final bool opensMenu;
  final String? longPressLabel;

  @override
  Widget build(BuildContext context) {
    final ink = super.build(context);
    if (!TvNavigation.enabledOf(context)) return ink;
    final parent = context.findAncestorWidgetOfExactType<TvGestureDetector>();
    final outer = identical(parent?.child, this) ? parent : null;
    final more = onLongPress ?? outer?.onLongPress;
    if (more == null && onTapUp == null) return ink;
    return _TvItemKeys(
      ownFocus: false,
      owner: this,
      tap: onTap,
      tapDown: onTapDown,
      tapUp: onTapUp,
      cancel: onTapCancel,
      more: more,
      opensMenu: onLongPress != null ? opensMenu : outer?.opensMenu ?? false,
      longPressLabel: longPressLabel ?? outer?.longPressLabel,
      child: ink,
    );
  }
}

/// Adds one stop for a pointer-only action when using a remote.
class TvGestureDetector extends GestureDetector {
  TvGestureDetector({
    super.key,
    super.child,
    super.behavior,
    super.onTap,
    super.onTapUp,
    super.onLongPress,
    this.opensMenu = false,
    this.longPressLabel,
    super.onSecondaryTap,
    super.onSecondaryTapUp,
    super.onVerticalDragStart,
    super.onVerticalDragUpdate,
    super.onVerticalDragEnd,
    super.onVerticalDragCancel,
  });

  final bool opensMenu;
  final String? longPressLabel;

  @override
  Widget build(BuildContext context) {
    final touch = super.build(context);
    if (!TvNavigation.enabledOf(context) ||
        (onTap == null && onTapUp == null && onLongPress == null)) {
      return touch;
    }
    // A directly wrapped Material action already owns its keyboard stop.
    if (child case final InkResponse ink
        when ink.canRequestFocus &&
            (ink.onTap != null ||
                ink.onLongPress != null ||
                ink.onTapUp != null)) {
      if (ink is TvInkWell || onLongPress == null || ink.onLongPress != null) {
        return touch;
      }
      // Keep the inner InkWell as the only focus stop, but attach the outer
      // long-press/menu behavior to that same focused owner.
      return _TvItemKeys(
        ownFocus: false,
        tap: ink.onTap,
        tapDown: ink.onTapDown,
        tapUp: ink.onTapUp,
        cancel: ink.onTapCancel,
        owner: ink,
        more: onLongPress,
        opensMenu: opensMenu,
        longPressLabel: longPressLabel,
        child: touch,
      );
    }
    return _TvItemKeys(
      ownFocus: true,
      tap: onTap,
      tapUp: onTapUp,
      more: onLongPress,
      opensMenu: opensMenu,
      longPressLabel: longPressLabel,
      child: touch,
    );
  }
}

class _TvItemKeys extends StatefulWidget {
  const _TvItemKeys({
    required this.ownFocus,
    required this.tap,
    this.tapDown,
    this.tapUp,
    this.cancel,
    this.more,
    this.owner,
    required this.opensMenu,
    this.longPressLabel,
    required this.child,
  });

  final bool ownFocus, opensMenu;
  final String? longPressLabel;
  final InkResponse? owner;
  final VoidCallback? tap, more, cancel;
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

  bool pointerDown = false;
  void _cancel() {
    if (pointerDown) {
      pointerDown = false;
      widget.cancel?.call();
    }
    timer?.cancel();
    pressed = null;
    opened = false;
  }

  Future<void> _more() async {
    final more = widget.more;
    if (more == null) return;
    if (widget.opensMenu) {
      more();
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      requestFocus: true,
      builder: (context) => SimpleDialog(
        title: const Text('更多操作'),
        children: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(widget.longPressLabel ?? '长按操作'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (confirm == true &&
        mounted &&
        ModalRoute.isCurrentOf(context) != false) {
      more();
    }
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
    widget.tapDown?.call(
      TapDownDetails(globalPosition: global, localPosition: local),
    );
    widget.tapUp?.call(
      TapUpDetails(
        globalPosition: global,
        localPosition: local,
        kind: PointerDeviceKind.unknown,
      ),
    );
    widget.tap?.call();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final focus = FocusManager.instance.primaryFocus;
    if (tvFocusBox(focus) == null) return .ignored;
    if (widget.ownFocus) {
      if (focus != node) return .ignored;
    } else {
      InkResponse? owner;
      focus!.context!.visitAncestorElements((element) {
        if (element.widget case final InkResponse ink) owner = ink;
        return owner == null;
      });
      if (!identical(owner, widget.owner)) return .ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.contextMenu && widget.more != null) {
      if (event is KeyDownEvent) _more();
      return .handled;
    }
    if (!tvActivationKeys.contains(key)) return .ignored;
    // Preserve down/up duration for the touch-and-hold triple action.
    if (widget.tapDown != null &&
        widget.tapUp != null &&
        widget.cancel != null &&
        widget.more == null) {
      final box = tvFocusBox(focus)!;
      final local = box.size.center(Offset.zero);
      final global = box.localToGlobal(local);
      if (event is KeyDownEvent && !pointerDown) {
        pointerDown = true;
        pressed = key;
        widget.tapDown!(
          TapDownDetails(localPosition: local, globalPosition: global),
        );
      } else if (event is KeyUpEvent && pressed == key) {
        if (!event.synthesized) {
          pointerDown = false;
          widget.tapUp!(
            TapUpDetails(
              localPosition: local,
              globalPosition: global,
              kind: PointerDeviceKind.unknown,
            ),
          );
        }
        _cancel();
      }
      return .handled;
    }
    if (event is KeyDownEvent) {
      if (widget.more == null) {
        _activate(focus!);
      } else if (pressed == null) {
        pressed = key;
        timer = Timer(kLongPressTimeout, () {
          if (!mounted ||
              !focus!.hasPrimaryFocus ||
              tvFocusBox(focus) == null) {
            return;
          }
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
    onFocusChange: (value) {
      if (!value) _cancel();
    },
    onKeyEvent: _key,
    child: widget.child,
  );
}
