import 'dart:typed_data';

import 'package:c001apk_flutter/components/cards/app_update_card.dart';
import 'package:c001apk_flutter/components/cards/user_info_card.dart';
import 'package:c001apk_flutter/components/collapsible_height.dart';
import 'package:c001apk_flutter/components/expressive_refresh_indicator.dart';
import 'package:c001apk_flutter/logic/app_update_ignore.dart';
import 'package:c001apk_flutter/logic/model/check_update/datum.dart' as update;
import 'package:c001apk_flutter/logic/model/feed/datum.dart';
import 'package:c001apk_flutter/logic/network/request.dart';
import 'package:c001apk_flutter/pages/home/return_top_controller.dart';
import 'package:c001apk_flutter/pages/topic/topic_content.dart';
import 'package:c001apk_flutter/pages/topic/topic_content_controller.dart';
import 'package:c001apk_flutter/pages/topic/topic_order_controller.dart';
import 'package:c001apk_flutter/pages/topic/topic_page.dart';
import 'package:c001apk_flutter/utils/storage_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:hive/hive.dart';

class _EmptyAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancel) async =>
      ResponseBody.fromString('{"data":[]}', 200, headers: {
        Headers.contentTypeHeader: ['application/json']
      });
  @override
  void close({bool force = false}) {}
}

void main() {
  setUpAll(() async {
    // In memory: widget tests write settings without waiting for disk I/O.
    GStorage.settings = await Hive.openBox('settings', bytes: Uint8List(0));
    Request();
    Request.dio.httpClientAdapter = _EmptyAdapter();
  });

  group('topic sort (#56)', () {
    test('only discussion tabs are sortable', () {
      ({String url, String title})? request(String title, String url) =>
          topicSortRequest(
              type: TopicSortType.DATELINE,
              entityType: 'product',
              id: '9',
              url: url,
              title: title);
      expect(request('讨论', '/x')!.url, contains('listType=dateline_desc'));
      expect(request('参数', '/x'), isNull);
      expect(request('讨论', '/topic/tagFeedList?id=1')!.url,
          endsWith('&sortField=dateline_desc'));
    });

    testWidgets('a remembered sort is used by the first request',
        (tester) async {
      await tester.runAsync(() async {
        TopicOrderController().setTopicSortType(TopicSortType.DATELINE);
      });
      final order = Get.put(TopicOrderController(), tag: 'tr');
      expect(order.topicSortType.value, TopicSortType.DATELINE);
      Get.put(ReturnTopController(), tag: 'tr');
      const url = '/topic/tagFeedList?id=1';
      await tester.pumpWidget(const GetMaterialApp(
          home: Scaffold(
              body: TopicContent(
                  random: 'r',
                  tag: 't',
                  id: '1',
                  index: 0,
                  entityType: 'topic',
                  url: url,
                  title: '讨论'))));
      expect(Get.find<TopicContentController>(tag: '$url讨论r').url,
          '$url&sortField=dateline_desc');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgets('slightly long feeds stay whole (#49)', (tester) async {
    Widget host(double height) => MaterialApp(
        home: Align(
            alignment: Alignment.topLeft,
            child: CollapsibleHeight(
                maxHeight: 80,
                foldAbove: 120,
                child: SizedBox(width: 200, height: height))));
    await tester.pumpWidget(host(119));
    await tester.pump();
    expect(find.text('展开'), findsNothing);
    expect(tester.getSize(find.byType(CollapsibleHeight)).height, 119);
    await tester.pumpWidget(host(121));
    await tester.pump();
    expect(find.text('展开'), findsOneWidget);
  });

  testWidgets('profile shows the bio only when present (#51)', (tester) async {
    Widget host(String? bio) => MaterialApp(
        home: Scaffold(
            body: UserInfoCard(
                data: Datum(uid: 42, username: '合成用户', logintime: 0, bio: bio),
                onFollow: (_, __) {})));
    await tester.pumpWidget(host(' 合成简介 '));
    expect(find.text('合成简介'), findsOneWidget);
    await tester.pumpWidget(host(' '));
    expect(find.text('合成简介'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  group('pull to refresh (#51)', () {
    Future<int> pull(WidgetTester tester, double distance) async {
      var refreshes = 0;
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: ExpressiveRefreshIndicator(
                  onRefresh: () async => refreshes++,
                  child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics()),
                      children: [
                        for (var i = 0; i < 60; i++) Text('内容 $i')
                      ])))));
      final gesture = await tester.startGesture(const Offset(300, 100));
      await gesture.moveBy(const Offset(0, 30));
      for (var moved = 0.0; moved < distance; moved += 10) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(
          find.byKey(const ValueKey('pulling')).evaluate().isNotEmpty ||
              find.byKey(const ValueKey('refreshing')).evaluate().isNotEmpty,
          isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pulling')), findsNothing);
      expect(find.byKey(const ValueKey('refreshing')), findsNothing);
      return refreshes;
    }

    testWidgets('a normal pull refreshes once',
        (tester) async => expect(await pull(tester, 190), 1));
    testWidgets('a short pull only shows progress',
        (tester) async => expect(await pull(tester, 60), 0));
  });

  testWidgets('app updates can be ignored and restored (#55)', (tester) async {
    await tester.runAsync(() => AppUpdateIgnore.ignore('a.b', 10));
    expect(AppUpdateIgnore.contains('a.b', 10), isTrue);
    expect(AppUpdateIgnore.contains('a.b', 11), isFalse);
    expect(AppUpdateIgnore.contains('other', 10), isFalse);
    await tester
        .runAsync(() => AppUpdateIgnore.ignore('a.b', AppUpdateIgnore.always));
    expect(AppUpdateIgnore.contains('a.b', 99), isTrue);
    await tester.runAsync(() => AppUpdateIgnore.restore('a.b'));
    expect(AppUpdateIgnore.contains('a.b', 10), isFalse);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AppUpdateCard(
                data: update.Datum(
                    title: '合成应用', packageName: 'a.b', apkversioncode: 10),
                versionName: '1',
                versionCode: '9'))));
    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('永久忽略更新'), findsOneWidget);
    await tester.tap(find.text('忽略此版本'));
    await tester.pumpAndSettle();
    expect(AppUpdateIgnore.contains('a.b', 10), isTrue);
  });
}
