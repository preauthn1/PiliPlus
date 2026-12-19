import 'dart:ui' show KeyEventDeviceType;

import 'package:PiliPlus/common/widgets/scale_app.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/foundation.dart';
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
  if (node == null ||
      node is FocusScopeNode ||
      node.parent == null ||
      !node.canRequestFocus ||
      node.skipTraversal) {
    return null;
  }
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

bool _current(FocusNode node) {
  ModalRoute<dynamic>? route = ModalRoute.of(node.context!);
  while (route != null) {
    if (!route.isCurrent) return false;
    final navigator = route.navigator;
    if (navigator == null || !navigator.mounted) return false;
    route = ModalRoute.of(navigator.context);
  }
  return true;
}

void _requestVisible(
  FocusNode node, {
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
    if (candidates.every((n) => tvFocusBox(n) != null && _current(n))) {
      return super.inDirection(currentNode, direction);
    }
    final origin = currentNode.rect.center;
    final vertical =
        direction == TraversalDirection.up ||
        direction == TraversalDirection.down;
    final reverse =
        direction == TraversalDirection.left ||
        direction == TraversalDirection.up;
    FocusNode? best;
    var bestDistance = double.infinity;
    var bestInBand = false;
    for (final node in candidates) {
      if (tvFocusBox(node) == null || !_current(node)) continue;
      final delta = node.rect.center - origin;
      final forward = vertical ? delta.dy : delta.dx;
      if ((reverse ? -forward : forward) <= 0) continue;
      final rect = node.rect;
      final here = currentNode.rect;
      final inBand = vertical
          ? rect.left < here.right && rect.right > here.left
          : rect.top < here.bottom && rect.bottom > here.top;
      final distance = delta.distanceSquared;
      if (best == null ||
          (inBand && !bestInBand) ||
          (inBand == bestInBand && distance < bestDistance)) {
        bestInBand = inBand;
        best = node;
        bestDistance = distance;
      }
    }
    if (best == null) return false;
    requestFocusCallback(best);
    return true;
  }
}

/// Rail up/down stays in the visible rail, including its trailing tools.
final FocusTraversalPolicy tvRailTraversalPolicy = _RailTraversal();

class _RailTraversal extends _TvTraversal {
  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    if (direction != TraversalDirection.up &&
        direction != TraversalDirection.down) {
      return super.inDirection(currentNode, direction);
    }
    if (tvFocusBox(currentNode) == null) return false;
    final y = currentNode.rect.center.dy;
    var nearest = double.infinity;
    FocusNode? target;
    for (final node in currentNode.nearestScope!.traversalDescendants) {
      if (tvFocusBox(node) == null ||
          !_current(node) ||
          FocusTraversalGroup.maybeOfNode(node) != this) {
        continue;
      }
      final delta =
          (node.rect.center.dy - y) *
          (direction == TraversalDirection.up ? -1 : 1);
      if (delta > 0 && delta < nearest) {
        nearest = delta;
        target = node;
      }
    }
    if (target == null) return false;
    requestFocusCallback(target);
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

  @visibleForTesting
  static bool focusRingVisibleOf(BuildContext context) =>
      PlatformUtils.isTV &&
      (context
              .findAncestorStateOfType<_TvNavigationState>()
              ?._focusRingVisible ??
          false);

  @override
  State<TvNavigation> createState() => _TvNavigationState();
}

