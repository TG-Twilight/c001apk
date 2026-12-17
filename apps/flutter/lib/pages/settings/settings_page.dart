// ignore_for_file: constant_identifier_names

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../components/dialog.dart';
import '../../components/expressive_list_section.dart';
import '../../components/keyboard_scroll_region.dart';
import '../../components/update_check_tile.dart';
import '../../components/announcement_monitor.dart';
import '../../logic/announcements/app_announcements.dart';
import '../../logic/app_update/update_preferences.dart';
import '../../logic/accounts/account_store.dart';
import '../../components/settings/drop_down_menu_item.dart';
import '../../components/settings/item_title.dart';
import '../../components/settings/media_auto_load_settings.dart';
import '../../components/settings/navigation_appearance_settings.dart';
import '../../components/settings/switch_item.dart';
import '../../constants/constants.dart';
import '../../pages/blacklist/black_list_page.dart' show BlackListType;
import '../../utils/cache_util.dart';
import '../../utils/utils.dart';
import '../../utils/storage_util.dart';
import '../../utils/global_data.dart';
import '../../logic/local_follow/local_follow_store.dart';
import '../local_follow/local_follow_page.dart';
import 'device_identity_page.dart';
import 'content_filter_page.dart';
import 'mcp_page.dart';
import '../../logic/mcp/mcp_service.dart';

enum ImageQuality {
  AUTO,
  ORIGIN,
  THUMBNAIL;

  String get label => switch (this) {
        ImageQuality.AUTO => '自动',
        ImageQuality.ORIGIN => '原图',
        ImageQuality.THUMBNAIL => '缩略图',
      };
}

enum SettingsSection {
  appearance('外观与导航', '动态取色、主题、深色模式、悬浮控件与发布入口',
      Icons.palette_outlined),
  reading('阅读与评论', '分栏阅读、字体大小、表情与评论折叠', Icons.chrome_reader_mode_outlined),
  media('图片与媒体', '实况图片自动加载与 HDR 显示', Icons.photo_library_outlined),
  follow('关注', '本地关注、悄悄关注与名单管理', Icons.person_add_alt_outlined),
  filter('内容屏蔽', '内容过滤、用户与话题黑名单', Icons.filter_alt_outlined),
  privacy('浏览与隐私', '浏览历史与外部链接', Icons.privacy_tip_outlined),
  storage('存储与更新', '图片缓存、版本与更新检查', Icons.storage_outlined),
  protocol('协议与设备', '设备标识与客户端请求参数', Icons.developer_mode);

  const SettingsSection(this.title, this.description, this.icon);
  final String title, description;
  final IconData icon;
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  SettingsSection _section = SettingsSection.appearance;
  Widget _categories(bool wide) => KeyboardScrollRegion(
          child: ListView(
              key: const PageStorageKey('settings-categories'),
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              children: [
            ExpressiveListSection(children: [
              for (final section in SettingsSection.values)
                ListTile(
                  leading: Icon(section.icon),
                  title: Text(section.title),
                  subtitle: Text(section.description),
                  selected: wide && section == _section,
                  trailing: wide ? null : const Icon(Icons.chevron_right),
                  onTap: () {
                    if (wide) {
                      setState(() => _section = section);
                    } else {
                      Get.to(() => SettingsDetailPage(section: section));
                    }
                  },
                ),
            ]),
            ExpressiveListSection(children: [
              ListTile(
                leading: const Icon(Icons.explore_outlined),
                title: const Text('使用引导'),
                subtitle: const Text('重新选择发布偏好、外观与内容屏蔽'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Get.toNamed('/onboarding'),
              ),
              ValueListenableBuilder(
                valueListenable: GStorage.settings
                    .listenable(keys: [AccountStore.storageKey]),
                builder: (context, _, __) => ListTile(
                  leading: const Icon(Icons.switch_account_outlined),
                  title: const Text('账号管理'),
                  subtitle: Text(
                      '已保存 ${AccountStore().accounts.length} 个账号 · 切换、添加或移除'),
                  onTap: () => Get.toNamed('/accounts'),
                ),
              ),
              ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('关于'),
                  onTap: () async {
                    final info = await PackageInfo.fromPlatform();
                    final buildNumber = Platform.isAndroid
                        ? await Utils.platform
                            .invokeMethod<String>('getAppBuildNumber')
                        : info.buildNumber;
                    if (mounted) {
                      Get.toNamed('/about', parameters: {
                        'version': '${info.version}(${buildNumber ?? info.buildNumber})'
                      });
                    }
                  }),
            ]),
          ]));
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('设置')),
        body: SafeArea(
            top: false,
            child: LayoutBuilder(builder: (context, constraints) {
              final scale = (MediaQuery.textScalerOf(context).scale(16) / 16)
                  .clamp(1.0, 1.5);
              final wide = constraints.maxWidth >= 840 * scale;
              return wide
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1200),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                    width: 300 * scale,
                                    child: _categories(true)),
                                const VerticalDivider(width: 1),
                                Expanded(
                                    child: SettingsDetailPage(
                                        key: ValueKey(_section),
                                        section: _section,
                                        embedded: true)),
                              ])))
                  : Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: _categories(false)));
            })),
      );
}

