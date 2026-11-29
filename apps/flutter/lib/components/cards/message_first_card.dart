import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../pages/ffflist/ffflist_page.dart' show FFFListType;
import '../../utils/extensions.dart';
import '../expressive_list_section.dart';

Widget messageFirstCard(bool isLogin, BuildContext context, List<int?>? values,
    {bool transparent = false}) {
  final row = messageFirstCardRow(
      context,
      values,
      ['动态', '关注', '粉丝'],
      [
        isLogin
            ? () => Get.toNamed(
                  '/ffflist',
                  arguments: {'type': FFFListType.FEED},
                )
            : () {},
        isLogin
            ? () => Get.toNamed(
                  '/ffflist',
                  arguments: {'type': FFFListType.FOLLOW},
                )
            : () {},
        isLogin
            ? () => Get.toNamed(
                  '/ffflist',
                  arguments: {'type': FFFListType.FAN},
                )
            : () {},
      ],
      null,
      transparent ? null : 14);
  // Inside the floating profile card the row stays compact and borderless;
  // on its own it shares the connected shape of the lists below it.
  return transparent
      ? Material(type: MaterialType.transparency, child: row)
      : ExpressiveListSection(padding: EdgeInsets.zero, children: [row]);
}

Widget messageFirstCardRow(
  BuildContext context,
  List<int?>? values,
  List<String> titles,
  List<Function()> onTaps, [
  List<IconData>? icons,
  double? verticalPadding,
]) {
  final itemPadding = verticalPadding ?? 5;
  final divider = Padding(
    padding: EdgeInsets.symmetric(vertical: itemPadding + 5),
    child: const VerticalDivider(width: 1),
  );
  return IntrinsicHeight(
    child: Row(
      children: [
        Expanded(
          flex: 1,
          child: _messageFirstCardItem(
            context,
            values?.getOrNull(0),
            titles[0],
            onTaps[0],
            icons?[0],
            itemPadding,
          ),
        ),
        divider,
        Expanded(
          flex: 1,
          child: _messageFirstCardItem(
            context,
            values?.getOrNull(1),
            titles[1],
            onTaps[1],
            icons?[1],
            itemPadding,
          ),
        ),
        divider,
        Expanded(
          flex: 1,
          child: _messageFirstCardItem(
            context,
            values?.getOrNull(2),
            titles[2],
            onTaps[2],
            icons?[2],
            itemPadding,
          ),
        ),
      ],
    ),
  );
}

Widget _messageFirstCardItem(
  BuildContext context,
  int? value,
  String title,
  Function() onTap, [
  IconData? icon,
  double verticalPadding = 5,
]) {
  return InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Visibility(
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        visible: icon != null ? true : value != null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              if (verticalPadding > 5) const SizedBox(height: 4),
            ],
            if (icon == null)
              Text(
                value.toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontFamily: 'sans-serif',
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    ),
  );
}
