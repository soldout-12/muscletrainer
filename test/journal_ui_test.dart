import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/store.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/nutrition.dart';
import 'package:muscletrainer/journal.dart';
import 'package:muscletrainer/painter.dart';

// Real SQLite writes and upgrades are exercised in nutrition_test.dart.
// Keep native database tasks out of the simulated widget clock.
class _Session extends LibraryStore {
  @override
  Future<bool> persistDay(String key, DayLog d) async => true;
}

void main() {
  for (final width in [360, 1280]) {
    testWidgets('$width dp 月历定位、判定、动作多选、备注、状态恢复和删除', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), 800);
      final store = _Session()..reduce = true;
      final now = shanghaiNow();
      final date = dayKey(DateTime.utc(now.year, now.month, 3));
      final full = dayKey(DateTime.utc(now.year, now.month, 4));
      await store.addMoves(full, Move.values);
      await t.pumpWidget(Trainer(store));
      Future<void> tap(Finder item) async {
        await t.tap(item);
        await t.pump();
        await t.pump(const Duration(milliseconds: 550));
        await t.pump();
      }

      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> enter(String id, String v) async {
        final f = key(id);
        await t.ensureVisible(f);
        await t.pump();
        await t.enterText(f, v);
        await t.pump();
      }

      await tap(find.text('日历'));
      expect(
        find.descendant(
          of: key('date-$full'),
          matching: find.byType(RegionTag),
        ),
        findsNWidgets(9),
      );
      await tap(find.byTooltip('下个月'));
      expect(key('date-$date'), findsNothing);
      await tap(find.byTooltip('上个月'));
      for (final (i, m) in Nutrition.meals.take(3).indexed) {
        final cell = key('$date-${m.key}');
        Color? color() => t
            .widget<Text>(
              find.descendant(of: cell, matching: find.text('早中晚'[i])),
            )
            .style
            ?.color;
        expect(color(), statusColor(Verdict.empty));
        await tap(cell);
        expect(find.text(m.name).hitTestable(), findsOneWidget);
        await enter(m.field(true), i == 0 ? '25.5' : '31.5');
        await enter(
          m.field(false),
          i == 1
              ? '100'
              : i == 0
              ? '75'
              : '110',
        );
        await tap(find.byType(BackButton));
        expect(color(), statusColor(i == 1 ? Verdict.fail : Verdict.pass));
        if (i == 1) {
          await tap(cell);
          await enter(m.field(false), '');
          await tap(find.byType(BackButton));
          expect(color(), statusColor(Verdict.empty));
          await tap(cell);
          await enter(m.field(false), '120');
          await enter(m.field(false), '-8');
          expect(store.day(date).values['lunch_c'], 12000);
          await tap(find.byType(BackButton));
          expect(color(), statusColor(Verdict.pass));
        }
      }
      await tap(
        find.descendant(of: key('date-$date'), matching: find.text('未训练')),
      );
      expect(find.text('从动作库添加'), findsNothing);
      final restField = 'rest-note-$date';
      const note = '出差\n晚上到家太晚，改到明天再练';
      final preview = find.descendant(
        of: key('date-$date'),
        matching: find.text(note.replaceAll('\n', ' ')),
      );
      await enter(restField, note);
      await tap(find.byType(BackButton));
      expect(store.trainingDates, isNot(contains(date)));
      expect(t.widget<Text>(preview).maxLines, 2);
      expect(t.widget<Text>(preview).overflow, TextOverflow.ellipsis);
      await tap(preview);
      expect(find.text(note), findsOneWidget);
      await enter(restField, '出差');
      await tap(key('active-day'));
      expect(key(restField), findsNothing);
      await tap(find.text('从动作库添加'));
      await tap(find.text('胸').first);
      await enter('pick-search', '卧推');
      await tap(key('pick-bench'));
      await tap(find.text('背').first);
      await enter('pick-search', '下拉');
      await tap(key('pick-pull'));
      await tap(find.text('添加所选动作（2）'));
      await enter('note-bench', '4组 × 10次');
      await tap(key('rest-day'));
      expect(find.text('从动作库添加'), findsNothing);
      expect(find.text('出差'), findsOneWidget);
      await tap(find.byType(BackButton));
      expect(find.text('出差'), findsOneWidget);
      expect(
        find.descendant(of: key('date-$date'), matching: find.text('未训练')),
        findsOneWidget,
      );
      await tap(
        find.descendant(of: key('date-$date'), matching: find.text('3')),
      );
      await tap(key('active-day'));
      expect(find.text('4组 × 10次'), findsOneWidget);
      await tap(find.byType(BackButton));
      expect(find.text('出差'), findsNothing);
      expect(
        find.descendant(
          of: key('date-$date'),
          matching: find.byType(RegionTag),
        ),
        findsNWidgets(2),
      );
      await tap(
        find.descendant(of: key('date-$date'), matching: find.text('3')),
      );
      await tap(find.byTooltip('移除哑铃卧推'));
      await tap(find.text('确认移除'));
      expect(store.movesOn(date), {Move.pull});
      await tap(find.byType(BackButton));
      expect(
        find.descendant(of: key('date-$date'), matching: find.text('下拉')),
        findsOneWidget,
      );
      await tap(
        find.descendant(of: key('date-$date'), matching: find.text('下拉')),
      );
      await tap(key('rest-day'));
      await enter(restField, '');
      await tap(find.byType(BackButton));
      expect(store.day(date).restNote, isEmpty);
      expect(find.text('出差'), findsNothing);
      expect(store.error, isNull);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
}
