import '../../../logic/network/network_repo.dart';
import '../../../logic/state/loading_state.dart';
import '../../../pages/common/common_controller.dart';
import '../../../pages/home/home_page.dart' show TabType;
import '../../../utils/storage_util.dart';

class HomeFeedController extends CommonController {
  HomeFeedController({
    required this.tabType,
    required this.installTime,
    this.url,
    this.title,
  });

  final TabType tabType;
  final String installTime;
  int firstLaunch = 1;
  String? url;
  String? title;

  @override
  Future<LoadingState> customGetData() {
    return tabType == TabType.FEED
        ? NetworkRepo.getHomeFeed(
            page: page,
            firstLaunch: firstLaunch,
            installTime: installTime,
            firstItem: firstItem,
            lastItem: lastItem,
          )
        : NetworkRepo.getDataList(
            url: url!,
            title: title!,
            subTitle: '',
            firstItem: firstItem,
            lastItem: lastItem,
            page: page,
          );
  }

  @override
  void onInit() {
    super.onInit();
    // #44: the main feed can wait for the user instead of loading at launch.
    // The idle state reuses the tap-to-retry body, so tapping loads it.
    if (tabType == TabType.FEED && !GStorage.autoLoadHomeFeed) {
      setLoadingState(LoadingState.error('点击加载动态'));
      return;
    }
    onGetData();
  }
}
