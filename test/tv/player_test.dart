import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:PiliPlus/pages/video/widgets/tv_playback_bar.dart';
import 'package:PiliPlus/pages/video/widgets/tv_playback_layout.dart';
import 'package:PiliPlus/pages/video/widgets/tv_player_surface.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  playbackControlsTests();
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
          if (fullScreen) 'menu' else 'play',
          'speed true',
          'speed false',
          'menu',
          if (fullScreen) ...['seek true', 'volume false'] else 'details',
        ]);
      },
    );
  }
}

void playbackControlsTests() {
  setUp(() => PlatformUtils.tvMode.value = true);
  tearDown(() => PlatformUtils.tvMode.value = false);

  testWidgets(
    'D-pad opens the transport and selects a nested subtitle choice',
    (t) async {
      var visible = false;
      int subtitle = 0, plays = 0, episodes = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (_, navigator) => TvNavigation(child: navigator!),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) {
                return TvPlayerSurface(
                  fullScreen: true,
                  controlsVisible: () => visible,
                  toggle: () => plays++,
                  showControls: () => update(() => visible = true),
                  seek: (_) {},
                  volume: (_) {},
                  holdSpeed: (_) {},
                  child: SizedBox.expand(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: visible
                          ? TvPlaybackBar(
                              play: IconButton(
                                icon: const Icon(Icons.play_arrow),
                                onPressed: () => plays++,
                              ),
                              status: const Text('1:00 / 2:00'),
                              episodes: IconButton(
                                icon: const Icon(Icons.list),
                                onPressed: () => episodes++,
                              ),
                              fullscreen: IconButton(
                                icon: const Icon(Icons.fullscreen_exit),
                                onPressed: () {},
                              ),
                              more: (_) => [
                                tvMenuAction(
                                  '字幕',
                                  () => showTvChoices<int>(
                                    context,
                                    options: const {0: '关闭字幕', 1: '中文'},
                                    selected: subtitle,
                                    onSelected: (choice) => subtitle = choice,
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> press(LogicalKeyboardKey key) async {
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.select);
      expect(plays, 0);
      expect(find.text('1:00 / 2:00'), findsOneWidget);
      await press(LogicalKeyboardKey.arrowDown);
      await press(LogicalKeyboardKey.select);
      expect(plays, 1);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.select);
      expect(episodes, 1);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.arrowRight);
      await press(LogicalKeyboardKey.select);
      expect(find.text('字幕'), findsOneWidget);
      await press(LogicalKeyboardKey.select);
      expect(find.text('关闭字幕'), findsOneWidget);
      await press(LogicalKeyboardKey.arrowDown);
      await press(LogicalKeyboardKey.select);
      expect(subtitle, 1);
      expect(find.byType(SimpleDialog), findsNothing);
    },
  );

  for (final route in ['/videoV', '/liveRoom']) {
    testWidgets(
      '$route removes full-screen overscan and restores the page inset on Back',
      (t) async {
        final nav = GlobalKey<NavigatorState>();
        const player = ValueKey('player');
        const library = ValueKey('library');
        final full = ValueNotifier(false);
        addTearDown(full.dispose);
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: nav,
            navigatorObservers: [tvRouteObserver],
            builder: (_, child) => TvNavigation(child: child!),
            home: const Scaffold(key: library),
            routes: {
              route: (_) => ValueListenableBuilder(
                valueListenable: full,
                builder: (_, fullscreen, _) => TvPlaybackLayout(
                  fullScreen: fullscreen,
                  player: (w, h) => SizedBox(key: player, width: w, height: h),
                  details: (_) =>
                      TextButton(onPressed: () {}, child: const Text('详情')),
                ),
              ),
            },
          ),
        );
        await t.pumpAndSettle();
        final pageRect = t.getRect(find.byKey(library));
        final screenRect =
            Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
        expect(pageRect.left, greaterThan(0));
        nav.currentState!.pushNamed(route);
        await t.pumpAndSettle();
        expect(
          t.getRect(find.byKey(player)).left,
          closeTo(pageRect.left, 0.01),
        );
        expect(find.text('详情'), findsOneWidget);
        full.value = true;
        await t.pumpAndSettle();
        expect(t.getRect(find.byKey(player)), screenRect);
        expect(find.text('详情'), findsNothing);
        showDialog<void>(
          context: t.element(find.byKey(player)),
          builder: (_) => const SimpleDialog(title: Text('播放选项')),
        );
        await t.pumpAndSettle();
        expect(t.getRect(find.byKey(player)), screenRect);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(t.getRect(find.byKey(player)), screenRect);
        full.value = false;
        await t.pumpAndSettle();
        expect(find.text('详情'), findsOneWidget);
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(t.getRect(find.byKey(library)), pageRect);
      },
    );
  }
}
