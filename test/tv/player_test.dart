import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/pages/video/widgets/tv_player_surface.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final fullScreen in [false, true]) {
    testWidgets(
      'player hold, release and direction in fullscreen=$fullScreen',
      (t) async {
        PlatformUtils.tvMode.value = true;
        addTearDown(() => PlatformUtils.tvMode.value = false);
        final actions = <String>[];
        await t.pumpWidget(
          MaterialApp(
            builder: (_, child) => TvNavigation(child: child!),
            home: Scaffold(
              body: Row(
                children: [
                  TvPlayerSurface(
                    fullScreen: fullScreen,
                    controlsVisible: () => false,
                    toggle: () => actions.add('play'),
                    holdSpeed: (hold) => actions.add('speed $hold'),
                    seek: (forward) => actions.add('seek $forward'),
                    volume: (up) => actions.add('volume $up'),
                    showControls: () => actions.add('menu'),
                    child: const SizedBox(width: 120, height: 120),
                  ),
                  TextButton(
                    onPressed: () => actions.add('details'),
                    child: const Text('详情'),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        await t.sendKeyEvent(LogicalKeyboardKey.enter);
        await t.sendKeyDownEvent(LogicalKeyboardKey.select);
        await t.pump(const Duration(milliseconds: 600));
        await t.sendKeyRepeatEvent(LogicalKeyboardKey.select);
        await t.sendKeyUpEvent(LogicalKeyboardKey.select);
        await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
        await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await t.pumpAndSettle();
        if (fullScreen) {
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        } else {
          await t.sendKeyEvent(LogicalKeyboardKey.gameButtonA);
        }
        expect(actions, [
          'play',
          'speed true',
          'speed false',
          'menu',
          if (fullScreen) ...['seek true', 'volume false'] else 'details',
        ]);
      },
    );
  }
}
