import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:c001apk_flutter/logic/mcp/mcp_server.dart';
import 'package:c001apk_flutter/logic/mcp/coolapk_reader.dart';
import 'package:c001apk_flutter/logic/network/request.dart';
import 'package:c001apk_flutter/utils/storage_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _Api implements HttpClientAdapter {
  Json body = {};
  Json? discussion;
  final calls = <RequestOptions>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancel) async {
    calls.add(options);
    final response =
        options.uri.path == '/v6/page/dataList' ? discussion : body;
    return ResponseBody.fromString(jsonEncode(response), 200, headers: {
      Headers.contentTypeHeader: ['application/json']
    });
  }

  @override
  void close({bool force = false}) {}
}

Json rpc(String method, [Json? params]) => {
      'jsonrpc': '2.0',
      'id': 1,
      'method': method,
      if (params != null) 'params': params
    };
Json call(String tool, Json args) =>
    rpc('tools/call', {'name': tool, 'arguments': args});

void main() {
  final key = 'a' * 43;
  test('authenticated HTTP lifecycle, origin, rotation and size limits',
      () async {
    final server =
        McpServer((_, __) async => (text: '好', failed: false), token: key);
    await server.start(0);
    addTearDown(server.stop);
    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    Future<(int, String)> send(Object body,
        {bool origin = false,
        String? version,
        String method = 'POST',
        String? auth}) async {
      final request = await client.openUrl(
          method, Uri.parse('http://127.0.0.1:${server.port}/mcp'));
      request.headers.contentType = ContentType.json;
      request.headers.set('Authorization', 'Bearer ${auth ?? key}');
      if (origin) request.headers.set('Origin', 'http://localhost');
      if (version != null) request.headers.set('MCP-Protocol-Version', version);
      if (method == 'POST') request.write(jsonEncode(body));
      final response = await request.close();
      return (response.statusCode, await utf8.decodeStream(response));
    }

    expect((await send({}, auth: 'bad')).$1, 401);
    expect((await send({}, origin: true)).$1, 403);
    expect((await send({}, method: 'GET')).$1, 405);
    expect((await send({}, version: 'invalid')).$1, 400);
    expect((await send('a' * 17000)).$1, 413);
    final init =
        await send(rpc('initialize', {'protocolVersion': '2025-06-18'}));
    expect(jsonDecode(init.$2)['result']['protocolVersion'], '2025-06-18');
    expect(
        (await send({'jsonrpc': '2.0', 'method': 'notifications/initialized'}))
            .$1,
        202);
    expect(jsonDecode((await send(rpc('tools/list'))).$2)['result']['tools'],
        hasLength(5));
    expect((await send(call('get_feed', {'id': '1'}))).$2, contains('好'));
    server.token = 'b' * 43;
    expect((await send(rpc('ping'))).$1, 401);
    expect((await send(rpc('ping'), auth: server.token)).$1, 200);
  });
  test('reject invalid input, writes, concurrent calls and bursts', () async {
    var count = 0;
    final pending = Completer<ToolResult>();
    final server = McpServer((_, __) {
      count++;
      return pending.future;
    }, token: key);
    for (final input in [
      call('write', {}),
      call('get_feed', {'id': '1&x'}),
      call('search', {'query': ' '}),
      call('search', {'query': 'ok', 'page': 51}),
      call('get_user', {'uid': '1', 'url': 'https://example.com'})
    ]) {
      expect((await server.dispatch(input))!['error']['code'], -32602);
    }
    expect(count, 0);
    final valid = call('get_topic', {'tag': '测试'});
    final first = server.dispatch(valid);
    expect((await server.dispatch(valid))!['result']['isError'], true);
    pending.complete((text: 'ok', failed: false));
    await first;
    expect((await server.dispatch(valid))!['result']['isError'], true);
    expect(count, 1);
  });
  group('Coolapk adapter', () {
    final api = _Api();
    setUpAll(() async {
      GStorage.settings = await Hive.openBox('settings', bytes: Uint8List(0));
      GStorage.blackList = await Hive.openBox('blackList', bytes: Uint8List(0));
      await GStorage.settings.put(SettingsBoxKey.versionCode, '12345');
      await GStorage.settings.put(SettingsBoxKey.xAppDevice, 'synthetic');
      await GStorage.blackList
          .put(BlackListBoxKey.userBlackList, <String>['42']);
      Request();
      Request.dio.httpClientAdapter = api;
    });
    test('only visible fields and filtered rows reach clients', () async {
      final row = {
        'id': 7,
        'uid': 3,
        'entityType': 'feed',
        'message': '正文',
        'token': 'secret'
      };
      api.body = {
        'data': [
          row,
          {...row, 'uid': 42, 'message': 'hidden'}
        ]
      };
      final search = await readCoolapk('search', {'query': '查询'});
      expect(search.text, contains('正文'));
      expect(search.text, isNot(contains('hidden')));
      api.body = {
        'data': {
          ...row,
          'forwardSourceFeed': {...row, 'uid': 42, 'message': 'hidden'}
        }
      };
      final feed = await readCoolapk('get_feed', {'id': '7'});
      expect(feed.text, contains('/feed/7'));
      expect(feed.text, isNot(contains('hidden')));
      expect(feed.text, isNot(contains('secret')));
      api.body = {
        'data': [
          {...row, 'entityType': 'feed_reply'}
        ]
      };
      expect(
          (await readCoolapk('get_replies', {'id': '7'})).text, contains('正文'));
      api.body = {
        'data': {'uid': 3, 'bio': '简介'}
      };
      expect(
          (await readCoolapk('get_user', {'uid': '3'})).text, contains('简介'));
      api.body = {
        'data': {'id': 4, 'title': '话题名称'}
      };
      expect((await readCoolapk('get_topic', {'tag': '话题名称'})).text,
          contains('话题名称'));
      expect(
          api.calls.every((r) =>
              r.method == 'GET' &&
              !r.followRedirects &&
              r.extra['skipCaptcha'] == true &&
              r.extra['silentError'] == true),
          true);
    });
    test('topic uses only the discussion tab, respects filters and pagination',
        () async {
      api.body = {
        'data': {
          'id': 12,
          'title': '合成话题',
          'tabList': [
            {'url': '/v6/message/list'},
            {'url': 'https://example.org/topic/tagFeedList?id=12'},
            {'url': '/page?url=/topic/tagFeedList?id=12', 'title': '讨论'},
          ]
        }
      };
      api.discussion = {
        'data': [
          {'id': 1, 'uid': 3, 'entityType': 'feed', 'message': '公开讨论'},
          {'id': 2, 'uid': 42, 'entityType': 'feed', 'message': 'hidden'},
        ]
      };
      final before = api.calls.length;
      final result = await readCoolapk('get_topic', {'tag': '合成话题', 'page': 2});
      expect(api.calls.length, before + 2);
      expect(api.calls.last.queryParameters['url'],
          '/page?url=/topic/tagFeedList?id=12');
      expect(api.calls.last.queryParameters['page'], 2);
      expect(result.text, contains('公开讨论'));
      expect(result.text, isNot(contains('hidden')));
      await GStorage.blackList
          .put(BlackListBoxKey.topicBlackList, <String>['合成话题']);
      final blocked = await readCoolapk('get_topic', {'tag': '合成话题'});
      expect(api.calls.length, before + 3);
      expect(blocked.text, '没有可显示的内容');
    });
    test('captcha never prompts, retries, or falls back', () async {
      final before = api.calls.length;
      var prompted = false;
      Request().captchaVerifier = (_) async {
        prompted = true;
        return null;
      };
      api.body = {'messageStatus': 'err_request_captcha_v2'};
      final result = await readCoolapk('get_feed', {'id': '7'});
      expect(result.failed, true);
      expect(result.text, contains('验证'));
      expect(prompted, false);
      expect(api.calls.length, before + 1);
    });
  });
}
