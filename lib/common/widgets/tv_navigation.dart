import 'dart:ui' show KeyEventDeviceType;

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
  // A dialog over playback must leave the video at the same size.
  bool playerPage = false;
  final _underPopup = Expando<bool>();
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute is PageRoute) {
      final path = topRoute.settings.name?.split('?').first;
      playerPage = path == '/videoV' || path == '/liveRoom';
    } else {
      playerPage = _underPopup[topRoute] ??= playerPage;
    }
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
  final repaint = ValueNotifier(0);
  Duration? lastDirection;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    FocusManager.instance
      ..addEarlyKeyEventHandler(_key)
      ..addListener(_recover);
    PlatformUtils.tvMode.addListener(_modeChanged);
    tvRouteObserver.addListener(_routeChanged);
    if (PlatformUtils.isTV) {
      _limitCache();
      // TV detection normally completes before this widget is mounted. Do not
      // rely on tvMode's listener in that case: the listener only fires on a
      // false -> true transition, while a cold TV launch already starts true.
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
      ]);
    }
    _recover();
  }

  bool _playerPage = false;
  void _routeChanged() {
    _recover();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _playerPage != tvRouteObserver.playerPage) {
        setState(() => _playerPage = tvRouteObserver.playerPage);
      }
    });
  }

  void _limitCache() {
    final cache = PaintingBinding.instance.imageCache;
    if (cache.maximumSize > 256) cache.maximumSize = 256;
    if (cache.maximumSizeBytes > (64 << 20)) cache.maximumSizeBytes = 64 << 20;
  }

  void _modeChanged() {
    if (PlatformUtils.isTV) {
      _limitCache();
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
      ]);
    }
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
    }
    if (!PlatformUtils.isTV) return .ignored;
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
    // Player pages own their layout (the details pane and the full-screen
    // surface apply their own safe margins). The outer shell must not add a
    // second inset while the route observer is still settling after a push.
    final playerPage = tvRouteObserver.playerPage;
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
            foregroundPainter: enabled ? _FocusRing(context, repaint) : null,
            child: TvViewport(
              edgeToEdge: _playerPage || playerPage,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Overscan is applied physically so pages that ignore MediaQuery.padding
/// still keep their buttons within the visible picture.
class TvViewport extends StatelessWidget {
  const TvViewport({super.key, this.edgeToEdge = false, required this.child});
  final bool edgeToEdge;

  static EdgeInsets overscan(Size size) => EdgeInsets.symmetric(
    horizontal: size.width * 0.035,
    vertical: size.height * 0.035,
  );
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enabled = TvNavigation.enabledOf(context);
    final media = MediaQuery.of(context);
    // Do not physically inset the TV root. A root padding here letterboxes
    // every route (not only the player) and produces the user's full-app black
    // frame. Individual controls/pages must own any safe-area margin.
    final inset = EdgeInsets.zero;
    return Padding(
      padding: inset,
      child: MediaQuery(
        data: !enabled
            ? media
            : media.copyWith(
                textScaler: _TvTextScaler(media.textScaler),
                size: Size(
                  media.size.width - inset.horizontal,
                  media.size.height - inset.vertical,
                ),
              ),
        child: child,
      ),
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
  _FocusRing(this.context, Listenable repaint) : super(repaint: repaint);
  final BuildContext context;

  @override
  void paint(Canvas canvas, Size size) {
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
