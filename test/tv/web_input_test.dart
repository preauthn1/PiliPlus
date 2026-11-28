import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/common/widgets/tv_web_input.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'remote pointer clicks, drags and exits just the web control layer',
    (t) async {
      PlatformUtils.tvMode.value = true;
      addTearDown(() => PlatformUtils.tvMode.value = false);
      final events = <String>[];
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: TvWebInput(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (_) => events.add('down'),
                onPointerMove: (_) => events.add('move'),
                onPointerUp: (_) => events.add('up'),
                onPointerCancel: (_) => events.add('cancel'),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('操作网页'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      expect(events, ['down', 'up']);
      await t.sendKeyDownEvent(LogicalKeyboardKey.select);
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.sendKeyUpEvent(LogicalKeyboardKey.select);
      expect(events, ['down', 'up', 'down', 'move', 'up']);
      await nav.currentState!.maybePop();
      await t.pumpAndSettle();
      expect(find.text('操作网页'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
