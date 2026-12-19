import 'dart:io';

import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/pages/settings_search/view.dart';
import 'package:PiliPlus/utils/path_utils.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  setUpAll(() async {
    storage = await Directory.systemTemp.createTemp('tv-settings');
    appSupportDirPath = storage.path;
    tmpDirPath = storage.path;
    downloadPath = storage.path;
    await GStorage.init();
    // Avoid writing defaults from a lazy subtitle getter under FakeAsync.
    await GStorage.setting.putAll({
      SettingBoxKey.horizontalScreen: false,
      SettingBoxKey.fullScreenMode: 0,
    });
  });
  tearDownAll(() async {
    await GStorage.close();
    await storage.delete(recursive: true);
    Get.reset();
  });
  testWidgets('settings search reacts to TV mode without losing the query', (
    t,
  ) async {
    PlatformUtils.tvMode.value = true;
    addTearDown(() => PlatformUtils.tvMode.value = false);
    await t.pumpWidget(
      GetMaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: const SettingsSearchPage(),
      ),
    );
    await t.pumpAndSettle();
    Future<void> search(String value) async {
      await t.enterText(find.byType(TextField), value);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.pumpAndSettle();
    }

    await search('自动播');
    expect(find.text('自动播放'), findsOneWidget);
    await search('评论');
    expect(find.text('显示视频评论'), findsNothing);
    PlatformUtils.tvMode.value = false;
    await t.pumpAndSettle();
    expect(
      SettingType.extraSetting.settings.map((e) => e.title),
      contains('显示视频评论'),
    );
    expect(find.text('显示视频评论'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
