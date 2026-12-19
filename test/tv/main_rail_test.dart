import 'dart:io';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_v.dart';
import 'package:PiliPlus/common/widgets/video_popup_menu.dart';
import 'package:PiliPlus/models/common/home_tab_type.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/history/tab.dart';
import 'package:PiliPlus/pages/history/controller.dart';
import 'package:PiliPlus/pages/history/view.dart';
import 'package:PiliPlus/models/home/rcmd/result.dart';
import 'package:PiliPlus/pages/fav/view.dart';
import 'package:PiliPlus/pages/home/tv_channel_picker.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/view.dart';
import 'package:PiliPlus/pages/mine/view.dart';
import 'package:PiliPlus/pages/search/view.dart';
import 'package:PiliPlus/pages/search/controller.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/setting/view.dart';
import 'package:PiliPlus/services/account_service.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('piliplus-tv-test');
    appSupportDirPath = storage.path;
    tmpDirPath = storage.path;
    downloadPath = storage.path;
    await GStorage.init();
    await GStorage.setting.putAll({
      SettingBoxKey.showTrayIcon: false,
      SettingBoxKey.enableSearchWord: false,
      SettingBoxKey.mainTabBarView: false,
      SettingBoxKey.enableHotKey: false,
      SettingBoxKey.enableSearchRcmd: false,
    });
  });
  tearDownAll(() async {
    if (GStorage.setting.isOpen) await GStorage.close();
    await storage.delete(recursive: true);
    Get.reset();
  });

  channelPickerTests();
  libraryEntriesTests();
  testWidgets(
    'each production Rail destination receives focus at all three TV sizes',
    (t) async {
      PlatformUtils.tvMode.value = true;
      addTearDown(() {
        t.view.resetPhysicalSize();
        t.view.resetDevicePixelRatio();
        PlatformUtils.tvMode.value = false;
      });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('window_manager'),
            (_) async => null,
          );
      Get.put(AccountService());
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = const Size(960, 540);
      await t.pumpWidget(
        GetMaterialApp(
          builder: (_, navigator) => TvNavigation(child: navigator!),
          navigatorObservers: [tvRouteObserver],
          getPages: [GetPage(name: '/', page: MainApp.new)],
        ),
      );
      // Loading indicators may animate continuously while the feed is offline.
      Future<void> settlePage() async {
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }

      addTearDown(Get.reset);
      await settlePage();
      for (final (size, ratio) in [
        (const Size(960, 540), 2.0),
        (const Size(1280, 720), 1.0),
        (const Size(3840, 2160), 2.0),
      ]) {
        t.view.devicePixelRatio = ratio;
        t.view.physicalSize = size;
        await settlePage();
        expect(t.takeException(), isNull, reason: '$size @ $ratio');
        final rail = find.byType(NavigationRail);
        const destinations = [NavigationBarType.home, NavigationBarType.mine];
        expect(Get.find<MainController>().navigationBars, destinations);
        expect(
          find.descendant(of: rail, matching: find.text('动态')),
          findsNothing,
        );
        expect(
          find.descendant(of: rail, matching: find.byTooltip('搜索')),
          findsOneWidget,
        );
        for (final index in [1, 0]) {
          final destination = destinations[index];
          final label = find.descendant(
            of: rail,
            matching: find.text(destination.label),
          );
          expect(label, findsOneWidget);
          final previous = index == 0 ? 1 : index - 1;
          final adjacent = find.descendant(
            of: rail,
            matching: find.text(destinations[previous].label),
          );
          Focus.of(t.element(adjacent)).requestFocus();
          await settlePage();
          await t.sendKeyEvent(
            index == 0
                ? LogicalKeyboardKey.arrowUp
                : LogicalKeyboardKey.arrowDown,
          );
          await settlePage();
          expect(
            Focus.of(t.element(label)).hasPrimaryFocus,
            isTrue,
            reason: '${destination.label} $size',
          );
          await t.sendKeyEvent(LogicalKeyboardKey.select);
          await settlePage();
          expect(Get.find<MainController>().selectedIndex.value, index);
          final focused = FocusManager.instance.primaryFocus!;
          expect(tvFocusBox(focused), isNotNull);
          expect(
            focused.context!.findAncestorWidgetOfExactType<NavigationRail>(),
            isNull,
            reason: destination.label,
          );
          final page = find.byWidget(destination.page);
          expect(
            find.ancestor(
              of: find.byElementPredicate((e) => e == focused.context),
              matching: page,
            ),
            findsOneWidget,
            reason: destination.label,
          );
          expect(
            t.takeException(),
            isNull,
            reason: '$size ${destination.label}',
          );
        }
      }
    },
  );
}

