import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

const tvActivationKeys = [
  LogicalKeyboardKey.select,
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.gameButtonA,
];

final tvDirections = {
  LogicalKeyboardKey.arrowUp: TraversalDirection.up,
  LogicalKeyboardKey.arrowDown: TraversalDirection.down,
  LogicalKeyboardKey.arrowLeft: TraversalDirection.left,
  LogicalKeyboardKey.arrowRight: TraversalDirection.right,
};

/// Element.renderObject can be inspected while a keyed child is deactivated.
/// findRenderObject() would assert during that interval.
RenderBox? tvFocusBox(FocusNode? node) {
  if (node == null || node is FocusScopeNode || node.parent == null ||
      !node.canRequestFocus || node.skipTraversal) return null;
  final element = node.context;
  if (element is! Element || !element.mounted) return null;
  final box = element.renderObject;
  if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) {
    return null;
  }
  for (RenderObject child = box; child.parent != null; child = child.parent!) {
    if (!child.parent!.paintsChild(child)) return null;
  }
  return box;
}

bool _current(FocusNode node) =>
    ModalRoute.of(node.context!)?.isCurrent ?? true;

void _requestVisible(FocusNode node, {
  double? alignment,
  ScrollPositionAlignmentPolicy? alignmentPolicy,
  Duration? duration,
  Curve? curve,
}) {
  if (tvFocusBox(node) == null || !_current(node)) return;
  node.requestFocus();
  Scrollable.ensureVisible(
    node.context!,
    alignment: alignment ?? 0.5,
    alignmentPolicy: alignmentPolicy ?? ScrollPositionAlignmentPolicy.explicit,
    duration: duration ?? Duration.zero,
    curve: curve ?? Curves.easeOut,
  );
}

class _TvTraversal extends ReadingOrderTraversalPolicy {
  _TvTraversal() : super(requestFocusCallback: _requestVisible);

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final scope = currentNode.nearestScope;
    if (tvFocusBox(currentNode) == null || scope == null) return false;
    // The framework sorts candidates by rect before requestFocusCallback.
    // Slivers may retain attached focus nodes whose boxes have no layout yet.
    final candidates = scope.traversalDescendants;
    if (candidates.every((n) => tvFocusBox(n) != null)) {
      return super.inDirection(currentNode, direction);
    }
    final origin = currentNode.rect.center;
    final vertical = direction == TraversalDirection.up ||
        direction == TraversalDirection.down;
    final reverse = direction == TraversalDirection.left ||
        direction == TraversalDirection.up;
    FocusNode? best;
    var bestDistance = double.infinity;
    for (final node in candidates) {
      if (tvFocusBox(node) == null || !_current(node)) continue;
      final delta = node.rect.center - origin;
      final forward = vertical ? delta.dy : delta.dx;
      if ((reverse ? -forward : forward) <= 0) continue;
      final distance = delta.distanceSquared;
      if (distance < bestDistance) {
        best = node;
        bestDistance = distance;
      }
    }
    if (best == null) return false;
    requestFocusCallback(best);
    return true;
  }
}

class TvRouteObserver extends NavigatorObserver with ChangeNotifier {
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    notifyListeners();
  }
}

final tvRouteObserver = TvRouteObserver();

class TvNavigation extends StatefulWidget {
  const TvNavigation({super.key, required this.child});
  final Widget child;

  static bool enabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_TvMode>()?.enabled ??
      PlatformUtils.isTV;

  @override
  State<TvNavigation> createState() => _TvNavigationState();
}

class _TvNavigationState extends State<TvNavigation> {
  final policy = _TvTraversal();
  final repaint = ChangeNotifier();
  Duration? lastDirection;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    FocusManager.instance
      ..addEarlyKeyEventHandler(_key)
      ..addListener(_recover);
    PlatformUtils.tvMode.addListener(_modeChanged);
    tvRouteObserver.addListener(_recover);
    _recover();
  }

  void _modeChanged() {
    if (PlatformUtils.isTV) {
      SystemChrome.setPreferredOrientations(const [DeviceOrientation.landscapeLeft]);
    }
    setState(() {});
    _recover();
  }

  KeyEventResult _key(KeyEvent event) {
    final key = event.logicalKey;
    final direction = tvDirections.containsKey(key);
    final activate = tvActivationKeys.contains(key);
    if (!direction && !activate) return .ignored;
    if (!PlatformUtils.isTV && !event.synthesized && event is KeyDownEvent &&
        defaultTargetPlatform == TargetPlatform.android) {
      PlatformUtils.tvMode.value = true;
    }
    if (!PlatformUtils.isTV) return .ignored;
    if (event is KeyRepeatEvent) {
      if (activate || (lastDirection != null &&
          event.timeStamp - lastDirection! < const Duration(milliseconds: 130))) {
        return .handled;
      }
    }
    if (direction && event is! KeyUpEvent) lastDirection = event.timeStamp;
    final focus = FocusManager.instance.primaryFocus;
    if (tvFocusBox(focus) == null || !_current(focus!)) {
      _recover();
      return .handled;
    }
    return .ignored;
  }

  void _recover() {
    final ticket = ++generation;
    if (!PlatformUtils.isTV) return;
    void seed(int framesLeft) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || generation != ticket) return;
        repaint.notifyListeners();
        final focus = FocusManager.instance.primaryFocus;
        if (tvFocusBox(focus) != null && _current(focus!)) {
          // Covers autofocus and focus restoration as well as D-pad traversal.
          if (Scrollable.maybeOf(focus.context!) != null) {
            Scrollable.ensureVisible(focus.context!,
                alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
          }
          return;
        }
        for (final node in FocusManager.instance.rootScope.traversalDescendants) {
          if (tvFocusBox(node) == null || !_current(node)) continue;
          _requestVisible(node);
          return;
        }
        if (framesLeft > 1) seed(framesLeft - 1);
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    seed(24);
  }

  @override
  void dispose() {
    tvRouteObserver.removeListener(_recover);
    PlatformUtils.tvMode.removeListener(_modeChanged);
    FocusManager.instance
      ..removeListener(_recover)
      ..removeEarlyKeyEventHandler(_key);
    repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = PlatformUtils.isTV;
    return _TvMode(
      enabled: enabled,
      child: FocusTraversalGroup(
        policy: enabled ? policy : null,
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            if (enabled) repaint.notifyListeners();
            return false;
          },
          child: CustomPaint(
            foregroundPainter: enabled ? _FocusRing(context, repaint) : null,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _FocusRing extends CustomPainter {
  _FocusRing(this.context, Listenable repaint) : super(repaint: repaint);
  final BuildContext context;

  @override
  void paint(Canvas canvas, Size size) {
    final focus = FocusManager.instance.primaryFocus;
    final box = tvFocusBox(focus);
    if (box == null || !_current(focus!)) return;
    final origin = (context as Element).renderObject;
    if (origin is! RenderBox || !origin.attached) return;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(origin), Offset.zero & box.size,
    ).intersect(Offset.zero & size);
    if (!rect.isFinite || rect.shortestSide <= 5) return;
    final border = RRect.fromRectAndRadius(rect.deflate(2.5), const Radius.circular(5));
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas.drawRRect(border, paint..color = const Color(0xff101010)..strokeWidth = 5);
    canvas.drawRRect(border, paint..color = const Color(0xffffff40)..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_FocusRing oldDelegate) => context != oldDelegate.context;
}

class _TvMode extends InheritedWidget {
  const _TvMode({required this.enabled, required super.child});
  final bool enabled;

  @override
  bool updateShouldNotify(_TvMode oldWidget) => enabled != oldWidget.enabled;
}
