import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/pages/live_room/widgets/header_control.dart';
import 'package:PiliPlus/pages/video/widgets/tv_playback_bar.dart';
import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:PiliPlus/common/widgets/custom_icon.dart';
import 'package:PiliPlus/pages/live_room/controller.dart';
import 'package:PiliPlus/pages/video/widgets/header_mixin.dart';
import 'package:PiliPlus/plugin/pl_player/controller.dart';
import 'package:PiliPlus/plugin/pl_player/models/video_fit_type.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/common_btn.dart';
import 'package:PiliPlus/plugin/pl_player/widgets/play_pause_btn.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class BottomControl extends StatefulWidget {
  const BottomControl({
    super.key,
    required this.plPlayerController,
    required this.liveRoomCtr,
    required this.onRefresh,
    this.subTitleStyle = const TextStyle(fontSize: 12),
    this.titleStyle = const TextStyle(fontSize: 14),
  });

  final PlPlayerController plPlayerController;
  final LiveRoomController liveRoomCtr;
  final VoidCallback onRefresh;

  final TextStyle subTitleStyle;
  final TextStyle titleStyle;

  @override
  State<BottomControl> createState() => _BottomControlState();
}

class _BottomControlState extends State<BottomControl> with HeaderMixin {
  late final LiveRoomController liveRoomCtr = widget.liveRoomCtr;
  @override
  late final PlPlayerController plPlayerController = widget.plPlayerController;
  @override
  ThemeData get theme => ThemeUtils.darkTheme;

  void _toggleDanmaku() {
    final newVal = !plPlayerController.enableShowLiveDanmaku.value;
    plPlayerController.enableShowLiveDanmaku.value = newVal;
    if (!plPlayerController.tempPlayerConf) {
      GStorage.setting.put(SettingBoxKey.enableShowLiveDanmaku, newVal);
    }
  }

