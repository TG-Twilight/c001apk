import '../../utils/content_export.dart';
import '../../utils/global_data.dart';
import '../../utils/storage_util.dart';
import '../content_filter/content_filter_engine.dart';
import '../content_filter/content_filter_projection.dart';
import '../content_filter/content_filter_rule.dart';
import '../model/feed/datum.dart';
import '../network/network_repo.dart';
import '../state/loading_state.dart' as state;
import 'mcp_server.dart';

Future<ToolResult> readCoolapk(String name, Json args) async {
  final generation = GlobalData().sessionGeneration;
  final page = args['page'] as int? ?? 1;
  final id = args['id'] as String?;
  final result = await switch (name) {
    'search' => NetworkRepo.getSearch(
        background: true,
        type: switch (args['type']) {
          'topic' => 'feedTopic',
          'user' => 'user',
          _ => 'feed'
        },
        feedType: 'all',
        sort: 'default',
        searchValue: args['query'].trim(),
        isStrict: 0,
        pageType: null,
        pageParam: null,
        page: page,
        firstItem: null,
        lastItem: null),
    'get_feed' => NetworkRepo.getDataFromUrl(
        background: true, url: '/v6/feed/detail', data: {'id': id}),
    'get_replies' => NetworkRepo.getFeedReply(
        background: true,
        id: id!,
        listType: 'lastupdate_desc',
        page: page,
        firstItem: null,
        lastItem: null,
        discussMode: 1,
        feedType: 'feed',
        blockStatus: 0,
        fromFeedAuthor: 0),
    'get_user' => NetworkRepo.getDataFromUrl(
        background: true, url: '/v6/user/space', data: {'uid': args['uid']}),
    'get_topic' => NetworkRepo.getDataFromUrl(
        background: true,
        url: '/v6/topic/newTagDetail',
        data: {'tag': args['tag'].trim()}),
    _ => throw ArgumentError(),
  };
  if (generation != GlobalData().sessionGeneration) {
    return (text: '账号已切换，请重新查询', failed: true);
  }
  if (result is state.Error) return (text: result.errMsg, failed: true);
  final rows = <String>[];
  if (result is state.Success) {
    final data = result.response;
    final items = (data is List ? data : [data]).whereType<Datum>().toList();
    if (name == 'get_topic' && data is Datum) {
      data.entityType = 'topic';
      if (!_visible(data)) return (text: '没有可显示的内容', failed: false);
      // The topic page supplies the discussion tab. Only allow the known
      // relative tag endpoint, never a caller-supplied URL.
      final tab = data.tabList
          ?.where((t) =>
              RegExp(r'^/(?:page\?url=/)?(?:v6/)?topic/tagFeedList\?')
                  .hasMatch(t.url ?? ''))
          .firstOrNull;
      if (tab != null || data.tabList?.isNotEmpty == true) {
        final tag = data.title ?? (args['tag'] as String).trim();
        final discussion = tab == null
            ? await NetworkRepo.getSearch(
                background: true,
                type: 'feed',
                feedType: 'all',
                sort: 'default',
                searchValue: tag,
                isStrict: 0,
                pageType: 'tag',
                pageParam: tag,
                page: page,
                firstItem: null,
                lastItem: null)
            : await NetworkRepo.getDataList(
                background: true,
                url: tab.url!,
                title: tab.title ?? '讨论',
                subTitle: '',
                firstItem: null,
                lastItem: null,
                page: page);
        if (generation != GlobalData().sessionGeneration) {
          return (text: '账号已切换，请重新查询', failed: true);
        }
        if (discussion is state.Error) {
          return (text: discussion.errMsg, failed: true);
        }
        if (discussion is state.Success && discussion.response is List) {
          items.addAll((discussion.response as List)
              .whereType<Datum>()
              .where((d) => d.entityType == 'feed'));
        }
      }
    }
    for (final d in items) {
      final type = switch (name) {
        'get_feed' => 'feed',
        'get_user' => 'user',
        _ => d.entityType
      };
      if (!const {'user', 'feed', 'topic', 'feed_reply'}.contains(type)) {
        continue;
      }
      d.entityType = type;
      if (!_visible(d)) continue;
      final body = ContentFilterProjection.displayMessage(d);
      final uid = d.uid ?? (type == 'user' ? d.id : null);
      final author =
          '${d.username ?? d.userInfo?.username ?? '匿名用户'} (UID ${uid ?? '未知'})';
      switch (type) {
        case 'feed':
          if (name == 'get_feed') {
            d.message = body;
            rows.add(ExportDocument.fromFeed(d).markdown);
          } else {
            rows.add(
                '### 动态 ${d.id} · $author · 评论 ${d.replynum ?? d.commentnum ?? '未知'}\n${_plain(d.messageTitle ?? d.title)}\n${_plain(body)}');
          }
        case 'feed_reply':
          rows.add('### 评论 ${d.id} · $author\n${_plain(body)}');
        case 'user':
          rows.add('### $author\n${_plain(d.bio)}');
        case 'topic':
          rows.add(
              '### 话题 ${_plain(d.title)}\n${_plain(d.description ?? body)}');
      }
      if (rows.length >= 20) break;
    }
  }
  final output = rows.join('\n\n');
  if (output.isEmpty) return (text: '没有可显示的内容', failed: false);
  return (
    text: output.length > 40000
        ? '${String.fromCharCodes(output.runes.take(40000))}\n（内容已截断）'
        : output,
    failed: false
  );
}

String _plain(String? source) => String.fromCharCodes(
    visibleFilterText(source ?? '').trim().runes.take(800));

bool _visible(Datum d, [int depth = 0]) {
  if (ContentFilterProjection.match(d,
          scope: ContentFilterProjection.scopeOf(d) ?? FilterScope.feed) !=
      null) {
    return false;
  }
  if (d.entityType == 'topic' && GStorage.checkTopic(d.title ?? '')) {
    return false;
  }
  if (d.entityType == 'user' && GStorage.checkUser('${d.uid ?? d.id}')) {
    return false;
  }
  final forward = d.forwardSourceFeed;
  if (forward != null && depth < 3) {
    if (!_visible(forward, depth + 1)) {
      d.forwardSourceFeed = null;
    } else {
      forward.message = ContentFilterProjection.displayMessage(forward);
    }
  }
  return true;
}
