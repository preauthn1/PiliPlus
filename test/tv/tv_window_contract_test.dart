import 'package:PiliPlus/common/widgets/scale_app.dart';
import 'package:PiliPlus/plugin/pl_player/utils/fullscreen.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => PlatformUtils.tvMode.value = true);
  tearDown(() => PlatformUtils.tvMode.value = false);

  for (final (size, dpr) in [
    (const Size(1920, 1080), 2.0),
    (const Size(1280, 720), 1.0),
    (const Size(1920, 1080), 1.0),
  ]) {
    testWidgets('TV window fills $size at $dpr and preserves IME', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = dpr;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const surface = ValueKey('surface');
      const bars = EdgeInsets.symmetric(horizontal: 27, vertical: 15);
      const keyboard = EdgeInsets.only(bottom: 150);
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: bars,
              viewPadding: bars,
              viewInsets: keyboard,
            ),
            child: TvNavigation(child: child!),
          ),
          home: const ColoredBox(key: surface, color: Colors.green),
        ),
      );
      await t.pumpAndSettle();
      final media = MediaQuery.of(t.element(find.byKey(surface)));
      expect(t.getRect(find.byKey(surface)), Offset.zero & (size / dpr));
      expect(media.size, size / dpr);
      expect(media.devicePixelRatio, dpr);
      expect(media.padding, EdgeInsets.zero);
      expect(media.viewPadding, EdgeInsets.zero);
      expect(media.viewInsets, keyboard);
    });
  }

  testWidgets('TV does not lock orientation at mount or remote detection', (
    t,
  ) async {
    final calls = <Object?>[];
    final messenger = t.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          calls.add(call.arguments);
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: TextButton(onPressed: () {}, child: const Text('首页')),
      ),
    );
    await t.pumpAndSettle();
    PlatformUtils.tvMode.value = false;
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(PlatformUtils.isTV, isTrue);
    expect(calls.where((args) => args is List && args.isNotEmpty), isEmpty);
  });
  testWidgets('TV focus ring hides after OK and returns after D-pad move', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: TextButton(onPressed: () {}, child: const Text('播放')),
      ),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.text('播放'));

    final surface = find
        .ancestor(
          of: find.byType(TvViewport),
          matching: find.byType(CustomPaint),
        )
        .first;
    void paintRing(Canvas canvas) {
      tester
          .widget<CustomPaint>(surface)
          .foregroundPainter!
          .paint(canvas, tester.getSize(surface));
    }

    expect(
      paintRing,
      paints
        ..rrect(color: const Color(0xff101010))
        ..rrect(color: const Color(0xffffff40)),
    );
    expect(TvNavigation.focusRingVisibleOf(context), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pump();
    expect(TvNavigation.focusRingVisibleOf(context), isFalse);
    expect(paintRing, paintsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(TvNavigation.focusRingVisibleOf(context), isTrue);
    expect(
      paintRing,
      paints
        ..rrect(color: const Color(0xff101010))
        ..rrect(color: const Color(0xffffff40)),
    );
  });

  testWidgets('late D-pad TV mode clears a prior phone orientation lock', (
    t,
  ) async {
    final calls = <Object?>[];
    final messenger = t.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemChrome.setPreferredOrientations') {
          calls.add(call.arguments);
        }
        return null;
      });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    PlatformUtils.tvMode.value = false;
    await portraitUpMode();
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => AppViewport(
          uiScale: 1.25,
          textScaler: TextScaler.noScaling,
          child: TvNavigation(child: child!),
        ),
        home: TextButton(onPressed: () {}, child: const Text('切换')),
      ),
    );
    await t.pumpAndSettle();
    MediaQueryData media() => MediaQuery.of(t.element(find.text('切换')));
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    expect(media().size, size / 1.25);
    expect(media().devicePixelRatio, t.view.devicePixelRatio * 1.25);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(PlatformUtils.isTV, isTrue);
    expect(media().size, size);
    expect(media().devicePixelRatio, t.view.devicePixelRatio);
    expect(calls, [
      ['DeviceOrientation.portraitUp'],
      <String>[],
    ]);
    await landscapeLeftMode();
    expect(calls, hasLength(2));
  });
}
