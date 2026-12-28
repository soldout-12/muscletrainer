import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/stat_charts.dart';

Future<void> draw(WidgetTester t, double width, Map<String, int> counts) async {
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: RegionRing(counts)),
        ),
      ),
    ),
  );
  expect(t.takeException(), isNull);
}

void main() {
  const sample = {'核心': 4, '腹部': 4, '胸': 4, '背': 3, '肩': 2, '腿部': 1, '臀部': 1};
  testWidgets('七个部位的名称和占比均位于圆环上，两个 5% 标签不相交', (t) async {
    for (final width in [302.0, 335.0, 600.0]) {
      await draw(t, width, sample);
      final rect = t.getRect(find.byType(RegionRing));
      final diameter = rect.width.clamp(0, 332);
      final labels = <Rect>[];
      for (final e in sample.entries) {
        final part = find.byKey(ValueKey('region-${e.key}'));
        final pct = find.byKey(ValueKey('share-${e.key}'));
        expect(t.widget<Text>(part).data, e.key);
        expect(t.widget<Text>(pct).data, '${(100 * e.value / 19).round()}%');
        final label = t.getRect(part).expandToInclude(t.getRect(pct));
        expect(
          (label.center - rect.center).distance / diameter,
          inInclusiveRange(.30, .42),
        );
        expect(labels.any(label.overlaps), isFalse);
        labels.add(label);
      }
      expect(find.text('5%'), findsNWidgets(2));
      expect(find.text('7'), findsOneWidget);
    }
  });
  testWidgets('空状态、单一部位与极小占比不丢失标签', (t) async {
    await draw(t, 262, {});
    expect(find.text('个部位'), findsNothing);
    await draw(t, 262, {'核心': 2});
    expect(find.text('100%'), findsOneWidget);
    const split = {
      '核心': 1000,
      '腹部': 1,
      '胸': 1,
      '背': 1,
      '肩': 1,
      '腿部': 1,
      '臀部': 1,
      '手臂': 1,
      '全身': 1,
    };
    await draw(t, 262, split);
    expect(find.text('<1%'), findsNWidgets(8));
    final labels = <Rect>[];
    for (final key in split.keys) {
      final name = t.getRect(find.byKey(ValueKey('region-$key')));
      final share = t.getRect(find.byKey(ValueKey('share-$key')));
      final label = name.expandToInclude(share);
      expect(labels.any(label.overlaps), isFalse);
      labels.add(label);
    }
  });
}
