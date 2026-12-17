import 'package:flutter/material.dart' hide SearchController;
import 'package:get/get.dart';

import '../../components/common_body.dart';
import '../../logic/state/loading_state.dart';
import '../../pages/home/return_top_controller.dart';
import '../../pages/topic/topic_content_controller.dart';
import '../../pages/topic/topic_order_controller.dart';
import '../../pages/topic/topic_page.dart' show TopicSortType, topicSortRequest;

class TopicContent extends StatefulWidget {
  const TopicContent({
    super.key,
    required this.random,
    required this.tag,
    required this.id,
    required this.index,
    required this.entityType,
    required this.url,
    required this.title,
  });

  final String random;
  final String? tag;
  final String? id;
  final int index;
  final String entityType;
  final String url;
  final String title;

  @override
  State<TopicContent> createState() => _TopicContentState();
}

class _TopicContentState extends State<TopicContent>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final _topicOrderController = Get.find<TopicOrderController>(
      tag: (widget.tag ?? widget.id!) + widget.random);

  late final _topicController = Get.put(
    _createController(),
    tag: widget.url + widget.title + widget.random,
  );

  /// The controller loads as soon as it is registered, so a remembered sort
  /// has to be part of its first request (#56).
  TopicContentController _createController() {
    final type = _topicOrderController.topicSortType.value;
    final request = type == TopicSortType.DEFAULT ? null : _sortRequest(type);
    return TopicContentController(
      url: request?.url ?? widget.url,
      title: request?.title ?? widget.title,
    );
  }

  @override
  void dispose() {
    _topicController.scrollController?.dispose();
    Get.delete<TopicContentController>(
      tag: widget.url + widget.title + widget.random,
    );
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    _topicController.refreshKey = GlobalKey<RefreshIndicatorState>();
    _topicController.scrollController = ScrollController();
    _topicController.returnTopController = Get.find<ReturnTopController>(
        tag: (widget.tag ?? widget.id!) + widget.random);

    _topicController.returnTopController?.index.listen((index) {
      if (index == widget.index) {
        _topicController.animateToTop();
      }
    });

    if (_sortRequest(TopicSortType.DEFAULT) != null) {
      _topicOrderController.topicSortType.listen((type) {
        final request = _sortRequest(type)!;
        _topicController.url = request.url;
        _topicController.title = request.title;
        _reloadForSort();
      });
    }
  }

  ({String url, String title})? _sortRequest(TopicSortType type) =>
      topicSortRequest(
        type: type,
        entityType: widget.entityType,
        id: widget.id,
        url: widget.url,
        title: widget.title,
      );

  void _reloadForSort() {
    if (_topicController.loadingState.value is Success) {
      _topicController.animateToTop();
    } else {
      _topicController.setLoadingState(LoadingState.loading());
      _topicController.onGetData();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return commonBody(_topicController);
  }
}
