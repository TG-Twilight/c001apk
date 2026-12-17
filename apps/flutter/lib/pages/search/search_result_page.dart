// ignore_for_file: constant_identifier_names

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../pages/home/return_top_controller.dart';
import '../../pages/search/search_order_controller.dart';
import '../../pages/search/search_result_content.dart';
import '../../utils/device_util.dart';
import '../../utils/extensions.dart';
import '../../components/tab_change_announcer.dart';

enum SearchContentType {
  FEED,
  APP,
  GAME,
  TOPIC,
  PRODUCT,
  USER;

  String get label => switch (this) {
        SearchContentType.FEED => '动态',
        SearchContentType.APP => '应用',
        SearchContentType.GAME => '游戏',
        SearchContentType.TOPIC => '话题',
        SearchContentType.PRODUCT => '数码',
        SearchContentType.USER => '用户',
      };
}

enum SearchMenuType {
  Type,
  Sort;

  String get label => switch (this) {
        SearchMenuType.Type => '内容类型',
        SearchMenuType.Sort => '排序方式',
      };
}

enum SearchType {
  ALL,
  FEED,
  ARTICLE,
  COOLPIC,
  COMMENT,
  RATING,
  ANSWER,
  QUESTION,
  VOTE;

  String get label => switch (this) {
        SearchType.ALL => '全部',
        SearchType.FEED => '动态',
        SearchType.ARTICLE => '文章',
        SearchType.COOLPIC => '酷图',
        SearchType.COMMENT => '评论',
        SearchType.RATING => '评分',
        SearchType.ANSWER => '回答',
        SearchType.QUESTION => '问答',
        SearchType.VOTE => '投票',
      };
}

enum SearchSortType {
  DATELINE,
  DEFAULT,
  HOT,
  REPLY,
  STRICT;

  String get label => switch (this) {
        SearchSortType.DATELINE => '最新发布',
        SearchSortType.DEFAULT => '默认',
        SearchSortType.HOT => '热门',
        SearchSortType.REPLY => '最新回复',
        SearchSortType.STRICT => '精确匹配',
      };
}

class SearchResultPage extends StatefulWidget {
  const SearchResultPage({super.key});

  @override
  State<SearchResultPage> createState() => _SearchResultPageState();
}

class _SearchResultPageState extends State<SearchResultPage>
    with TickerProviderStateMixin {
  final String _keyword = Get.parameters['keyword'] ?? '';
  final String? _title = Get.parameters['title'];
  final String? _pageType = Get.parameters['pageType'];
  final String? _pageParam = Get.parameters['pageParam'];

  late final TabController _tabController;
  final _shouldShowActionsStream = StreamController<bool>();

  late ReturnTopController _pageScrollController;
  late SearchOrderController _searchOrderController;

  late final String _random = DeviceUtil.randHexString(8);

  @override
  void initState() {
    super.initState();

    _pageScrollController = Get.put(ReturnTopController(),
        tag: '$_keyword$_title$_pageType$_pageParam$_random');
    _searchOrderController = Get.put(SearchOrderController(),
        tag: '$_keyword$_title$_pageType$_pageParam$_random');

    _tabController = TabController(
      vsync: this,
      length: _title.isNullOrEmpty ? SearchContentType.values.length : 1,
    );
    _tabController.addListener(() {
      _shouldShowActionsStream.add(_tabController.index == 0);
    });
  }

  @override
  void dispose() {
    _shouldShowActionsStream.close();
    _tabController.removeListener(() {});
    _tabController.dispose();
    Get.delete<ReturnTopController>(
      tag: '$_keyword$_title$_pageType$_pageParam$_random',
    );
    Get.delete<SearchOrderController>(
      tag: '$_keyword$_title$_pageType$_pageParam$_random',
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        surfaceTintColor: Colors.transparent,
        title: GestureDetector(
          onTap: () => Get.back(),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _keyword,
              style: const TextStyle(fontSize: 18),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: !_title.isNullOrEmpty
                ? Text(
                    '${switch (_pageType) {
                      'user' => '用户',
                      'apk' => '应用',
                      'tag' => '话题',
                      'product_phone' => '数码',
                      _ => '范围',
                    }}：$_title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : null,
          ),
        ),
        actions: [
          StreamBuilder(
            initialData: true,
            stream: _shouldShowActionsStream.stream,
            builder: (_, snapshot) => snapshot.data == true
                ? PopupMenuButton(
                    onSelected: (SearchMenuType item) {
                      switch (item) {
                        case SearchMenuType.Type:
                          _showPopupMenu(isSearchType: true);
                          break;
                        case SearchMenuType.Sort:
                          _showPopupMenu(isSearchSortType: true);
                          break;
                      }
                    },
                    itemBuilder: (context) => SearchMenuType.values
                        .map((item) => PopupMenuItem<SearchMenuType>(
                              value: item,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 1,
                                    child: Text(item.label),
                                  ),
                                  const Icon(Icons.arrow_right)
                                ],
                              ),
                            ))
                        .toList(),
                  )
                : const SizedBox.shrink(),
          )
        ],
        bottom: _title.isNullOrEmpty
            ? TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                controller: _tabController,
                tabs: SearchContentType.values
                    .map((type) => Tab(
                          text: type.label,
                        ))
                    .toList(),
                onTap: (index) {
                  if (!_tabController.indexIsChanging) {
                    _pageScrollController.setIndex(index);
                  }
                },
              )
            : const PreferredSize(
                preferredSize: Size.zero,
                child: Divider(height: 1),
              ),
      ),
      body: TabChangeAnnouncer(
          controller: _tabController,
          labels: _title.isNullOrEmpty
              ? SearchContentType.values.map((type) => type.label).toList()
              : const [],
          child: TabBarView(
            controller: _tabController,
            children: _title.isNullOrEmpty
                ? SearchContentType.values
                    .map((type) => SearchResultContent(
                          random: _random,
                          searchContentType: type,
                          keyword: _keyword,
                          title: _title,
                          pageType: _pageType,
                          pageParam: _pageParam,
                        ))
                    .toList()
                : [
                    SearchResultContent(
                      random: _random,
                      searchContentType: SearchContentType.FEED,
                      keyword: _keyword,
                      title: _title,
                      pageType: _pageType,
                      pageParam: _pageParam,
                    )
                  ],
          )),
    );
  }

  void _showPopupMenu({
    bool isSearchType = false,
    bool isSearchSortType = false,
  }) async {
    final screenSize = MediaQuery.of(context).size;
    await showMenu(
      initialValue: isSearchType
          ? _searchOrderController.searchType.value
          : isSearchSortType
              ? _searchOrderController.searchSortType.value
              : null,
      context: context,
      position:
          RelativeRect.fromLTRB(screenSize.width, 0, 0, screenSize.height),
      items: isSearchType
          ? SearchType.values
              .map(
                  (type) => PopupMenuItem(value: type, child: Text(type.label)))
              .toList()
          : SearchSortType.values
              .map(
                  (type) => PopupMenuItem(value: type, child: Text(type.label)))
              .toList(),
      elevation: 8.0,
    ).then((value) {
      if (value != null) {
        if (value is SearchType) {
          _searchOrderController.setSearchType(value);
        }
        if (value is SearchSortType) {
          _searchOrderController.setSearchSortType(value);
        }
      }
    });
  }
}
