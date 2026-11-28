import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/material.dart' as material;

Future<material.TimeOfDay?> showTimePicker({
  required material.BuildContext context,
  required material.TimeOfDay initialTime,
}) {
  if (TvNavigation.enabledOf(context)) {
    var hour = initialTime.hour, minute = initialTime.minute;
    return material.showDialog<material.TimeOfDay>(
      context: context,
      builder: (context) => material.StatefulBuilder(
        builder: (context, update) {
          final time = material.TimeOfDay(hour: hour, minute: minute);
          return material.AlertDialog(
            title: material.Text(time.format(context)),
            scrollable: true,
            content: material.Wrap(
              alignment: material.WrapAlignment.center,
              children: [
                for (final step in [-1, 1])
                  material.TextButton(
                    autofocus: step == -1,
                    onPressed: () => update(() => hour = (hour + step) % 24),
                    child: material.Text(step == -1 ? '减一小时' : '加一小时'),
                  ),
                for (final step in [-1, 1])
                  material.TextButton(
                    onPressed: () =>
                        update(() => minute = (minute + step) % 60),
                    child: material.Text(step == -1 ? '减一分钟' : '加一分钟'),
                  ),
              ],
            ),
            actions: [
              material.TextButton(
                onPressed: () => material.Navigator.pop(context),
                child: const material.Text('取消'),
              ),
              material.TextButton(
                onPressed: () => material.Navigator.pop(context, time),
                child: const material.Text('确定'),
              ),
            ],
          );
        },
      ),
    );
  }
  return material.showTimePicker(
    context: context,
    initialTime: initialTime,
    builder: (context, child) => material.DialogTheme(
      data: material.DialogTheme.of(context).copyWith(
        constraints: const material.BoxConstraints(minWidth: 280),
      ),
      child: child,
    ),
  );
}
