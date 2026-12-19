import 'dart:io';

import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart'
    as refresh;
import 'package:PiliPlus/common/widgets/refresh_layout.dart';
import 'package:PiliPlus/common/widgets/tv_actions.dart';
import 'package:PiliPlus/common/widgets/selection_text.dart';
import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:PiliPlus/pages/video/widgets/tv_playback_layout.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_v.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/pages/login/controller.dart';
import 'package:PiliPlus/pages/video/introduction/ugc/widgets/action_item.dart';
import 'package:PiliPlus/pages/login/view.dart';
import 'package:PiliPlus/pages/setting/pages/bar_set.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/utils/extension/num_ext.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('pili-tv-details');
    appSupportDirPath = storage.path;
    tmpDirPath = storage.path;
    await GStorage.init();
  });
  tearDownAll(() async {
    await storage.delete(recursive: true);
  });
  setUp(() => PlatformUtils.tvMode.value = true);
  tearDown(() => PlatformUtils.tvMode.value = false);

  testWidgets(
    'safe viewport preserves small body text and caps decoded thumbnails',
    (t) async {
      const key = ValueKey('viewport');
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: const Scaffold(key: key, body: Text('详情')),
        ),
      );
      await t.pumpAndSettle();
      final context = t.element(find.byKey(key));
      expect(
        t.getRect(find.byKey(key)),
        Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio),
      );
      expect(
        MediaQuery.textScalerOf(context).scale(11),
        greaterThanOrEqualTo(14),
      );
      expect(8192.cacheSize(context), lessThanOrEqualTo(1920));
      expect(double.infinity.cacheSize(context), isNull);
      expect(
        PaintingBinding.instance.imageCache.maximumSizeBytes,
        lessThanOrEqualTo(64 << 20),
      );
    },
  );

  testWidgets(
    'idle refresh indicator is laid out and excluded from semantics',
    (t) async {
      const spinner = ValueKey('hidden spinner');
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RefreshLayout(
              scale: AlwaysStoppedAnimation(0),
              position: AlwaysStoppedAnimation(0),
              indicator: SizedBox(key: spinner, child: Text('刷新中')),
              body: Text('内容'),
            ),
          ),
        ),
      );
      final box = t.renderObject<RenderBox>(find.byKey(spinner));
      expect(box.hasSize, isTrue);
      expect(box.size, Size.zero);
      var runs = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: refresh.RefreshIndicator(
              onRefresh: () async {
                runs++;
              },
              child: ListView(children: const [Text('首页')]),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('刷新'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(runs, 1);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('remote opens the named link in a selectable paragraph', (
    t,
  ) async {
    var count = 0;
    final link = TapGestureRecognizer()..onTap = () => count++;
    addTearDown(link.dispose);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: SelectionText.rich(
            TextSpan(
              text: '转发自',
              children: [
                TextSpan(text: '原作者', recognizer: link),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(find.text('内容操作'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(count, 1);
  });

  testWidgets(
    'remote activates tap-up-only chat spans with a laid-out anchor',
    (t) async {
      TapUpDetails? position;
      final link = TapGestureRecognizer()
        ..onTapUp = (details) => position = details;
      addTearDown(link.dispose);
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: SelectionText.rich(TextSpan(text: '发送者', recognizer: link)),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(find.text('内容操作'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(position?.globalPosition.isFinite, isTrue);
    },
  );

  testWidgets('activating a nested button leaves its enclosing item alone', (
    t,
  ) async {
    var inner = 0, outer = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Material(
          child: TvInkWell(
            onLongPress: () {},
            onTap: () => outer++,
            child: TextButton(
              focusNode: focus,
              onPressed: () => inner++,
              child: const Text('作者'),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    expect(inner, 1);
    expect(outer, 0);
  });

  testWidgets(
    'holding the actual like control preserves down and release timing',
    (t) async {
      var down = false, releases = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Material(
            child: ActionItem(
              expand: false,
              icon: const Icon(Icons.thumb_up),
              semanticsLabel: '点赞',
              onStartTriple: () => down = true,
              onCancelTriple: ([tap = false]) {
                down = false;
                if (tap) releases++;
              },
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.sendKeyDownEvent(LogicalKeyboardKey.select);
      await t.pump(const Duration(milliseconds: 700));
      expect(down, isTrue);
      expect(releases, 0);
      await t.sendKeyUpEvent(LogicalKeyboardKey.select);
      expect(down, isFalse);
      expect(releases, 1);
    },
  );

  testWidgets(
    'loaded recommendation card keeps long metadata inside the TV grid',
    (t) async {
      final item = RcmdVideoItemModel.fromJson({
        'title': '很长的视频标题' * 12,
        'goto': 'picture',
        'is_followed': 1,
        'rcmd_reason': {'content': '这里是很长的推荐理由' * 6},
        'duration': 120,
        'owner': {'name': '很长的作者昵称' * 5},
        'stat': {'view': 123456, 'danmaku': 678},
        'pubdate': 1710000000,
      });
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 220,
                height: 214,
                child: VideoCardV(videoItem: item),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(
        t.widget<Text>(find.text(item.title)).overflow,
        TextOverflow.ellipsis,
      );
    },
  );

  testWidgets('settings reorders navigation bars without touch instructions', (
    t,
  ) async {
    await t.pumpWidget(
      GetMaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: const Scaffold(body: Text('主页')),
      ),
    );
    Get.to<void>(
      () => const BarSetPage(),
      arguments: {
        'key': 'tvTestNavOrder',
        'title': '导航',
        'defaultBars': NavigationBarType.values,
      },
    );
    await t.pumpAndSettle();
    expect(find.text('*长按拖动排序'), findsNothing);
    final down = find.byTooltip('下移').first;
    Focus.of(
      t.element(
        find.descendant(of: down, matching: find.byIcon(Icons.arrow_downward)),
      ),
    ).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(
      t.getCenter(find.text('动态')).dy,
      lessThan(t.getCenter(find.text('首页')).dy),
    );
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    Get.reset();
  });

  testWidgets('TV login opens QR tab with unavailable code actions disabled', (
    t,
  ) async {
    await t.pumpWidget(
      GetMaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: const LoginPage(),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(Get.find<LoginPageController>().tabController.index, 2);
    final save = find.widgetWithText(TextButton, '保存至相册');
    expect(t.widget<TextButton>(save).enabled, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    Get.reset();
  });
  for (final kind in ['live', 'single', 'series']) {
    testWidgets('$kind details have one More and focus playback first', (
      t,
    ) async {
      t.view.physicalSize = const Size(1920, 1080);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final live = kind == 'live';
      final series = kind == 'series';
      final events = <String>[];
      await t.pumpWidget(
        MaterialApp(
          navigatorObservers: [tvRouteObserver],
          builder: (_, child) => TvNavigation(child: child!),
          home: TvPlaybackLayout(
            fullScreen: false,
            player: (w, h) => SizedBox(width: w, height: h),
            details: (_) => TvWatchDetails(
              live: live,
              title: '长标题' * 30,
              owner: '作者',
              onPlay: () => events.add('play'),
              fullscreen: live,
              episodes: series
                  ? OutlinedButton(
                      onPressed: () => events.add('episodes'),
                      child: const Text('选集'),
                    )
                  : null,
              onRefresh: live ? () => events.add('refresh') : null,
              onLater: live ? null : () => events.add('later'),
              onBack: () => events.add('back'),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(TvPopupMenuButton<void>), findsOneWidget);
      expect(find.text('选集'), series ? findsOneWidget : findsNothing);
      expect(
        Focus.of(t.element(find.text(live ? '全屏播放' : '播放'))).hasPrimaryFocus,
        isTrue,
      );
      Future<void> press(LogicalKeyboardKey key) async {
        await t.sendKeyEvent(key);
        await t.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.select);
      expect(events, ['play']);
      await press(LogicalKeyboardKey.arrowRight);
      if (series) {
        await press(LogicalKeyboardKey.select);
        expect(events.last, 'episodes');
        await press(LogicalKeyboardKey.arrowRight);
      }
      await press(LogicalKeyboardKey.select);
      expect(find.text(live ? '刷新直播' : '稍后再看'), findsOneWidget);
      for (final label in [
        '评论',
        '评论记录',
        '发弹幕',
        '直播聊天',
        '醒目留言',
        '分享直播间',
        '高能观众',
        '举报',
        '查看笔记',
      ]) {
        expect(find.text(label), findsNothing);
      }
      await press(LogicalKeyboardKey.select);
      expect(events.last, live ? 'refresh' : 'later');
      expect(find.byType(SimpleDialog), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
}
