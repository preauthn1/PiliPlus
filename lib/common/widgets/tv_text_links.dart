import 'package:PiliPlus/common/widgets/tv_actions.dart';
import 'package:PiliPlus/common/widgets/tv_navigation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Keep the paragraph's line breaking and selection intact. A remote can
/// choose a link by its actual text, including links in truncated paragraphs.
Widget tvTextLinks(
  BuildContext context,
  InlineSpan? text,
  Widget paragraph, {
  VoidCallback? expand,
}) {
  if (!TvNavigation.enabledOf(context)) return paragraph;
  final links = <(String, VoidCallback)>[];
  text?.visitChildren((span) {
    if (span case TextSpan(
      text: final label?,
      recognizer: final TapGestureRecognizer tap,
    )) {
      final title = label.trim();
      if (title.isNotEmpty && (tap.onTap != null || tap.onTapUp != null)) {
        links.add((
          title,
          () {
            final box = context.findRenderObject();
            if (box is! RenderBox || !box.attached || !box.hasSize) return;
            final local = box.size.center(Offset.zero);
            tap.onTapUp?.call(
              TapUpDetails(
                localPosition: local,
                globalPosition: box.localToGlobal(local),
                kind: PointerDeviceKind.unknown,
              ),
            );
            tap.onTap?.call();
          },
        ));
      }
    }
    return true;
  });
  if (expand != null) links.add(('展开全文', expand));
  if (links.isEmpty) return paragraph;
  return TvGestureDetector(
    onTap: () async {
      final index = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: const Text('内容操作'),
          children: [
            for (final (i, link) in links.indexed)
              ListTile(
                autofocus: i == 0,
                title: Text(
                  link.$1,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.pop(context, i),
              ),
          ],
        ),
      );
      if (index != null &&
          context.mounted &&
          ModalRoute.isCurrentOf(context) != false) {
        links[index].$2();
      }
    },
    child: paragraph,
  );
}

class TvRichText extends Text {
  const TvRichText(
    super.textSpan, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textScaler,
    super.maxLines,
    super.overflow,
    super.textHeightBehavior,
    super.softWrap,
    super.textDirection,
    super.semanticsLabel,
  }) : super.rich();

  @override
  Widget build(BuildContext context) =>
      tvTextLinks(context, textSpan, super.build(context));
}
