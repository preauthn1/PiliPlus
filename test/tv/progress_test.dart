import 'package:PiliPlus/common/widgets/progress_bar/audio_video_progress_bar.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('seek bar accepts remote adjustment and commits milliseconds', (
    t,
  ) async {
    PlatformUtils.tvMode.value = true;
    addTearDown(() => PlatformUtils.tvMode.value = false);
    var milliseconds = -1;
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => TvNavigation(child: child!),
        home: Scaffold(
          body: Center(
            child: ProgressBar(
              total: 100,
              progress: 20,
              onSeek: (v) => milliseconds = v,
              baseBarColor: Colors.grey,
              progressBarColor: Colors.red,
              bufferedBarColor: Colors.grey,
              thumbColor: Colors.white,
              thumbGlowColor: Colors.pink,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.select);
    await t.pumpAndSettle();
    expect(find.text('播放进度'), findsOneWidget);
    Future<void> press(String text) async {
      Focus.of(t.element(find.text(text))).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
    }

    await press('前进 10 秒');
    expect(milliseconds, -1);
    await press('跳转');
    expect(milliseconds, 30000);
  });
}
