import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract final class PlatformUtils {
  static final tvMode = ValueNotifier(false);
  static bool get isTV => tvMode.value;

  static Future<void> detectTV() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      if (await const MethodChannel('piliplus/tv').invokeMethod<bool>('isTV') ==
          true) {
        tvMode.value = true;
      }
    } on MissingPluginException {
      // Engines without an activity can still discover a remote on key down.
    } on PlatformException catch (error) {
      debugPrint('TV detection: ${error.code}');
    }
  }

  @pragma("vm:platform-const")
  static final bool isMobile = Platform.isAndroid || Platform.isIOS;

  @pragma("vm:platform-const")
  static final bool isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  @pragma("vm:platform-const")
  static final bool isDarwin = Platform.isIOS || Platform.isMacOS;
}
