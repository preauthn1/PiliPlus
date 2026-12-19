import 'package:PiliPlus/common/widgets/tv_actions.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/pages/video/post_panel/popup_menu_text.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/common_btn.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => PlatformUtils.tvMode.value = true);
  tearDown(() => PlatformUtils.tvMode.value = false);

  testWidgets('player button activates and exposes its long press on Menu', (
    t,
  ) async {
    var taps = 0, menus = 0;
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: ComBtn(
            icon: const Icon(Icons.list),
            onTap: () => taps++,
            onLongPress: () => menus++,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    expect(taps, 1);
    await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
    await t.pumpAndSettle();
    expect(find.text('更多操作'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(menus, 1);
    expect(taps, 1);
  });

  testWidgets(
    'key-down opens root picker on current value and key-up leaves it open',
    (t) async {
      final root = GlobalKey<NavigatorState>(),
          nested = GlobalKey<NavigatorState>();
      var selected = 2;
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: root,
          builder: (_, child) => TvNavigation(child: child!),
          home: Navigator(
            key: nested,
            onGenerateRoute: (_) => MaterialPageRoute(
              builder: (_) => Scaffold(
                body: PopupMenuText<int>(
                  title: '画质',
                  value: () => selected,
                  getSelectTitle: (v) => '$v',
                  onSelected: (v) {
                    selected = v;
                    return true;
                  },
                  itemBuilder: (_) => List.generate(
                    4,
                    (i) => PopupMenuItem(value: i, child: Text('画质 $i')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(root.currentState!.canPop(), isTrue);
      expect(nested.currentState!.canPop(), isFalse);
      await t.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(find.text('画质 2'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(selected, 3);
      expect(root.currentState!.canPop(), isFalse);
    },
  );
  testWidgets(
    'a wrapped InkWell is one stop and its ring follows OK and arrows',
    (t) async {
      var taps = 0;
      final left = FocusNode(), right = FocusNode();
      addTearDown(left.dispose);
      addTearDown(right.dispose);
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Material(
            child: Row(
              children: [
                TvGestureDetector(
                  onTap: () => fail('double activation'),
                  child: TvInkWell(
                    focusNode: left,
                    onTap: () => taps++,
                    onLongPress: () {},
                    child: const Text('播放'),
                  ),
                ),
                TextButton(
                  focusNode: right,
                  onPressed: () {},
                  child: const Text('下集'),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(left.hasPrimaryFocus, isTrue);
      expect(
        left.nearestScope!.traversalDescendants.where(
          (n) => tvFocusBox(n) != null,
        ),
        hasLength(2),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(taps, 1);
      expect(left.hasPrimaryFocus, isTrue);
      expect(TvNavigation.focusRingVisibleOf(left.context!), isFalse);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pumpAndSettle();
      expect(right.hasPrimaryFocus, isTrue);
      expect(TvNavigation.focusRingVisibleOf(right.context!), isTrue);
    },
  );

  for (final (label, native, tapUp, direct) in [
    ('InkWell.onTap', true, false, true),
    ('TvInkWell.onTapUp', false, true, false),
    ('TvInkWell.onTap', false, false, true),
  ]) {
    testWidgets('$label shares one focus stop with the outer long press', (
      t,
    ) async {
      var taps = 0, menus = 0;
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await t.pumpWidget(
        MaterialApp(
          navigatorObservers: [tvRouteObserver],
          builder: (_, child) => TvNavigation(child: child!),
          home: Material(
            child: TvGestureDetector(
              opensMenu: direct,
              onLongPress: () => menus++,
              child: native
                  ? InkWell(
                      focusNode: focus,
                      onTap: () => taps++,
                      child: const Text('嵌套动作'),
                    )
                  : TvInkWell(
                      focusNode: focus,
                      onTap: tapUp ? null : () => taps++,
                      onTapUp: tapUp ? (_) => taps++ : null,
                      child: const Text('嵌套动作'),
                    ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isTrue);
      expect(
        focus.nearestScope!.traversalDescendants.where(
          (n) => tvFocusBox(n) != null,
        ),
        hasLength(1),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect((taps, menus), (1, 0));
      await t.sendKeyDownEvent(LogicalKeyboardKey.select);
      await t.pump(const Duration(milliseconds: 700));
      await t.sendKeyUpEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      if (!direct) {
        expect(find.text('更多操作'), findsOneWidget);
        expect((taps, menus), (1, 0));
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.pumpAndSettle();
      }
      expect((taps, menus), (1, 1));
      expect(focus.hasPrimaryFocus, isTrue);
      await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await t.pumpAndSettle();
      if (!direct) {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
      }
      expect((taps, menus), (1, direct ? 2 : 1));
    });
  }
}
