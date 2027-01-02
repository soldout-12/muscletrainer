import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/nutrition.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('营养文件中的目标范围、参考值和精确判定边界', () {
    final meals = Nutrition.meals;
    expect(
      [
        for (final t in [
          Nutrition.protein,
          Nutrition.carbs,
          Nutrition.fat,
          Nutrition.calories,
          Nutrition.water(false),
          Nutrition.water(true),
          Nutrition.creatine,
          ...meals.map((m) => m.protein),
          ...meals.map((m) => m.carbs),
        ])
          (t.low / 100, t.high / 100, t.aim),
      ],
      [
        (100, 120, 110),
        (320, 370, 340),
        (65, 80, null),
        (2400, 2550, null),
        (2300, 2700, 2500),
        (2800, 3200, 3000),
        (3, 5, null),
        (25, 30, null),
        (31.5, 38.5, 35),
        (31.5, 38.5, 35),
        (10, 15, null),
        (70, 80, null),
        (110, 120, null),
        (110, 120, null),
        (30, 40, null),
      ],
    );
    for (final target in [
      Nutrition.protein,
      Nutrition.carbs,
      ...meals.map((m) => m.protein),
      ...meals.map((m) => m.carbs),
    ]) {
      expect(target.judge(target.low - 1), Verdict.fail);
      expect(target.judge(target.low), Verdict.pass);
      expect(target.judge(target.high), Verdict.pass);
      expect(target.judge(target.high + 1), Verdict.fail);
      expect(target.judge(null), Verdict.empty);
    }
    expect(Nutrition.protein.difference(8200), '还差 18 g');
    expect(Nutrition.carbs.difference(38200), '超出 12 g');
    expect(amount(0), '0');
    expect(amount(10000), '100');
    expect(parseIntake('0'), 0);
    expect(parseIntake('.5'), 50);
    expect(parseIntake('31.50'), 3150);
    expect(parseIntake(''), isNull);
    expect(parseIntake('-2'), isNull);
    expect(parseIntake('1.1.2'), isNull);
    expect(parseIntake('NaN'), isNull);
    final values = <String, int>{};
    expect(Nutrition.total(values, true), isNull);
    for (final m in meals) {
      expect(m.status(values), Verdict.empty);
      values[m.field(true)] = m.protein.high;
      expect(m.status(values), Verdict.empty);
      values[m.field(false)] = m.carbs.high + 1;
      expect(m.status(values), Verdict.fail);
      values[m.field(false)] = m.carbs.low;
      expect(m.status(values), Verdict.pass);
    }
    expect(Nutrition.total(values, true), 12200);
    expect(Nutrition.total(values, false), 32000);
    for (final e in catalog) {
      expect(e.shortName.length, inInclusiveRange(1, 4));
      expect(e.matches(e.shortName), isTrue);
      expect(e.toJson()['shortName'], e.shortName);
    }
  });
  test('P2 升级、跨日期、切回训练、删除与重启保留记录', () async {
    sqfliteFfiInit();
    final factory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('life_');
    final path = '${dir.path}/v2.db';
    LibraryStore instance() => LibraryStore(factory: factory, path: path);
    final seed = instance();
    await seed.load();
    await seed.record(Move.bench, [const Effort(10, 12)], 123);
    await seed.close();
    final v2 = await factory.openDatabase(path);
    await v2.execute('DROP TABLE journal');
    await v2.execute('PRAGMA user_version=2');
    await v2.close();
    final data = instance();
    await data.load();
    final now = dayKey();
    const past = '2024-02-29', future = '2099-12-31';
    expect(data.movesOn(now), {Move.bench});
    await data.intake(past, 'lunch_p', 3150);
    data.intake(past, 'lunch_c', 1);
    data.intake(past, 'lunch_c', 11300);
    await data.addMoves(past, [Move.legs, Move.row, Move.legs]);
    await data.note(past, Move.row, '每侧 10 次');
    await data.intake(future, 'lunch_p', 0);
    await data.setTraining(now, false);
    await data.setTraining(past, false);
    await data.setRestNote(past, '出差\n今晚休息');
    await data.setRestNote(future, '调休');
    await data.close();
    final again = instance();
    await again.load();
    expect(again.error, isNull);
    expect(again.day(now).restNote, isEmpty);
    expect(again.day(past).restNote, '出差\n今晚休息');
    expect(again.day(future).restNote, '调休');
    expect(again.trainingDates, isEmpty);
    await again.setRestNote(future, '  \n ');
    expect(again.training(now), isFalse);
    expect(again.records(Move.bench), isEmpty);
    await again.setTraining(now, true);
    expect(again.records(Move.bench).single.best.count, 12);
    await again.removeMove(now, Move.bench);
    expect(again.movesOn(now), isEmpty);
    await again.addMoves(now, [Move.bench]);
    expect(again.records(Move.bench).single.best.count, 12);
    expect(again.day(future).values, {'lunch_p': 0});
    expect(again.day(past).values, {'lunch_p': 3150, 'lunch_c': 11300});
    expect(again.movesOn(past), isEmpty);
    await again.setTraining(past, true);
    expect(again.movesOn(past), {Move.legs, Move.row});
    expect(again.day(past).notes[Move.row], '每侧 10 次');
    await again.note(past, Move.row, '修改');
    await again.removeMove(past, Move.legs);
    await again.intake(future, 'lunch_p', null);
    await again.close();
    final last = instance();
    await last.load();
    expect(last.movesOn(past), {Move.row});
    expect(last.day(past).restNote, '出差\n今晚休息');
    expect(last.day(future).restNote, isEmpty);
    expect(last.day(past).notes[Move.row], '修改');
    expect(last.day(future).values, isEmpty);
    await last.close();
    await factory.deleteDatabase(path);
    await dir.delete();
  });
}
