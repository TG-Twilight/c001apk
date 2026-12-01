import 'package:c001apk_flutter/components/adaptive_card_list.dart';
import 'package:c001apk_flutter/components/collapsible_height.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> phone(WidgetTester tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 800);
  }

  testWidgets('a rebuilt card above the viewport does not move visible cards',
      (tester) async {
    await phone(tester);
    final builds = <int, int>{};
    // Card 2 comes back 100 px shorter after it is recreated.
    Widget card(BuildContext _, int i) {
      final n = builds[i] = (builds[i] ?? 0) + 1;
      return SizedBox(
          key: ValueKey('card-$i'), height: i == 2 && n > 1 ? 200 : 300);
    }

    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AdaptiveCardList(
                controller: controller, itemCount: 40, itemBuilder: card))));
    controller.jumpTo(4000);
    await tester.pump();
    expect(find.byKey(const ValueKey('card-2'), skipOffstage: false),
        findsNothing);

    // Scroll back in small steps; whenever card 3 is visible it must follow
    // the scroll delta exactly, even when card 2 is recreated above it.
    double? lastTop;
    for (var offset = controller.offset; offset > 700; offset -= 40) {
      controller.jumpTo(offset);
      await tester.pump();
      final finder = find.byKey(const ValueKey('card-3'));
      if (finder.evaluate().isEmpty) continue;
      final top = tester.getTopLeft(finder).dy;
      if (lastTop != null) expect(top - lastTop, closeTo(40, 0.01));
      lastTop = top;
    }
    expect(lastTop, isNotNull);
    expect(builds[2], greaterThan(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a recreated folded body keeps its toggle in the first frame',
      (tester) async {
    await phone(tester);
    Widget body() => const CollapsibleHeight(
        key: ValueKey('fold-1'),
        maxHeight: 100,
        child: SizedBox(height: 300, width: 200));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: body())));
    await tester.pump();
    expect(find.text('展开'), findsOneWidget);
    final height = tester.getSize(find.byType(CollapsibleHeight)).height;

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: body())));
    // No extra frame: the recreated widget already has its final height.
    expect(find.text('展开'), findsOneWidget);
    expect(tester.getSize(find.byType(CollapsibleHeight)).height, height);

    await tester.tap(find.text('展开'));
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: body())));
    expect(find.text('收起'), findsOneWidget);
  });
}
