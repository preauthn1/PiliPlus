import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> mount(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorObservers: [tvRouteObserver],
      builder: (context, child) => TvNavigation(child: child!),
      home: Scaffold(body: body),
    ),
  );
  await tester.pumpAndSettle();
}

FocusNode node() {
  final node = FocusNode();
  addTearDown(node.dispose);
  return node;
}

class _Unlaid extends SingleChildRenderObjectWidget {
  const _Unlaid({required super.child});

  @override
  RenderProxyBox createRenderObject(BuildContext context) => _SkipChild();
}

class _SkipChild extends RenderProxyBox {
  @override
  void performLayout() {
    size = constraints.smallest;
  }

  @override
  void paint(PaintingContext context, Offset offset) {}

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {}
}

void main() {
  setUp(() {
    PlatformUtils.tvMode.value = true;
  });
  tearDown(() {
    PlatformUtils.tvMode.value = false;
  });
  testWidgets('cold start retries until the first control is laid out', (
    t,
  ) async {
    final focus = node();
    final ready = ValueNotifier(false);
    addTearDown(ready.dispose);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Material(
          child: ValueListenableBuilder(
            valueListenable: ready,
            builder: (_, show, _) => show
                ? TextButton(
                    focusNode: focus,
                    onPressed: () {},
                    child: const Text('首页'),
                  )
                : const SizedBox(),
          ),
        ),
      ),
    );
    await t.pump();
    ready.value = true;
    await t.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
  });

  testWidgets(
    'right moves between controls and the next row scrolls into view',
    (t) async {
      final left = node(), right = node(), below = node();
      await mount(
        t,
        SizedBox(
          height: 60,
          child: ListView(
            children: [
              Row(
                children: [
                  TextButton(
                    focusNode: left,
                    onPressed: () {},
                    child: const Text('左'),
                  ),
                  TextButton(
                    focusNode: right,
                    onPressed: () {},
                    child: const Text('右'),
                  ),
                ],
              ),
              const SizedBox(height: 80),
              TextButton(
                focusNode: below,
                onPressed: () {},
                child: const Text('下'),
              ),
            ],
          ),
        ),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(right.hasPrimaryFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      expect(below.hasPrimaryFocus, isTrue);
      expect(
        t.getCenter(find.text('下')).dy,
        lessThan(t.getBottomLeft(find.byType(ListView)).dy),
      );
    },
  );

  for (final key in [
    LogicalKeyboardKey.select,
    LogicalKeyboardKey.enter,
    LogicalKeyboardKey.numpadEnter,
    LogicalKeyboardKey.gameButtonA,
  ]) {
    testWidgets('${key.keyLabel} activates once per press including repeat', (
      t,
    ) async {
      var count = 0;
      await mount(
        t,
        TextButton(onPressed: () => count++, child: const Text('确定')),
      );
      await t.sendKeyDownEvent(key);
      await t.sendKeyRepeatEvent(key);
      await t.sendKeyUpEvent(key);
      expect(count, 1);
    });
  }

  testWidgets('push pop and unfocus restore a current-route control', (
    t,
  ) async {
    final first = node(), second = node();
    await mount(
      t,
      Builder(
        builder: (context) => TextButton(
          focusNode: first,
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (context) => Scaffold(
                body: TextButton(
                  focusNode: second,
                  onPressed: () => Navigator.pop(context),
                  child: const Text('返回'),
                ),
              ),
            ),
          ),
          child: const Text('详情'),
        ),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
    expect(TvNavigation.focusRingVisibleOf(second.context!), isTrue);
    second.unfocus();
    await t.pumpAndSettle();
    expect(second.hasPrimaryFocus, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(first.hasPrimaryFocus, isTrue);
    expect(TvNavigation.focusRingVisibleOf(first.context!), isTrue);
  });

  testWidgets('skips unlaid and removed nodes before traversal', (t) async {
    final invalid = node(), left = node(), right = node();
    final keep = ValueNotifier(true);
    addTearDown(keep.dispose);
    await mount(
      t,
      Row(
        children: [
          _Unlaid(
            child: Focus(focusNode: invalid, child: const SizedBox(width: 20)),
          ),
          ValueListenableBuilder(
            valueListenable: keep,
            builder: (_, show, _) => show
                ? TextButton(
                    focusNode: left,
                    onPressed: () {},
                    child: const Text('左'),
                  )
                : const SizedBox(),
          ),
          TextButton(
            focusNode: right,
            onPressed: () {},
            child: const Text('右'),
          ),
        ],
      ),
    );
    expect(left.hasPrimaryFocus, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.pumpAndSettle();
    expect(right.hasPrimaryFocus, isTrue);
    left.requestFocus();
    await t.pump();
    keep.value = false;
    await t.pumpAndSettle();
    expect(left.parent, isNull);
    expect(right.hasPrimaryFocus, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('negative native detection switches on a real D-pad event', (
    t,
  ) async {
    PlatformUtils.tvMode.value = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('piliplus/tv');
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await PlatformUtils.detectTV();
    final focus = node();
    await mount(
      t,
      TextButton(focusNode: focus, onPressed: () {}, child: const Text('首页')),
    );
    expect(PlatformUtils.isTV, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(PlatformUtils.isTV, isFalse);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(PlatformUtils.isTV, isTrue);
    expect(focus.hasPrimaryFocus, isTrue);
  });
  testWidgets('only TV suppresses Material ink and restores the owner', (
    t,
  ) async {
    final manager = FocusManager.instance;
    final previous = manager.highlightStrategy;
    addTearDown(() => manager.highlightStrategy = previous);
    manager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    PlatformUtils.tvMode.value = false;
    await mount(t, TextButton(onPressed: () {}, child: const Text('内容')));
    expect(manager.highlightStrategy, FocusHighlightStrategy.alwaysTraditional);
    PlatformUtils.tvMode.value = true;
    await t.pumpAndSettle();
    expect(manager.highlightMode, FocusHighlightMode.touch);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(manager.highlightMode, FocusHighlightMode.touch);
    PlatformUtils.tvMode.value = false;
    await t.pumpAndSettle();
    expect(manager.highlightStrategy, FocusHighlightStrategy.alwaysTraditional);
    PlatformUtils.tvMode.value = true;
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox());
    expect(manager.highlightStrategy, FocusHighlightStrategy.alwaysTraditional);
  });
}
