import 'package:PiliPlus/common/widgets/tv_popup_menu.dart';
import 'package:flutter/material.dart';

class TvPlaybackLayout extends StatelessWidget {
  const TvPlaybackLayout({
    super.key,
    required this.fullScreen,
    required this.player,
    required this.details,
  });

  final bool fullScreen;
  final Widget Function(double width, double height) player;
  final WidgetBuilder details;

  @override
  Widget build(BuildContext context) => Material(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 2,
          child: LayoutBuilder(
            builder: (_, bounds) => player(bounds.maxWidth, bounds.maxHeight),
          ),
        ),
        if (!fullScreen) Expanded(child: Builder(builder: details)),
      ],
    ),
  );
}

/// Playback stays first in reading order. Only expose actions the source supports.
class TvWatchDetails extends StatelessWidget {
  const TvWatchDetails({
    super.key,
    required this.title,
    this.owner,
    this.notice,
    this.live = false,
    required this.fullscreen,
    required this.onPlay,
    required this.onBack,
    this.episodes,
    this.onRefresh,
    this.onLater,
    this.onFavorite,
    this.onRelated,
  });

  final String title;
  final String? owner, notice;
  final bool live, fullscreen;
  final Widget? episodes;
  final VoidCallback onPlay, onBack;
  final VoidCallback? onRefresh, onLater, onFavorite, onRelated;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    children: [
      Text(
        title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (owner case final name? when name.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilledButton.icon(
            onPressed: onPlay,
            icon: Icon(fullscreen ? Icons.fullscreen : Icons.play_arrow),
            label: Text(fullscreen ? '全屏播放' : '播放'),
          ),
          ?episodes,
          TvPopupMenuButton<void>(
            tooltip: live ? '更多直播间操作' : '更多视频操作',
            itemBuilder: (_) => [
              if (onRefresh case final action?)
                tvMenuAction(live ? '刷新直播' : '重新加载', action),
              if (onLater case final action?) tvMenuAction('稍后再看', action),
              if (onFavorite case final action?) tvMenuAction('收藏', action),
              if (onRelated case final action?) tvMenuAction('相关视频', action),
              tvMenuAction('返回', onBack),
            ],
          ),
        ],
      ),
      if (notice case final text? when text.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 12), child: Text(text)),
    ],
  );
}