class _TvNavigationState extends State<TvNavigation> {
  final policy = _TvTraversal();
  final repaint = ValueNotifier(0);
  bool _focusRingVisible = true;
  Duration? lastDirection;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    _syncHighlight();
    FocusManager.instance
      ..addEarlyKeyEventHandler(_key)
      ..addListener(_recover);
    PlatformUtils.tvMode.addListener(_modeChanged);
    tvRouteObserver.addListener(_routeChanged);
    if (PlatformUtils.isTV) _limitCache();
    _recover();
  }

  void _routeChanged() {
    _focusRingVisible = true;
    _recover();
  }

  void _limitCache() {
    final cache = PaintingBinding.instance.imageCache;
    if (cache.maximumSize > 256) cache.maximumSize = 256;
    if (cache.maximumSizeBytes > (64 << 20)) cache.maximumSizeBytes = 64 << 20;
  }

  FocusHighlightStrategy? _previousHighlight;

  void _restoreHighlight() {
    final previous = _previousHighlight;
    if (previous == null) return;
    _previousHighlight = null;
    if (FocusManager.instance.highlightStrategy ==
        FocusHighlightStrategy.alwaysTouch) {
      FocusManager.instance.highlightStrategy = previous;
    }
  }

  void _syncHighlight() {
    if (!PlatformUtils.isTV) {
      _restoreHighlight();
      return;
    }
    // Suppress Material's focus ink, not keyboard traversal or the TV painter.
    final manager = FocusManager.instance;
    _previousHighlight ??= manager.highlightStrategy;
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
  }

  void _modeChanged() {
    if (PlatformUtils.isTV) {
      // A non-TV cold start may have applied portrait/UI-scale preferences.
      // Clear both constraints when a real remote enables TV later.
      ScaledWidgetsFlutterBinding.setScaleFactorIfInitialized(1.0);
      releasePhoneOrientation();
      hideSystemBar();
    }
    _syncHighlight();
    _focusRingVisible = true;
    if (PlatformUtils.isTV) _limitCache();
    setState(() {});
    _recover();
  }

  KeyEventResult _key(KeyEvent event) {
    final key = event.logicalKey;
    final direction = tvDirections.containsKey(key);
    final activate = tvActivationKeys.contains(key);
    if (!direction && !activate) return .ignored;
    if (!PlatformUtils.isTV &&
        !event.synthesized &&
        event is KeyDownEvent &&
        (event.deviceType == KeyEventDeviceType.directionalPad ||
            event.deviceType == KeyEventDeviceType.gamepad ||
            event.deviceType == KeyEventDeviceType.hdmi ||
            key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.gameButtonA) &&
        defaultTargetPlatform == TargetPlatform.android) {
      PlatformUtils.tvMode.value = true;
      // Do not activate the old touch layout while switching to TV.
      return .handled;
    }
    if (!PlatformUtils.isTV) return .ignored;
    if (event is KeyDownEvent && !event.synthesized) {
      final visible = direction;
      if (_focusRingVisible != visible) {
        _focusRingVisible = visible;
        repaint.value++;
      }
    }
    if (event is KeyRepeatEvent) {
      if (activate ||
          (lastDirection != null &&
              event.timeStamp - lastDirection! <
                  const Duration(milliseconds: 130))) {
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
        repaint.value++;
        final focus = FocusManager.instance.primaryFocus;
        if (tvFocusBox(focus) != null && _current(focus!)) {
          // Covers autofocus and focus restoration as well as D-pad traversal.
          if (Scrollable.maybeOf(focus.context!) != null) {
            Scrollable.ensureVisible(
              focus.context!,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
          }
          return;
        }
        for (final node
            in FocusManager.instance.rootScope.traversalDescendants) {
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
    _restoreHighlight();
    tvRouteObserver.removeListener(_routeChanged);
    PlatformUtils.tvMode.removeListener(_modeChanged);
    FocusManager.instance
      ..removeListener(_recover)
      ..removeEarlyKeyEventHandler(_key);
    repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = TvNavigation.enabledOf(context);
    return _TvMode(
      enabled: enabled,
      child: FocusTraversalGroup(
        policy: enabled ? policy : null,
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            if (enabled) repaint.value++;
            return false;
          },
          child: CustomPaint(
            foregroundPainter: enabled
                ? _FocusRing(context, repaint, () => _focusRingVisible)
                : null,
            child: TvViewport(child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Only controls own safe margins. Keep the display geometry and IME intact.
class TvViewport extends StatelessWidget {
  const TvViewport({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: TvNavigation.enabledOf(context)
          ? media.copyWith(
              padding: EdgeInsets.zero,
              viewPadding: EdgeInsets.zero,
              textScaler: _TvTextScaler(media.textScaler),
            )
          : media,
      child: child,
    );
  }
}

class _TvTextScaler extends TextScaler {
  const _TvTextScaler(this.base);
  final TextScaler base;

  @override
  double scale(double fontSize) {
    final scaled = base.scale(fontSize);
    return fontSize > 0 && scaled < 14 ? 14 : scaled;
  }

  @override
  double get textScaleFactor => base.scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _TvTextScaler && other.base == base;

  @override
  int get hashCode => base.hashCode;
}

/// The picture itself has no visible boundary in fullscreen. Individual controls
/// retain their normal focus ring.
class TvPlayerFocusNode extends FocusNode {
  bool fullScreen = false;
}

class _FocusRing extends CustomPainter {
  _FocusRing(this.context, Listenable repaint, this.visible)
    : super(repaint: repaint);
  final BuildContext context;
  final bool Function() visible;

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible()) return;
    final focus = FocusManager.instance.primaryFocus;
    if (focus is TvPlayerFocusNode && focus.fullScreen) return;
    final box = tvFocusBox(focus);
    if (box == null || !_current(focus!)) return;
    final origin = (context as Element).renderObject;
    if (origin is! RenderBox || !origin.attached) return;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(origin),
      Offset.zero & box.size,
    ).intersect(Offset.zero & size);
    if (!rect.isFinite || rect.shortestSide <= 5) return;
    final border = RRect.fromRectAndRadius(
      rect.deflate(2.5),
      const Radius.circular(5),
    );
    final paint = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawRRect(
        border,
        paint
          ..color = const Color(0xff101010)
          ..strokeWidth = 5,
      )
      ..drawRRect(
        border,
        paint
          ..color = const Color(0xffffff40)
          ..strokeWidth = 3,
      );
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
