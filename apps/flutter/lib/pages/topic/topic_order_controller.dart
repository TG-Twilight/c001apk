import 'package:get/get.dart';

import '../../pages/topic/topic_page.dart' show TopicSortType;
import '../../utils/storage_util.dart';

class TopicOrderController extends GetxController {
  Rx<TopicSortType> topicSortType =
      (TopicSortType.values.asNameMap()[GStorage.topicSortType] ??
              TopicSortType.DEFAULT)
          .obs;

  void setTopicSortType(TopicSortType topicSortType) {
    this.topicSortType.value = topicSortType;
    GStorage.setTopicSortType(topicSortType.name);
  }
}
