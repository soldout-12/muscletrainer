import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/atlas.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';

void main() {
  test('渲染图集往返与切侧连续', () {
    for (final id in studioMoves) {
      expect(frameIndex(id, 0), frameIndex(id, 1));
      var prev = 0;
      for (var j = 0; j <= 1000; j++) {
        final n = frameIndex(id, j / 1000);
        expect(n, inInclusiveRange(0, id.alternating ? 71 : 35));
        expect((n % 36 - prev % 36).abs(), lessThanOrEqualTo(1));
        prev = n;
      }
    }
  });
  testWidgets('卧推图集实际解码、自动播放、拖动暂停与恢复', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    await t.pumpWidget(Trainer(LibraryStore()));
    await t.pump();
    await t.runAsync(() async {
      for (final small in [true, false]) {
        await precacheImage(
          AssetImage(atlasPath(Move.bench, small)),
          t.element(find.text('动作')),
        );
      }
    });
    await t.pump();
    AtlasPainter current() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((e) => e.painter)
        .whereType<AtlasPainter>()
        .firstWhere((a) => a.id == Move.bench);
    expect(current().image.width, 1536);
    await t.tap(find.text('哑铃卧推'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    expect(current().image.width, 3456);
    final first = current().time.value;
    await t.pump(const Duration(milliseconds: 250));
    expect(current().time.value, greaterThan(first));
    await t.drag(find.byType(Slider), const Offset(40, 0));
    await t.pump();
    final phase = current().time.value;
    expect(frameIndex(Move.bench, phase), greaterThan(0));
    await t.pump(const Duration(milliseconds: 500));
    expect(current().time.value, phase);
    await t.tap(find.byTooltip('播放'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(current().time.value, isNot(phase));
    await t.pumpWidget(const SizedBox.shrink());
  });
}
