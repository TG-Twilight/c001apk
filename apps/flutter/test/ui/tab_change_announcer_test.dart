import 'package:c001apk_flutter/components/tab_change_announcer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<List<String>> run(WidgetTester tester,
      {required bool accessible,
      required Future<void> Function(TabController) act}) async {
    final announced = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
        SystemChannels.accessibility, (message) async {
      final data = (message as Map)['data'] as Map;
      if (message['type'] == 'announce') announced.add(data['message']);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler(SystemChannels.accessibility, null));
    final controller = TabController(length: 3, vsync: tester);
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(accessibleNavigation: accessible),
        child: Scaffold(
          body: TabChangeAnnouncer(
            controller: controller,
            labels: const ['动态', '应用', '热门'],
            child: TabBarView(controller: controller, children: const [
              Text('a'),
              Text('b'),
              Text('c'),
            ]),
          ),
        ),
      ),
    ));
    await act(controller);
    await tester.pumpAndSettle();
    return announced;
  }

  testWidgets('swiping to another tab announces its name', (tester) async {
    final announced = await run(tester, accessible: true, act: (_) async {
      await tester.fling(find.text('a'), const Offset(-400, 0), 1000);
    });
    expect(announced, ['应用，标签 2/3']);
  });

  testWidgets('tapping a tab is left to the screen reader', (tester) async {
    final announced = await run(tester,
        accessible: true, act: (controller) async => controller.animateTo(2));
    expect(announced, isEmpty);
  });

  testWidgets('no screen reader, no announcement', (tester) async {
    final announced = await run(tester, accessible: false, act: (_) async {
      await tester.fling(find.text('a'), const Offset(-400, 0), 1000);
    });
    expect(announced, isEmpty);
  });
}
