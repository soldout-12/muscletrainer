import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';
import 'package:muscletrainer/stat_data.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/journal.dart';
import 'package:muscletrainer/stat_charts.dart';
import 'package:muscletrainer/muscle_map.dart';

class _Store extends LibraryStore {
  @override
  Future<bool> persistDay(String key, DayLog d) async => true;
}

void main() {
  test('日历周月年按上海日期截取，单侧、计时、辅助、未训练与空白', () async {
    final s = _Store();
    const a = '2024-02-29', b = '2024-03-01';
    final end = DateTime.utc(2024, 3, 2);
    final p = Period(Span.week, end);
    expect(dayKey(p.start), '2024-02-26');
    expect(dayKey(p.end), '2024-03-04');
    await s.addMoves('2024-02-22', [Move.bench]);
    await s.addMoves('2024-03-03', [Move.bench]);
    await s.addMoves(a, [Move.row, Move.legs]);
    await s.note(a, Move.legs, '100 kg × 10');
    await s.intake(a, 'minutes', 3500);
    await s.intake(a, 'weight', 6250);
    await s.intake(a, 'breakfast_p', 3000);
    await s.intake(a, 'lunch_p', 3500);
    await s.intake(a, 'dinner_p', 3500);
    await s.intake(a, 'water', 290000);
    await s.intake(b, 'weight', 6350);
    await s.intake(b, 'water', 290000);
    s.history.addAll([
      LogEntry(1, Move.row, a, 0, 99, [const Effort(12.5, 10, other: 9)]),
      LogEntry(2, Move.plank, a, 0, 99, [const Effort(10, 45)]),
      LogEntry(3, Move.assisted, b, 0, 99, [const Effort(30, 12)]),
      LogEntry(4, Move.assisted, b, 0, 99, [const Effort(25, 10)]),
    ]);
    Report report() => Report(s, p, end);
    final r = report();
    expect(r.training.length, 2);
    expect(r.streak, 2);
    expect(r.sets, 4);
    expect(r.volume, 237.5);
    expect(r.frequencies[Move.row], 1);
    expect(r.frequencies[Move.assisted], 1);
    expect(r.regions['背'], 2);
    expect(r.times, 35);
    expect(r.protein14, 1);
    expect(r.rolling(end), 63);
    expect(r.days.last.volume, isNull);
    expect(r.at(DateTime.utc(2024, 3)).best(Move.assisted)!.kg, 25);
    expect(r.at(DateTime.utc(2024, 3)).pass('water'), isTrue);
    final year = Report(s, Period(Span.year, end), end);
    expect(year.buckets.length, 12);
    expect(year.buckets[1].length, 29);
    expect(year.buckets[2].length, 2);
    expect(year.buckets[3], isEmpty);
    await s.setTraining(b, false);
    expect(report().training.length, 1);
    expect(report().at(DateTime.utc(2024, 3)).pass('water'), isFalse);
    await s.setTraining(a, false);
    expect(report().volume, isNull);
    expect(report().times, isNull);
    expect(report().protein14, 1);
    await s.setTraining(a, true);
    expect(report().volume, 237.5);
  });
  for (final width in [360, 1280]) {
    testWidgets('$width dp 报表切换、图表定位、热力图、饮食与动作', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), 850);
      final s = _Store()..reduce = true;
      final date = dayKey();
      await s.addMoves(date, Move.values);
      await s.intake(date, 'minutes', 5500);
      await s.intake(date, 'breakfast_p', 2600);
      await s.intake(date, 'breakfast_c', 7700);
      s.history.add(
        LogEntry(1, Move.bench, date, 0, 1000, [const Effort(35, 12)]),
      );
      await t.pumpWidget(Trainer(s));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
      }

      await tap(find.text('统计'));
      expect(find.text('共 ${Move.values.length} 个动作 · 1 组'), findsOneWidget);
      await tap(find.text('训练容量'));
      expect(find.text('420 kg'), findsOneWidget);
      await tap(find.byKey(const ValueKey('plot-open')));
      expect(find.byType(DayPage), findsOneWidget);
      await tap(find.byType(BackButton));
      await tap(find.text('热力图'));
      expect(
        t
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .any((p) => p.painter is MuscleMap),
        isTrue,
      );
      await tap(find.text('年'));
      expect(find.text('年度训练图'), findsOneWidget);
      await tap(find.text('周'));
      await tap(find.byTooltip('上一期'));
      await tap(find.byTooltip('下一期'));
      await tap(find.text('饮食分析'));
      expect(find.text('三餐达标'), findsOneWidget);
      await tap(find.text('蛋白质').last);
      await tap(find.text('晨起体重').last);
      expect(find.text('体重变化'), findsOneWidget);
      await tap(find.text('动作进展'));
      expect(find.textContaining('阶段最佳  35 kg'), findsOneWidget);
      expect(find.byType(HistoryPlot), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