  void _block() {
    if (liveRoomCtr.isLogin) {
      Get.toNamed(
        '/liveDmBlockPage',
        parameters: {'roomId': liveRoomCtr.roomId.toString()},
      );
    } else {
      SmartDialog.showToast('账号未登录');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isFullScreen = plPlayerController.isFullScreen.value;
    if (TvNavigation.enabledOf(context)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: TvPlaybackBar(
          play: PlayOrPauseButton(plPlayerController: plPlayerController),
          status: Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              tooltip: '刷新直播',
              color: Colors.white,
              icon: const Icon(Icons.refresh),
              onPressed: widget.onRefresh,
            ),
          ),
          fullscreen: IconButton(
            tooltip: isFullScreen ? '退出全屏' : '全屏',
            color: Colors.white,
            icon: Icon(isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen),
            onPressed: () =>
                plPlayerController.triggerFullScreen(status: !isFullScreen),
          ),
          more: (_) => [
            if (liveRoomCtr.acceptQnList.isNotEmpty)
              tvMenuAction(
                '画质',
                () => showTvChoices<int>(
                  context,
                  options: {
                    for (final qn in liveRoomCtr.acceptQnList) qn.code: qn.desc,
                  },
                  selected: liveRoomCtr.currentQn,
                  onSelected: liveRoomCtr.changeQn,
                ),
              ),
            tvMenuAction(
              plPlayerController.enableShowLiveDanmaku.value ? '关闭弹幕' : '开启弹幕',
              _toggleDanmaku,
            ),
            tvMenuAction('弹幕设置', () => showSetDanmaku(isLive: true)),
            tvMenuAction('屏蔽', _block),
            tvMenuAction(
              '画面比例',
              () => showTvChoices<VideoFitType>(
                context,
                options: {for (final fit in VideoFitType.values) fit: fit.desc},
                selected: plPlayerController.videoFit.value,
                onSelected: plPlayerController.toggleVideoFit,
              ),
            ),
            if (isFullScreen && plPlayerController.showFsScreenshotBtn)
              tvMenuAction('截图', plPlayerController.takeScreenshot),
            if (isFullScreen && plPlayerController.showFsLockBtn)
              tvMenuAction('锁定', () => plPlayerController.onLockControl(true)),
            if (liveRoomCtr.headerKey.currentState
                case final LiveHeaderControlState header)
              ...header.tvMenuEntries(),
          ],
        ),
      );
    }
    return Padding(
      padding: const .only(
        left: 14,
        right: 14,
        bottom: (kToolbarHeight - 30) / 2,
      ),
      child: Row(
        children: [
          PlayOrPauseButton(plPlayerController: plPlayerController),
          ComBtn(
            height: 30,
            tooltip: '刷新',
            icon: const Icon(
              Icons.refresh,
              size: 18,
              color: Colors.white,
            ),
            onTap: widget.onRefresh,
          ),
          const Spacer(),
          ComBtn(
            height: 30,
            tooltip: '屏蔽',
            icon: const Icon(size: 18, Icons.block, color: Colors.white),
            onTap: _block,
          ),
          const SizedBox(width: 3),
          Obx(() {
            final enableShowLiveDanmaku =
                plPlayerController.enableShowLiveDanmaku.value;
            return ComBtn(
              height: 30,
              tooltip: "${enableShowLiveDanmaku ? '关闭' : '开启'}弹幕",
              icon: enableShowLiveDanmaku
                  ? const Icon(size: 18, CustomIcons.dm_on, color: Colors.white)
                  : const Icon(
                      size: 18,
                      CustomIcons.dm_off,
                      color: Colors.white,
                    ),
              onTap: _toggleDanmaku,
            );
          }),
          ComBtn(
            height: 30,
            tooltip: '弹幕设置',
            icon: const Icon(
              size: 18,
              CustomIcons.dm_settings,
              color: Colors.white,
            ),
            onTap: () => showSetDanmaku(isLive: true),
          ),
          Obx(
            () => TvPopupMenuButton<VideoFitType>(
              tooltip: '画面比例',
              initialValue: plPlayerController.videoFit.value,
              color: Colors.black.withValues(alpha: 0.8),
              itemBuilder: (context) {
                return VideoFitType.values
                    .map(
                      (boxFit) => PopupMenuItem<VideoFitType>(
                        height: 35,
                        padding: const EdgeInsets.only(left: 30),
                        value: boxFit,
                        onTap: () => plPlayerController.toggleVideoFit(boxFit),
                        child: Text(
                          boxFit.desc,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                    .toList();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  plPlayerController.videoFit.value.desc,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
          Obx(
            () => TvPopupMenuButton<int>(
              tooltip: '画质',
              padding: EdgeInsets.zero,
              initialValue: liveRoomCtr.currentQn,
              color: Colors.black.withValues(alpha: 0.8),
              itemBuilder: (context) {
                return liveRoomCtr.acceptQnList
                    .map(
                      (e) => PopupMenuItem<int>(
                        height: 35,
                        padding: const EdgeInsets.only(left: 30),
                        value: e.code,
                        onTap: () => liveRoomCtr.changeQn(e.code),
                        child: Text(
                          e.desc,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    )
                    .toList();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  liveRoomCtr.currentQnDesc.value,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ),
          ),
          if (!plPlayerController.isDesktopPip)
            ComBtn(
              height: 30,
              tooltip: isFullScreen ? '退出全屏' : '全屏',
              icon: isFullScreen
                  ? const Icon(
                      Icons.fullscreen_exit,
                      size: 24,
                      color: Colors.white,
                    )
                  : const Icon(
                      Icons.fullscreen,
                      size: 24,
                      color: Colors.white,
                    ),
              onTap: () =>
                  plPlayerController.triggerFullScreen(status: !isFullScreen),
              onSecondaryTap: () => plPlayerController.triggerFullScreen(
                status: !isFullScreen,
                inAppFullScreen: true,
              ),
            ),
        ],
      ),
    );
  }
}
