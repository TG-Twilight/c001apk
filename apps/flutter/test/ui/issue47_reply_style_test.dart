import 'package:c001apk_flutter/components/expressive_button_group.dart';
import 'package:c001apk_flutter/components/expressive_list_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('reply segment uses the given feed card colour and corners',
      (tester) async {
    const card = Color(0xff372e2d);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
      body: Column(children: [
        ExpressiveListSegment(
            first: true, last: false, color: card, child: Text('第一条')),
        ExpressiveListSegment(
            first: false, last: true, color: card, child: Text('最后一条')),
      ]),
    )));
    Material segment(String text) => tester.widget<Material>(find
        .ancestor(of: find.text(text), matching: find.byType(Material))
        .first);
    BorderRadius radius(String text) =>
        (segment(text).shape! as RoundedRectangleBorder).borderRadius
            as BorderRadius;
    expect(segment('第一条').color, card);
    expect(radius('第一条').topLeft, const Radius.circular(28));
    expect(radius('第一条').bottomLeft, const Radius.circular(4));
    expect(radius('最后一条').topLeft, const Radius.circular(4));
    expect(radius('最后一条').bottomLeft, const Radius.circular(28));
  });

  testWidgets('button group selects one option and marks it selected',
      (tester) async {
    var selected = 'def';
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) => ExpressiveButtonGroup<String>(
          options: const [('def', '默认'), ('new', '最新'), ('hot', '热门')],
          selected: selected,
          onSelected: (value) => setState(() => selected = value),
        ),
      ),
    )));
    await tester.tap(find.text('最新'));
    await tester.pumpAndSettle();
    expect(selected, 'new');
    // Tapping the current choice is a no-op rather than a reselect.
    await tester.tap(find.text('最新'));
    await tester.pumpAndSettle();
    expect(selected, 'new');
    expect(
        tester.getSemantics(find.text('最新')),
        matchesSemantics(
            label: '最新',
            isButton: true,
            isSelected: true,
            hasSelectedState: true,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true,
            isFocusable: true,
            hasFocusAction: true));
  });
}
