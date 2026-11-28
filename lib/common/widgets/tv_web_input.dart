import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// User-controlled pointer for native web content with touch-only controls.
class TvWebInput extends StatefulWidget {
  const TvWebInput({super.key, required this.child});
  final Widget child;

  @override
  State<TvWebInput> createState() => _TvWebInputState();
}

class _TvWebInputState extends State<TvWebInput> {
  final surface = GlobalKey();
  final focus = FocusNode();
  Offset? cursor;
  int? pointer;
  Offset lastGlobal = Offset.zero;
  Duration lastEvent = Duration.zero;
  static int nextPointer = -100;
  bool dragging = false;
  LogicalKeyboardKey? keyDown;
  Duration pressedAt = Duration.zero;

  RenderBox? get _box {
    final context = surface.currentContext;
    if (context == null || !context.mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize && box.size.shortestSide >= 1
        ? box
        : null;
  }

  void _finish({required bool cancel}) {
    final id = pointer;
    pointer = null;
    dragging = false;
    keyDown = null;
    if (id == null) return;
    GestureBinding.instance.handlePointerEvent(
      cancel
          ? PointerCancelEvent(
              pointer: id,
              timeStamp: lastEvent,
              position: lastGlobal,
            )
          : PointerUpEvent(
              pointer: id,
              timeStamp: lastEvent,
              position: lastGlobal,
            ),
    );
  }

  void _leave() {
    _finish(cancel: true);
    if (mounted) setState(() => cursor = null);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final box = _box;
    final point = cursor;
    if (!node.hasPrimaryFocus || box == null || point == null) return .ignored;
    lastEvent = event.timeStamp;
    final key = event.logicalKey;
    if ([
      LogicalKeyboardKey.goBack,
      LogicalKeyboardKey.browserBack,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.gameButtonB,
    ].contains(key)) {
      if (event is KeyDownEvent) _leave();
      return .handled;
    }
    if (tvActivationKeys.contains(key)) {
      if (event is KeyDownEvent && keyDown == null) {
        keyDown = key;
        pressedAt = event.timeStamp;
        if (!dragging) {
          final id = pointer = nextPointer--;
          lastGlobal = box.localToGlobal(point);
          GestureBinding.instance.handlePointerEvent(
            PointerDownEvent(
              pointer: id,
              timeStamp: lastEvent,
              position: lastGlobal,
            ),
          );
        }
      } else if (event is KeyUpEvent && keyDown == key) {
        keyDown = null;
        if (event.synthesized ||
            dragging ||
            event.timeStamp - pressedAt < kLongPressTimeout) {
          _finish(cancel: event.synthesized);
        } else {
          dragging = true;
        }
        if (mounted) setState(() {});
      }
      return .handled;
    }
    if (!tvDirections.containsKey(key)) return .ignored;
    if (event is! KeyUpEvent) {
      final step = event is KeyRepeatEvent ? 24.0 : 8.0;
      final delta = switch (key) {
        LogicalKeyboardKey.arrowLeft => Offset(-step, 0),
        LogicalKeyboardKey.arrowRight => Offset(step, 0),
        LogicalKeyboardKey.arrowUp => Offset(0, -step),
        _ => Offset(0, step),
      };
      final next = Offset(
        (point.dx + delta.dx).clamp(0, box.size.width - 1),
        (point.dy + delta.dy).clamp(0, box.size.height - 1),
      );
      final id = pointer;
      if (id != null) {
        final global = box.localToGlobal(next);
        GestureBinding.instance.handlePointerEvent(
          PointerMoveEvent(
            pointer: id,
            timeStamp: lastEvent,
            position: global,
            delta: global - lastGlobal,
          ),
        );
        lastGlobal = global;
      }
      setState(() => cursor = next);
    }
    return .handled;
  }

  @override
  void deactivate() {
    _finish(cancel: true);
    super.deactivate();
  }

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tv = TvNavigation.enabledOf(context);
    final active = cursor != null;
    return PopScope(
      canPop: !active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && active) _leave();
      },
      child: Column(
        children: [
          if (tv)
            Material(
              child: active
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text(
                        dragging ? '方向键拖动，确定松开，返回结束' : '方向键移动，确定点击，长按确定抓取，返回结束',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : TextButton.icon(
                      onPressed: () {
                        final box = _box;
                        if (box == null) return;
                        setState(() => cursor = box.size.center(Offset.zero));
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted && cursor != null && tvFocusBox(focus) != null) {
                            focus.requestFocus();
                          }
                        });
                      },
                      icon: const Icon(Icons.mouse_outlined),
                      label: const Text('操作网页'),
                    ),
            ),
          Expanded(
            child: Focus(
              focusNode: focus,
              canRequestFocus: active,
              descendantsAreFocusable: !active,
              onKeyEvent: _key,
              child: Stack(
                key: surface,
                fit: StackFit.expand,
                children: [
                  widget.child,
                  if (cursor case final pos?)
                    Positioned(
                      left: pos.dx - 10,
                      top: pos.dy - 10,
                      child: IgnorePointer(
                        child: Icon(
                          Icons.add_circle_outline,
                          size: 20,
                          color: dragging ? Colors.orange : Colors.yellow,
                          shadows: const [
                            Shadow(blurRadius: 3, color: Colors.black),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
