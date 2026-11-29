import 'dart:typed_data';

import 'package:c001apk_flutter/components/collapsible_height.dart';
import 'package:c001apk_flutter/utils/upload_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _ftyp(String major, [List<String> compatible = const []]) {
  final brands = [major, '\x00\x00\x00\x00', ...compatible];
  final size = 8 + brands.length * 4;
  return Uint8List.fromList([
    0, 0, 0, size, ...'ftyp'.codeUnits, //
    for (final b in brands) ...b.codeUnits,
    0, 0, 0, 0,
  ]);
}

void main() {
  test('HEIF family is detected from the ftyp box, not the file name', () {
    expect(isHeifImage(_ftyp('heic')), isTrue);
    expect(isHeifImage(_ftyp('mif1', ['heic'])), isTrue);
    expect(isHeifImage(_ftyp('isom', ['avif'])), isTrue);
    // MP4 video and JPEG are not converted.
    expect(isHeifImage(_ftyp('isom', ['mp42'])), isFalse);
    expect(
        isHeifImage(Uint8List.fromList(
            [0xff, 0xd8, 0xff, 0xe0, ...List.filled(16, 0)])),
        isFalse);
  });

  Widget host(double childHeight) => MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: CollapsibleHeight(
              maxHeight: 100,
              child: SizedBox(width: 200, height: childHeight),
            ),
          ),
        ),
      );

  testWidgets('short content stays as is without a toggle', (tester) async {
    await tester.pumpWidget(host(60));
    await tester.pump();
    expect(find.text('展开'), findsNothing);
    expect(tester.getSize(find.byType(CollapsibleHeight)).height, 60);
  });

  testWidgets('long content is clamped and can expand and collapse',
      (tester) async {
    await tester.pumpWidget(host(300));
    await tester.pump();
    expect(find.text('展开'), findsOneWidget);
    final collapsed = tester.getSize(find.byType(CollapsibleHeight)).height;
    expect(collapsed, lessThan(300));

    await tester.tap(find.text('展开'));
    await tester.pump();
    expect(find.text('收起'), findsOneWidget);
    expect(tester.getSize(find.byType(CollapsibleHeight)).height,
        greaterThan(300));

    await tester.tap(find.text('收起'));
    await tester.pump();
    await tester.pump();
    expect(find.text('展开'), findsOneWidget);
  });
}
