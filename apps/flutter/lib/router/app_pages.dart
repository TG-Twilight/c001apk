import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'page_transitions.dart';
import '../components/feed_reading_pane.dart';
import '../components/adaptive_reading_pane.dart';
import '../components/onboarding_gate.dart';
import '../logic/onboarding/onboarding_state.dart';
import '../pages/onboarding/onboarding_page.dart';

import '../pages/app/app_page.dart';
import '../pages/accounts/accounts_page.dart';
import '../pages/settings/settings_page.dart';
import '../pages/blacklist/black_list_page.dart';
import '../pages/carousel/carousel_page.dart';
import '../pages/chat/chat_page.dart';
import '../pages/coolpic/coolpic_page.dart';
import '../pages/dyh/dyh_page.dart';
import '../pages/event/event_page.dart';
import '../pages/feed/feed_page.dart';
import '../pages/ffflist/ffflist_page.dart';
import '../pages/history/history_page.dart';
import '../pages/home/app/update/app_update_page.dart';
import '../pages/login/login_page.dart';
import '../pages/main/main_page.dart';
import '../pages/noitfication/notification_page.dart';
import '../pages/others/copy_page.dart';
import '../pages/others/imageview_page.dart';
import '../pages/search/search_page.dart';
import '../pages/search/search_result_page.dart';
import '../pages/settings/about_page.dart';
import '../pages/settings/params_page.dart';
import '../pages/topic/topic_page.dart';
import '../pages/user/user_page.dart';
import '../pages/webview/webview_page.dart';

class AppPages {
  static bool canReplay(String name) {
    final path = Uri.tryParse(name)?.path;
    if (path == null ||
        const {'/login', '/chat', '/webview', '/accounts', '/onboarding'}
            .contains(path)) return false;
    final parts = path.split('/');
    return getPages.any((page) {
      final pattern = page.name.split('/');
      return pattern.length == parts.length &&
          List.generate(parts.length,
                  (i) => pattern[i].startsWith(':') || pattern[i] == parts[i])
              .every((match) => match);
    });
  }

  static GetPage _getPage({
    required String name,
    required Widget Function() page,
  }) {
    return GetPage(
      name: name,
      page: () => const {
        '/searchResult',
        '/u/:uid',
        '/t/:tag',
        '/product/:id',
        '/history',
        '/ffflist',
        '/coolpic',
        '/dyh',
        '/carousel',
        '/apk/:packageName',
      }.contains(name)
          ? FeedReadingPane(child: page())
          : page(),
      transition: Transition.native,
      customTransition: AppPageTransition(),
      transitionDuration: const Duration(milliseconds: 450),
    );
  }

  static final List<GetPage> getPages = [
    _getPage(name: '/settings', page: () => const SettingsPage()),
    _getPage(name: '/accounts', page: () => const AccountsPage()),
    _getPage(
        name: '/onboarding',
        page: () => OnboardingPage(state: OnboardingState.current!)),
    _getPage(
      name: '/',
      page: () {
        final state = OnboardingState.current;
        if (state == null) return const MainPage();
        return OnboardingGate(
            state: state,
            mainBuilder: (_) => const MainPage(),
            onboardingBuilder: (_) =>
                OnboardingPage(state: state, initial: true));
      },
    ),
    _getPage(
      name: '/params',
      page: () => const ParamsPage(),
    ),
    _getPage(
      name: '/about',
      page: () => const AboutPage(),
    ),
    _getPage(
      name: '/copy',
      page: () => const CopyPage(),
    ),
    _getPage(
      name: '/feed/:id',
      page: () => const ReadingContentFrame(child: FeedPage()),
    ),
    _getPage(
      name: '/event/:id',
      page: () => const EventPage(),
    ),
    _getPage(
      name: '/u/:uid',
      page: () => const UserPage(),
    ),
    _getPage(
      name: '/apk/:packageName',
      page: () => const AppPage(),
    ),
    _getPage(
      name: '/search',
      page: () => const SearchPage(),
    ),
    _getPage(
      name: '/searchResult',
      page: () => const SearchResultPage(),
    ),
    _getPage(
      name: '/t/:tag',
      page: () => const TopicPage(),
    ),
    _getPage(
      name: '/product/:id',
      page: () => const TopicPage(),
    ),
    _getPage(
      name: '/webview',
      page: () => const WebviewPage(),
    ),
    _getPage(
      name: '/appUpdate',
      page: () => const AppUpdatePage(),
    ),
    _getPage(
      name: '/carousel',
      page: () => const CarouselPage(),
    ),
    _getPage(
      name: '/dyh',
      page: () => const DyhPage(),
    ),
    _getPage(
      name: '/coolpic',
      page: () => const CoolpicPage(),
    ),
    // The viewer returns through its Hero image, so a full page transition
    // adds nothing. A committed back gesture blocks touches on every route
    // until the reverse animation ends; keep that window short (#45).
    GetPage(
      name: '/imageview',
      page: () => const ImageViewPage(),
      transition: Transition.native,
      customTransition: ImageViewerTransition(),
      transitionDuration: ImageViewerTransition.duration,
    ),
    _getPage(
      name: '/login',
      page: () => const LoginPage(),
    ),
    _getPage(
      name: '/notification',
      page: () => const NotificationPage(),
    ),
    _getPage(
      name: '/ffflist',
      page: () => const FFFListPage(),
    ),
    _getPage(
      name: '/history',
      page: () => const HistoryPage(),
    ),
    _getPage(
      name: '/blacklist',
      page: () => const BlackListPage(),
    ),
    _getPage(
      name: '/chat',
      page: () => const ChatPage(),
    ),
  ];
}