void channelPickerTests() {
  testWidgets('one remote stop opens only configured channels in saved order', (
    t,
  ) async {
    PlatformUtils.tvMode.value = true;
    addTearDown(() => PlatformUtils.tvMode.value = false);
    final controller = TabController(length: 2, vsync: t);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TvChannelPicker(
            tabs: const [HomeTabType.cinema, HomeTabType.live],
            controller: controller,
          ),
        ),
      ),
    );
    final current = find.text('影视');
    expect(find.text('直播'), findsNothing);
    Focus.of(t.element(current)).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('推荐'), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(controller.index, 1);
    expect(find.text('直播'), findsOneWidget);
    expect(find.text('影视'), findsNothing);
    await t.pumpWidget(const SizedBox());
    controller.dispose();
  });
}

class _Shell extends MainController {
  @override
  // The library fixture uses real account state without starting feed polling.
  // ignore: must_call_super
  void onInit() {}
  @override
  void onClose() {}
}

class _Trending extends BaseSearchController {
  int requests = 0;
  @override
  Future<void> queryTrendingList() async {
    requests++;
  }
}

class _EmptyHistory extends HistoryController {
  _EmptyHistory(super.type);

  @override
  Future<void> historyStatus() async {}
  @override
  Future<void> queryData([bool isRefresh = true]) async {
    loadingState.value = const Success(null);
    if (type == null && tabController == null) {
      tabController = TabController(length: 2, vsync: this);
      tabs.assignAll([HistoryTab(type: 'archive', name: '视频')]);
    }
  }
}

