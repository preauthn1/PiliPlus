import 'package:PiliPlus/common/widgets/time_picker.dart' as app;
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:PiliPlus/utils/platform_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a remote can choose a time across midnight without a dial or IME',
    (t) async {
      PlatformUtils.tvMode.value = true;
      addTearDown(() => PlatformUtils.tvMode.value = false);
      TimeOfDay? chosen;
      await t.pumpWidget(
        MaterialApp(
          builder: (_, child) => TvNavigation(child: child!),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  chosen = await app.showTimePicker(
                    context: context,
                    initialTime: const TimeOfDay(hour: 0, minute: 17),
                  );
                },
                child: const Text('定时关闭'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(find.text('减一小时'), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      Focus.of(t.element(find.text('确定'))).requestFocus();
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pumpAndSettle();
      expect(chosen, const TimeOfDay(hour: 23, minute: 17));
    },
  );
}
