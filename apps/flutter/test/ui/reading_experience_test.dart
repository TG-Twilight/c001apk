import 'package:c001apk_flutter/components/adaptive_reading_pane.dart';
import 'package:c001apk_flutter/components/feed_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('body shifts left only as far as the supporting pane needs',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
        home: Row(children: [
      const SizedBox(width: 80),
      Expanded(
          child: AdaptiveReadingPane(
        detailBuilder: (_, id, close) => const Material(
            key: ValueKey('centered-article'), child: Text('正文')),
        child: Material(
            key: const ValueKey('aux-list'),
            child: Builder(
                builder: (context) => Column(children: [
                      TextButton(
                          onPressed: () => FeedNavigation.open(context, '1'),
                          child: const Text('打开')),
                      const Text('辅助列表'),
                    ]))),
      )),
    ])));
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    final body = tester.getRect(find.byKey(const ValueKey('centered-article')));
    final support = tester.getRect(find.byKey(const ValueKey('aux-list')));
    expect(find.text('辅助列表').hitTestable(), findsOneWidget);
    expect(support.left - body.right, closeTo(ReadingGeometry.gap, 1));
    // Too narrow to center the body: the supporting pane ends at the margin
    // of the area right of the navigation, not the window.
    expect(support.right, closeTo(1280 - 24, 1));
    expect(support.width, 320);
    expect(body.top, greaterThan(0));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('wide windows center the body itself', (tester) async {
    for (final size in [const Size(1920, 1000), const Size(2560, 1400)]) {
      final geometry = ReadingGeometry.compute(
          size: size, padding: EdgeInsets.zero, scale: 1, wantSupport: true);
      expect(geometry.showSupport, isTrue);
      expect(geometry.body.center.dx, closeTo(size.width / 2, .1));
      expect(geometry.support.width, 360);
      expect(geometry.support.left - geometry.body.right, ReadingGeometry.gap);
      expect(geometry.support.right, lessThanOrEqualTo(size.width - 24));
    }
    final hidden = ReadingGeometry.compute(
        size: const Size(1280, 900),
        padding: EdgeInsets.zero,
        scale: 1,
        wantSupport: false);
    expect(hidden.body.center.dx, closeTo(640, .1));
  });

  Future<void> open(WidgetTester tester, {double width = 1320}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: AdaptiveReadingPane(
        detailBuilder: (_, id, close) => Scaffold(
          key: ValueKey('detail-$id'),
          appBar: AppBar(leading: BackButton(onPressed: close), actions: [
            Builder(
                builder: (context) => IconButton(
                    tooltip: '切换辅助栏',
                    onPressed:
                        ReadingPaneControls.maybeOf(context)?.onToggleSupport,
                    icon: const Icon(Icons.view_sidebar_outlined))),
          ]),
          body: ListView(children: [
            for (var i = 0; i < 80; i++)
              SizedBox(height: 80, child: Text('正文 $id-$i')),
          ]),
        ),
        child: Material(
            child: Builder(
                builder: (context) => ListView(
                      children: [
                        for (var i = 0; i < 80; i++)
                          ListTile(
                              title: Text('动态 $i'),
                              onTap: () => FeedNavigation.open(context, '$i')),
                      ],
                    ))),
      ),
    ));
    await tester.tap(find.text('动态 0'));
    await tester.pumpAndSettle();
  }

  testWidgets('reading keeps a readable width beside the supporting pane',
      (tester) async {
    await open(tester);
    final detail = tester.getRect(find.byKey(const ValueKey('detail-0')));
    expect(detail.width, 700);
    final feed = tester.getRect(find.text('动态 1'));
    expect(feed.left, greaterThan(detail.right + ReadingGeometry.gap - 1));
    expect(feed.right, lessThanOrEqualTo(1320));
  });

  testWidgets('hiding the supporting pane keeps reading position and resizing',
      (tester) async {
    await open(tester);
    final reading = find.descendant(
        of: find.byKey(const ValueKey('detail-0')),
        matching: find.byType(ListView));
    await tester.drag(reading, const Offset(0, -400));
    await tester.pumpAndSettle();
    final before = tester.getTopLeft(find.text('正文 0-8')).dy;
    await tester.tap(find.byTooltip('收起辅助栏'));
    await tester.pumpAndSettle();
    expect(find.text('动态 1').hitTestable(), findsNothing);
    expect(tester.getTopLeft(find.text('正文 0-8')).dy, closeTo(before, 1));
    // A lone body pane is centered in the content area.
    final alone = tester.getRect(find.byKey(const ValueKey('detail-0')));
    expect(alone.center.dx, closeTo(660, 1));
    tester.view.physicalSize = const Size(1600, 900);
    await tester.pumpAndSettle();
    expect(find.text('动态 1').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('切换辅助栏'));
    await tester.pumpAndSettle();
    expect(find.text('动态 1').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('正文 0-8')).dy, closeTo(before, 1));
  });

  testWidgets(
      '1164dp tablet landscape keeps the feed beside the article with a rail',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1164, 777);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Row(children: [
        const SizedBox(width: 144),
        Expanded(
            child: AdaptiveReadingPane(
          detailBuilder: (_, id, close) => Material(
              key: const ValueKey('tablet-detail'),
              child: Builder(
                  builder: (context) => TextButton(
                      onPressed:
                          ReadingPaneControls.maybeOf(context)?.onToggleSupport,
                      child: const Text('切换辅助栏')))),
          child: Material(
              child: Builder(
                  builder: (context) => ListView(
                        children: [
                          TextButton(
                              onPressed: () =>
                                  FeedNavigation.open(context, '1'),
                              child: const Text('打开动态')),
                          const Text('信息流'),
                        ],
                      ))),
        )),
      ]),
    ));
    await tester.tap(find.text('打开动态'));
    await tester.pumpAndSettle();
    final detail = tester.getRect(find.byKey(const ValueKey('tablet-detail')));
    expect(find.text('信息流').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('信息流')).left, greaterThan(detail.right));
    expect(detail.width, greaterThanOrEqualTo(600));
    await tester.tap(find.byTooltip('收起辅助栏'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1600, 900);
    await tester.pumpAndSettle();
    expect(find.text('信息流').hitTestable(), findsNothing);
    await tester.tap(find.text('切换辅助栏'));
    await tester.pumpAndSettle();
    expect(find.text('信息流').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'medium width collapses the supporting pane and narrow windows go flat',
      (tester) async {
    await open(tester, width: 800);
    final detail = tester.getRect(find.byKey(const ValueKey('detail-0')));
    expect(detail.width, 700);
    expect(detail.center.dx, closeTo(400, 1));
    expect(find.text('动态 1').hitTestable(), findsNothing);
    expect(find.byTooltip('收起辅助栏'), findsNothing);
    tester.view.physicalSize = const Size(400, 800);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('detail-0'))),
        const Rect.fromLTWH(0, 0, 400, 800));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('动态 1').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
