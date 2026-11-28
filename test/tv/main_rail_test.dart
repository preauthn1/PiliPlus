import 'dart:io';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/models/common/nav_bar_config.dart';
import 'package:PiliPlus/pages/main/controller.dart';
import 'package:PiliPlus/pages/main/view.dart';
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
    await GStorage.init();
    await GStorage.setting.putAll({
      SettingBoxKey.showTrayIcon: false,
      SettingBoxKey.enableSearchWord: false,
      SettingBoxKey.mainTabBarView: false,
    });
  });
  tearDownAll(() async {
    await storage.delete(recursive: true);
    Get.reset();
  });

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
        for (final index in [1, 2, 0]) {
          final destination = NavigationBarType.values[index];
          final label = find.descendant(
            of: rail,
            matching: find.text(destination.label),
          );
          expect(label, findsOneWidget);
          final previous = index == 0 ? 1 : index - 1;
          final adjacent = find.descendant(
            of: rail,
            matching: find.text(NavigationBarType.values[previous].label),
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