class SettingsDetailPage extends StatefulWidget {
  const SettingsDetailPage(
      {super.key, required this.section, this.embedded = false});
  final SettingsSection section;
  final bool embedded;
  @override
  State<SettingsDetailPage> createState() => _SettingsDetailPageState();
}

class _SettingsDetailPageState extends State<SettingsDetailPage> {
  final _settingsController = SettingsController();
  @override
  void initState() {
    super.initState();
    if (widget.section == SettingsSection.storage) {
      _settingsController.getCacheSize();
    }
  }

  List<Widget> _items(BuildContext context) => switch (widget.section) {
        SettingsSection.appearance => [
            const ItemTitle(title: '主题与配色'),
            ExpressiveListSection(children: [
              const SwitchItem(
                icon: Icons.palette_outlined,
                title: '动态取色',
                subtitle: '根据系统配色调整应用主题',
                boxKey: SettingsBoxKey.useMaterial,
                defaultValue: true,
              ),
              ValueListenableBuilder(
                valueListenable: GStorage.settings
                    .listenable(keys: [SettingsBoxKey.useMaterial]),
                builder: (context, settings, _) => DropDownMenuItem(
                  icon: Icons.format_color_fill,
                  title: '主题颜色',
                  subtitle: '关闭动态取色后可选择固定配色',
                  boxKey: SettingsBoxKey.staticColor,
                  enabled: !GStorage.useMaterial,
                  items: Constants.themeType
                      .map((type) => DropdownMenuItem<int>(
                            value: Constants.themeType.indexOf(type),
                            child: Text(type),
                          ))
                      .toList(),
                ),
              ),
              const DropDownMenuItem(
                icon: Icons.dark_mode_outlined,
                title: '深色模式',
                subtitle: '选择浅色、深色或跟随系统',
                boxKey: SettingsBoxKey.selectedTheme,
                items: [
                  DropdownMenuItem<int>(
                    value: 1,
                    child: Text('始终关闭'),
                  ),
                  DropdownMenuItem<int>(
                    value: 2,
                    child: Text('始终开启'),
                  ),
                  DropdownMenuItem<int>(
                    value: 0,
                    child: Text('跟随系统'),
                  ),
                ],
                forceAppUpdate: true,
              ),
            ]),
            const ItemTitle(title: '导航栏'),
            const NavigationAppearanceSettings(),
            const ItemTitle(title: '主页'),
            ExpressiveListSection(children: [
              ValueListenableBuilder(
                valueListenable: GStorage.settings
                    .listenable(keys: [SettingsBoxKey.hideHomePublishButton]),
                builder: (context, _, __) => ListTile(
                  leading: const Icon(Icons.edit_off_outlined),
                  title: const Text('不写东西'),
                  subtitle: const Text('开启后，将隐藏主页的发布入口'),
                  trailing: Switch(
                    value: GStorage.hideHomePublishButton,
                    onChanged: (value) => GStorage.settings
                        .put(SettingsBoxKey.hideHomePublishButton, value),
                  ),
                  onTap: () => GStorage.settings.put(
                      SettingsBoxKey.hideHomePublishButton,
                      !GStorage.hideHomePublishButton),
                ),
              ),
              const SwitchItem(
                icon: Icons.autorenew,
                title: '启动时自动加载动态',
                subtitle: '关闭后，打开应用不再自动获取主页动态，点按后再加载',
                boxKey: SettingsBoxKey.autoLoadHomeFeed,
                defaultValue: true,
              ),
              const SwitchItem(
                icon: Icons.speed_outlined,
                title: '减少预渲染',
                subtitle: '只渲染屏幕内的动态和评论，低配设备更省资源，快速滑动时可能短暂空白',
                boxKey: SettingsBoxKey.reducePrerender,
                defaultValue: false,
              ),
            ]),
          ],
        SettingsSection.follow => [
            ValueListenableBuilder(
              valueListenable:
                  GStorage.settings.listenable(keys: [SettingsBoxKey.isLogin]),
              builder: (context, _, __) => ExpressiveListSection(children: [
                if (GlobalData().isLogin)
                  const SwitchItem(
                    icon: Icons.visibility_off_outlined,
                    title: '悄悄关注',
                    subtitle: '开启后，长按用户主页的关注按钮添加或取消。仅保存在本机，不会同步到账号',
                    boxKey: LocalFollowStore.enabledKey,
                    defaultValue: false,
                  )
                else
                  const ListTile(
                    leading: Icon(Icons.person_add_alt_outlined),
                    title: Text('本地关注'),
                    subtitle: Text('游客可在用户主页直接关注，并在底栏“关注”查看内容。名单仅保存在本机'),
                  ),
                ListTile(
                  leading: const Icon(Icons.manage_accounts_outlined),
                  title: Text('管理$localFollowLabel'),
                  subtitle: const Text('查看本机关注名单、进入用户主页或取消关注'),
                  onTap: () => Get.to(() => const LocalFollowListPage()),
                ),
              ]),
            ),
          ],
        SettingsSection.reading => [
            const ExpressiveListSection(children: [
              DropDownMenuItem(
                icon: Icons.vertical_split_outlined,
                title: '分栏阅读',
                subtitle: '左侧查看动态，右侧继续浏览。自动适配大屏；手机开启后横屏生效，窄屏仍用单页',
                boxKey: SettingsBoxKey.readingMode,
                items: [
                  DropdownMenuItem(value: 0, child: Text('自动')),
                  DropdownMenuItem(value: 1, child: Text('开启')),
                  DropdownMenuItem(value: 2, child: Text('关闭')),
                ],
              ),
            ]),
            ExpressiveListSection(children: [
              ListTile(
                title: const Text('字体大小'),
                subtitle: Text(
                    '调整界面文字大小 · ${GStorage.fontScale.toStringAsFixed(2)}x'),
                leading: const Icon(Icons.text_fields),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (context) => SliderDialog(
                    fontScale: GStorage.fontScale,
                    setData: (newValue) {
                      GStorage.setFontScale(newValue);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
              ),
            ]),
            const ExpressiveListSection(children: [
              SwitchItem(
                icon: Icons.emoji_emotions_outlined,
                title: '显示表情',
                subtitle: '将内容中的酷安表情标记显示为图片',
                boxKey: SettingsBoxKey.showEmoji,
                defaultValue: true,
              ),
              SwitchItem(
                icon: Icons.unfold_less,
                title: '自动折叠酷币评论',
                subtitle: '只含酷币表情的评论收起到评论区顶部，可随时展开',
                boxKey: SettingsBoxKey.foldCoinReplies,
                defaultValue: false,
              ),
              SwitchItem(
                icon: Icons.short_text,
                title: '折叠长动态',
                subtitle: '列表中过长的动态只显示前几行，点按“展开”查看全文',
                boxKey: SettingsBoxKey.foldLongFeeds,
                defaultValue: false,
              ),
            ]),
          ],
        SettingsSection.media => [
            const ExpressiveListSection(children: [
              MediaAutoLoadSettings(),
              SwitchItem(
                icon: Icons.hdr_off_outlined,
                title: '我不想看HDR',
                subtitle: '大图使用高清普通效果，实况播放和原件保存不受影响',
                boxKey: SettingsBoxKey.disableHdr,
                defaultValue: false,
              ),
            ]),
          ],
        SettingsSection.filter => [
            ExpressiveListSection(children: [
              ListTile(
                title: const Text('屏蔽傻逼内容'),
                subtitle: const Text('本机内容过滤、规则与例外，默认关闭'),
                leading: const Icon(Icons.filter_alt_outlined),
                onTap: () => Get.to(() => const ContentFilterPage()),
              ),
            ]),
            ExpressiveListSection(children: [
              ListTile(
                title: const Text('用户黑名单'),
                subtitle: const Text('管理屏蔽的用户，隐藏其动态'),
                leading: const Icon(Icons.block),
                onTap: () => Get.toNamed(
                  '/blacklist/',
                  arguments: {'type': BlackListType.user},
                ),
              ),
              ListTile(
                title: const Text('话题黑名单'),
                subtitle: const Text('按关键词过滤相关话题内容'),
                leading: const Icon(Icons.block),
                onTap: () => Get.toNamed(
                  '/blacklist/',
                  arguments: {'type': BlackListType.topic},
                ),
              ),
            ]),
          ],
        SettingsSection.privacy => [
            const ExpressiveListSection(children: [
              SwitchItem(
                icon: Icons.history,
                title: '记录浏览历史',
                subtitle: '将浏览过的动态保存在本机，便于再次查看',
                boxKey: SettingsBoxKey.recordHistory,
                defaultValue: true,
              ),
              SwitchItem(
                icon: Icons.travel_explore,
                title: '在浏览器中打开',
                subtitle: '使用系统浏览器打开外部网页链接',
                boxKey: SettingsBoxKey.openInBrowser,
                defaultValue: false,
              ),
            ]),
          ],
        SettingsSection.storage => [
            ExpressiveListSection(children: [
              ValueListenableBuilder(
                valueListenable: GStorage.settings
                    .listenable(keys: [UpdatePreferences.enabledKey]),
                builder: (context, _, __) => SwitchListTile(
                  secondary: const Icon(Icons.update),
                  title: const Text('自动检查 c001apk 更新'),
                  subtitle: const Text('每次启动时检查一次最新正式版本'),
                  value: UpdatePreferences(GStorage.settings).enabled,
                  onChanged: (value) =>
                      UpdatePreferences(GStorage.settings).setEnabled(value),
                ),
              ),
              const UpdateCheckTile(),
              if (AppAnnouncements.service != null)
                AnnouncementAutoCheckTile(service: AppAnnouncements.service!),
              if (Platform.isAndroid)
                const SwitchItem(
                  icon: Icons.system_update,
                  title: '检查已安装应用更新',
                  subtitle: '在应用列表中显示已安装应用的更新入口',
                  boxKey: SettingsBoxKey.checkUpdate,
                  defaultValue: true,
                ),
            ]),
            ExpressiveListSection(children: [
              Obx(
                () => ListTile(
                  title: const Text('清理缓存'),
                  subtitle: _settingsController.cacheSize.value.isNotEmpty
                      ? Text(_settingsController.cacheSize.value)
                      : null,
                  leading: const Icon(Icons.cleaning_services_outlined),
                  onTap: () async {
                    await _settingsController.getCacheSize();
                    if (context.mounted) {
                      showDialog<void>(
                        context: context,
                        builder: (context) => ClearDialog(
                          cacheSize: _settingsController.cacheSize.value,
                          onClearCache: () async {
                            if (await CacheManage().clearCacheAll()) {
                              _settingsController.getCacheSize();
                            }
                          },
                        ),
                      );
                    }
                  },
                ),
              )
            ]),
          ],
        SettingsSection.protocol => [
            ExpressiveListSection(children: [
              if (McpService.supported)
                ListTile(
                  leading: const Icon(Icons.hub_outlined),
                  title: const Text('MCP 服务'),
                  subtitle: const Text('供 AI 客户端搜索与只读浏览'),
                  onTap: () => Get.to(() => const McpPage()),
                ),
              ListTile(
                leading: const Icon(Icons.smartphone),
                title: const Text('设备标识'),
                subtitle: const Text('自动获取 · 减少重复人机验证（可手动导入）'),
                onTap: () => Get.to(() => const DeviceIdentityPage()),
              ),
              ListTile(
                leading: const Icon(Icons.developer_mode),
                title: const Text('协议参数'),
                subtitle: const Text('配置客户端版本、设备与请求参数'),
                onTap: () => Get.toNamed('/params'),
              ),
            ]),
          ],
      };
  @override
  Widget build(BuildContext context) {
    final body = KeyboardScrollRegion(
        child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                    key: PageStorageKey(widget.section),
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    children: [
                      if (widget.embedded)
                        ItemTitle(title: widget.section.title),
                      ..._items(context)
                    ]))));
    return widget.embedded
        ? body
        : Scaffold(
            appBar: AppBar(title: Text(widget.section.title)),
            body: SafeArea(top: false, child: body));
  }
}

class SettingsController {
  final RxString cacheSize = ''.obs;
  Future<void> getCacheSize() async {
    cacheSize.value = await CacheManage().loadApplicationCache();
  }
}