void libraryEntriesTests() {
  group('library and search', () {
    setUp(() async {
      PlatformUtils.tvMode.value = true;
      await GStorage.historyWord.put('cacheList', ['纪录片']);
      await GStorage.setting.putAll({
        SettingBoxKey.searchSuggestion: false,
        SettingBoxKey.enableHotKey: false,
      });
    });
    tearDown(() {
      Get.reset();
      PlatformUtils.tvMode.value = false;
    });

    Widget screen(Widget child) => GetMaterialApp(
      builder: (_, child) => TvNavigation(child: child!),
      home: Scaffold(body: child),
      getPages: [
        GetPage(name: '/search', page: SearchPage.new),
        GetPage(name: '/loginPage', page: () => const Text('登录页')),
        GetPage(
          name: '/searchResult',
          page: () => Text(Get.parameters['keyword']!),
        ),
      ],
    );

    Future<void> activate(WidgetTester t, Finder target) async {
      await t.ensureVisible(target);
      Focus.of(t.element(target)).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
    }

    for (final tv in [true, false]) {
      testWidgets(
        'trending is initialized at the first visible entry for TV mode $tv',
        (t) async {
          PlatformUtils.tvMode.value = tv;
          await t.runAsync(
            () => GStorage.setting.put(SettingBoxKey.enableHotKey, true),
          );
          final counter = _Trending();
          Get.put<BaseSearchController>(counter);
          await t.pumpWidget(screen(const SearchPage()));
          await t.pumpAndSettle();
          expect(counter.requests, tv ? 0 : 1);
          if (tv) {
            await activate(t, find.text('更多搜索选项'));
            expect(counter.requests, 1);
            await activate(t, find.text('收起搜索选项'));
            await activate(t, find.text('更多搜索选项'));
            expect(counter.requests, 1);
            expect(find.text('纪录片'), findsOneWidget);
            expect(find.byTooltip('导入/导出历史记录'), findsOneWidget);
          }
        },
      );
    }

    testWidgets('TV recent keyword submits through search controller', (
      t,
    ) async {
      // This case exercises navigation, not asynchronous disk persistence.
      await t.runAsync(
        () => GStorage.setting.put(SettingBoxKey.recordSearchHistory, false),
      );
      await t.pumpWidget(screen(const SearchPage()));
      await t.pumpAndSettle();
      expect(find.text('最近搜索'), findsOneWidget);
      expect(find.byTooltip('导入/导出历史记录'), findsNothing);
      await activate(t, find.text('纪录片'));
      expect(Get.currentRoute, startsWith('/searchResult'));
      expect(find.text('纪录片'), findsOneWidget);
    });

    testWidgets(
      'TV numeric route input and empty history can expand and collapse',
      (t) async {
        await t.runAsync(() async {
          await GStorage.historyWord.delete('cacheList');
        });
        await t.pumpWidget(screen(const SizedBox()));
        Get.toNamed('/search', parameters: {'text': '12345'});
        await t.pumpAndSettle();
        expect(find.text('最近搜索'), findsNothing);
        expect(
          t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
          isFalse,
        );
        await activate(t, find.text('更多搜索选项'));
        expect(find.text('按 UID 找用户'), findsOneWidget);
        expect(find.byTooltip('导入/导出历史记录'), findsOneWidget);
        expect(find.text('大家都在搜'), findsNothing);
        await activate(t, find.text('收起搜索选项'));
        expect(find.text('按 UID 找用户'), findsNothing);
        expect(
          t.widget<TextField>(find.byType(TextField)).controller!.text,
          '12345',
        );
      },
    );

    testWidgets(
      'non-TV search keeps input autofocus and inline history controls',
      (t) async {
        PlatformUtils.tvMode.value = false;
        await t.runAsync(
          () => GStorage.setting.put(SettingBoxKey.searchSuggestion, true),
        );
        await t.pumpWidget(screen(const SearchPage()));
        await t.pumpAndSettle();
        expect(t.widget<TextField>(find.byType(TextField)).autofocus, isTrue);
        expect(find.byTooltip('清空'), findsOneWidget);
        expect(find.byTooltip('导入/导出历史记录'), findsOneWidget);
        expect(find.text('搜索历史'), findsOneWidget);
        expect(find.text('纪录片'), findsOneWidget);
        expect(find.text('更多搜索选项'), findsNothing);
      },
    );

    testWidgets('TV favorites picker and folder management use the real page', (
      t,
    ) async {
      await t.pumpWidget(screen(const FavPage()));
      await t.pumpAndSettle();
      await activate(t, find.text('视频'));
      expect(find.widgetWithText(ListTile, '追番'), findsOneWidget);
      expect(find.widgetWithText(ListTile, '课堂'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      final more = find.descendant(
        of: find.byTooltip('收藏夹管理'),
        matching: find.byIcon(Icons.more_vert),
      );
      await activate(t, more);
      expect(find.text('新建收藏夹'), findsOneWidget);
      expect(find.text('收藏夹排序'), findsOneWidget);
    });

    testWidgets(
      'TV history filter switches the real tab controller by remote',
      (t) async {
        final all = Get.put<HistoryController>(_EmptyHistory(null), tag: 'all');
        Get.put<HistoryController>(_EmptyHistory('archive'), tag: 'archive');
        await t.pumpWidget(screen(const HistoryPage()));
        await t.pumpAndSettle();
        await activate(t, find.text('全部'));
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.select);
        await t.pumpAndSettle();
        expect(all.tabController!.index, 1);
        expect(find.text('视频'), findsOneWidget);
        expect(find.byTooltip('更多历史操作'), findsOneWidget);
      },
    );

    for (final tv in [true, false]) {
      testWidgets('recommendation card actions in TV mode $tv', (t) async {
        PlatformUtils.tvMode.value = tv;
        final item = RcmdVideoItemAppModel.fromJson({
          'param': '42',
          'goto': 'av',
          'title': '样片',
          'args': {'up_name': '作者'},
          'player_args': {'duration': 80},
          'rcmd_reason': '推荐理由',
        });
        await t.pumpWidget(
          screen(
            Center(
              child: SizedBox(
                width: 240,
                height: 230,
                child: VideoCardV(videoItem: item),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('样片'), findsOneWidget);
        expect(find.text('推荐理由'), tv ? findsNothing : findsOneWidget);
        expect(find.byType(VideoPopupMenu), tv ? findsNothing : findsOneWidget);
        if (tv) {
          Focus.of(t.element(find.text('样片'))).requestFocus();
          await t.pump();
          await t.sendKeyEvent(LogicalKeyboardKey.contextMenu);
          await t.pumpAndSettle();
          expect(find.text('查看封面'), findsOneWidget);
          expect(find.text(item.bvid!), findsNothing);
          expect(find.text('不感兴趣'), findsNothing);
          expect(find.textContaining('访问：'), findsNothing);
        }
      });
    }

    testWidgets('TV library keeps history and favorites visible for guests', (
      t,
    ) async {
      Get
        ..put(AccountService())
        ..put<MainController>(
          _Shell()..navigationBars = [NavigationBarType.mine],
        );
      await t.pumpWidget(screen(const MinePage()));
      await t.pumpAndSettle();
      expect(find.text('我的收藏'), findsOneWidget);
      expect(find.text('离线缓存'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      final login = Focus.of(t.element(find.text('点击登录')));
      expect(
        tvFocusBox(login)!.size.width,
        lessThan(t.getSize(find.byType(Scaffold)).width / 2),
      );
      expect(find.text('稍后再看'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
      await activate(
        t,
        find
            .descendant(
              of: find.byTooltip('更多个人操作'),
              matching: find.byType(Icon),
            )
            .first,
      );
      expect(find.textContaining('主题'), findsOneWidget);
      for (final label in ['评论记录', '动态', '关注', '粉丝', '登录其他账号']) {
        expect(find.text(label), findsNothing);
      }
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await activate(t, find.text('观看记录'));
      expect(Get.currentRoute, '/loginPage');
    });

    test('TV settings registry excludes comments and phone-only controls', () {
      final labels = [
        for (final type in [
          SettingType.videoSetting,
          SettingType.playSetting,
          SettingType.extraSetting,
          SettingType.styleSetting,
        ])
          for (final item in type.settings) item.title,
      ];
      expect(labels, contains('自动播放'));
      expect(labels, contains('默认画质'));
      expect(labels, contains('自动启用字幕'));
      for (final title in [
        '显示视频评论',
        '界面缩放',
        '记录评论',
        '全屏 SC 大小',
        '弹幕开关',
      ]) {
        expect(labels, isNot(contains(title)));
      }
    });

    testWidgets(
      'settings disclosure opens by remote and retains advanced categories',
      (t) async {
        await t.pumpWidget(screen(const SettingPage()));
        await t.pumpAndSettle();
        for (final title in ['音视频设置', '播放器设置', '切换账号', '搜索设置']) {
          expect(find.text(title), findsOneWidget);
        }
        expect(find.text('隐私设置'), findsNothing);
        final header = find.text('高级设置');
        await t.ensureVisible(header);
        Focus.of(t.element(header)).requestFocus();
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.select);
        await t.pumpAndSettle();
        expect(find.text('隐私设置'), findsOneWidget);
        await activate(t, header);
        expect(find.text('隐私设置'), findsNothing);
      },
    );
  });
}
