import 'package:PiliPlus/pages/setting/models/extra_settings.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/pages/setting/models/play_settings.dart';
import 'package:PiliPlus/pages/setting/models/privacy_settings.dart';
import 'package:PiliPlus/pages/setting/models/recommend_settings.dart';
import 'package:PiliPlus/pages/setting/models/style_settings.dart';
import 'package:PiliPlus/pages/setting/models/video_settings.dart';

import 'package:PiliPlus/utils/platform_utils.dart';

enum SettingType {
  privacySetting('隐私设置'),
  recommendSetting('推荐流设置'),
  videoSetting('音视频设置'),
  playSetting('播放器设置'),
  styleSetting('外观设置'),
  extraSetting('其它设置'),
  webdavSetting('WebDAV 设置'),
  about('关于'),
  ;

  final String title;
  const SettingType(this.title);

  List<SettingsModel> get _all => switch (this) {
    .privacySetting => privacySettings,
    .recommendSetting => recommendSettings,
    .videoSetting => videoSettings,
    .playSetting => playSettings,
    .styleSetting => styleSettings,
    .extraSetting => extraSettings,
    _ => throw UnimplementedError(),
  };
  // Only expose remote-operable controls. Never write the TV subset to phone preferences.
  List<SettingsModel> get settings {
    final all = _all;
    if (!PlatformUtils.isTV) return all;
    final Set<String>? allowed = switch (this) {
      .playSetting => const {
        '自动播放',
        '倍速设置',
        '播放器音量',
        '最高音量',
        '自动启用字幕',
        '最小化时暂停/还原时播放',
        '自动全屏',
        '自动退出全屏',
        '延长播放控件显示时间',
        '底部进度条展示',
        '播放顺序',
        '播放器设置仅对当前生效',
      },
      .styleSetting => const {
        'App字体字重',
        '页面过渡动画',
        '列表宽度（dp）限制',
        '视频播放页使用深色主题',
        '图片质量',
        '查看大图质量',
        '深色下图片颜色叠加',
        '主题模式',
        '纯黑主题',
        '应用主题',
        '字体大小',
        '首页标签页',
        '屏幕帧率',
      },
      .extraSetting => const {
        '空降助手',
        '番剧片头/片尾跳过类型',
        '显示视频分段信息',
        '视频页显示相关视频',
        '显示视频警告/争议信息',
        '分P/合集：倒序播放从首集开始播放',
        '显示继续播放分P提示',
        '显示热门推荐',
        '音量均衡',
        '超分辨率',
        '提前初始化播放器',
        '搜索建议',
        '记录搜索历史',
        '展示追番时间表',
        '大家都在搜',
        '搜索发现',
        '搜索默认词',
        '快速收藏',
        '启用HTTP/2',
        '连接重试次数',
        '连接重试间隔',
        '设置代理',
        '最大缓存大小',
        '检查更新',
      },
      _ => null,
    };
    if (allowed == null) return all;
    return all.where((item) => allowed.contains(item.title)).toList();
  }
}
