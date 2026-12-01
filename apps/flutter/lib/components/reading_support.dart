import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/model/feed/datum.dart';
import '../utils/date_util.dart';
import '../utils/extensions.dart';
import '../utils/storage_util.dart';
import '../utils/utils.dart';
import 'expressive_list_section.dart';
import 'liquid_glass_surface.dart';
import 'network_image.dart';

String _count(dynamic value) {
  final number = value is num ? value : num.tryParse('${value ?? ''}');
  if (number == null) return '0';
  if (number >= 10000) {
    final text = (number / 10000).toStringAsFixed(1);
    return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}万';
  }
  return '${number.toInt()}';
}

/// Supporting pane content for a loaded detail: the author and the post's own
/// facts. Everything comes from the detail response already on screen.
class ReadingSupportPanel extends StatelessWidget {
  const ReadingSupportPanel({super.key, required this.data});
  final Datum data;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ReadingAuthorCard(data: data),
          const SizedBox(height: 12),
          ReadingPostFacts(data: data),
        ],
      );
}

class ReadingAuthorCard extends StatelessWidget {
  const ReadingAuthorCard({super.key, required this.data});
  final Datum data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final info = data.userInfo;
    final name = info?.username ?? data.username ?? '';
    final avatar = info?.userAvatar ?? data.userAvatar ?? '';
    final bio = info?.bio?.trim() ?? '';
    Widget stat(String label, dynamic value) => Expanded(
          child: Column(children: [
            Text(_count(value),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            Text(label,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant)),
          ]),
        );
    return Material(
      key: const ValueKey('reading-author-card'),
      color: colors.surface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(28))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: data.uid == null ? null : () => Get.toNamed('/u/${data.uid}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                if (avatar.isNotEmpty)
                  clipNetworkImage(avatar,
                      width: 52, height: 52, isAvatar: true)
                else
                  CircleAvatar(
                      radius: 26,
                      child: Icon(Icons.person, color: colors.onSurface)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name.isEmpty ? '作者' : name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text('查看主页',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: colors.primary)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
              ]),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(bio,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ],
              if (info?.fans != null || info?.follow != null) ...[
                const SizedBox(height: 14),
                Row(children: [
                  stat('粉丝', info?.fans),
                  stat('关注', info?.follow),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ReadingPostFacts extends StatelessWidget {
  const ReadingPostFacts({super.key, required this.data});
  final Datum data;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final time = int.tryParse('${data.dateline ?? ''}');
    final rows = <(IconData, String, String)>[
      if (time != null)
        (
          Icons.schedule,
          '发布时间',
          DateUtil.format(time * 1000, pattern: 'yyyy-MM-dd HH:mm')
        ),
      if (!data.ipLocation.isNullOrEmpty)
        (Icons.place_outlined, 'IP 属地', data.ipLocation!),
      if (!data.deviceTitle.isNullOrEmpty)
        (
          Icons.smartphone,
          '设备',
          Utils.parseHtmlString(data.deviceTitle!),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('reading-post-facts'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 2),
          ExpressiveListSegment(
            first: i == 0,
            last: i == rows.length - 1,
            color: colors.surface,
            child: ListTile(
              dense: true,
              minTileHeight: 52,
              leading: Icon(rows[i].$1, size: 20),
              title: Text(rows[i].$2),
              trailing: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(rows[i].$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: colors.onSurfaceVariant)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// One action of the floating reading toolbar.
class ReadingAction {
  const ReadingAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.selected = false,
    this.count,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool selected;
  final String? count;
}

/// Floating toolbar for wide reading. It follows the floating-control and
/// liquid glass preferences used by the navigation capsule.
class ReadingActionBar extends StatelessWidget {
  const ReadingActionBar({super.key, required this.actions});
  final List<ReadingAction> actions;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: GStorage.settings.listenable(keys: [
          SettingsBoxKey.floatingNavigation,
          SettingsBoxKey.liquidGlass,
          SettingsBoxKey.liquidGlassLevel,
        ]),
        builder: (context, _, __) {
          final colors = Theme.of(context).colorScheme;
          final row = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final action in actions)
                  Tooltip(
                    message: action.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: action.onPressed,
                      child: ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 64, minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(action.icon,
                                  size: 22,
                                  color: action.selected
                                      ? colors.primary
                                      : colors.onSurface),
                              if (action.count != null) ...[
                                const SizedBox(width: 6),
                                Text(action.count!,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: action.selected
                                            ? colors.primary
                                            : colors.onSurface)),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
          final content = Material(
              type: MaterialType.transparency,
              child: Semantics(container: true, label: '帖子操作', child: row));
          if (GStorage.floatingNavigation) {
            return LiquidGlassPanel(
              enabled: GStorage.liquidGlass,
              level: GStorage.liquidGlassLevel,
              child: content,
            );
          }
          return Material(
            color: colors.surfaceContainerHigh,
            elevation: 3,
            shadowColor: colors.shadow.withValues(alpha: .3),
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: content,
          );
        },
      );
}

String readingCount(dynamic value) => _count(value);
