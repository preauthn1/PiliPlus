import 'package:PiliPlus/common/widgets/back_detector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('remote Back closes dialog then details before invoking home', (
    t,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    int exits = 0;
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        builder: (_, child) => BackDetector(
          onBack: () => nav.currentState!.maybePop(),
          child: child!,
        ),
        home: PopScope(
          canPop: false,
          onPopInvokedWithResult: (_, _) => exits++,
          child: const Material(child: Text('首页')),
        ),
      ),
    );
    nav.currentState!.push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          body: TextButton(
            autofocus: true,
            onPressed: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('选项'),
                actions: [
                  TextButton(
                    autofocus: true,
                    onPressed: () => Navigator.pop(context),
                    child: const Text('关闭'),
                  ),
                ],
              ),
            ),
            child: const Text('详情'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('选项'), findsOneWidget);
    await t.sendKeyDownEvent(LogicalKeyboardKey.gameButtonB);
    await t.pumpAndSettle();
    await t.sendKeyRepeatEvent(LogicalKeyboardKey.gameButtonB);
    await t.sendKeyUpEvent(LogicalKeyboardKey.gameButtonB);
    expect(find.text('选项'), findsNothing);
    expect(find.text('详情'), findsOneWidget);
    expect(exits, 0);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonB);
    await t.pumpAndSettle();
    expect(find.text('首页'), findsOneWidget);
    expect(exits, 0);
    await t.sendKeyEvent(LogicalKeyboardKey.gameButtonB);
    await t.pumpAndSettle();
    expect(exits, 1);
  });
}
