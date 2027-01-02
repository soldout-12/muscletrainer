import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/ai_data.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';

class _MemoryStore extends LibraryStore {
  @override
  Future<bool> persistDay(String key, DayLog d) async => true;
}

void main() {
  const today = '2024-03-04', yesterday = '2024-03-03', leap = '2024-02-29';
  late _MemoryStore store;
  late FitnessData data;
  setUp(() {
    store = _MemoryStore();
    data = FitnessData(
      store,
      now: DateTime.utc(2024, 3, 4, 23),
      selected: DateTime.utc(2024, 2, 29),
    );
  });

  test('只允许五种查询、严格日期、含首尾最多31天，拒绝多余参数', () {
    expect(jsonDecode(jsonEncode(data.tools)), hasLength(5));
    void reject(String name, Map<String, dynamic> args) =>
        expect(() => data.execute(name, args), throwsFormatException);
    reject('delete', {});
    reject('get_nutrition_targets', {'sql': 'invalid'});
    for (final bad in [
      null,
      123,
      '2024-2-29',
      '2023-02-29',
      '0000-01-01',
      '2024-13-01',
      '2024-01-01T00:00:00Z',
    ]) {
      reject('get_day_summary', {'date': bad});
    }
    for (final invalid in [0, -1, 11, 2.5, '5', null]) {
      reject('search_exercise_history', {'name': '卧推', 'limit': invalid});
    }
    reject('search_exercise_history', {'name': ' ( - ) '});
    reject('get_diet_range', {'start_date': today, 'end_date': yesterday});
    reject('get_training_range', {
      'start_date': '2024-02-01',
      'end_date': '2024-03-03',
    });
    expect(
      data.execute('get_diet_range', {
        'start_date': '2024-02-01',
        'end_date': '2024-03-02',
      })['逐日'],
      hasLength(31),
    );
    expect(data.execute('get_nutrition_targets', {})['蛋白质'], '100–120 g');
  });

  test('早中晚与加餐、百分位精度、未填和零、周一边界和快照一致', () async {
    await store.intake(today, 'breakfast_p', 3150);
    await store.intake(today, 'lunch_p', 3850);
    await store.intake(today, 'snack_p', 1199);
    await store.intake(today, 'dinner_c', 0);
    await store.intake(yesterday, 'lunch_p', 10000);
    await store.intake(yesterday, 'lunch_c', 37000);
    await store.intake(leap, 'breakfast_p', 12000);
    await store.intake('2024-03-05', 'lunch_p', 10000);
    final day = data.execute('get_day_summary', {'date': today});
    expect(day['蛋白质'], '81.99 g，还差 18.01 g');
    expect(day['碳水'], '0 g，还差 320 g');
    expect(day['分餐']['加餐']['蛋白质'], '11.99 g，范围内');
    expect(day['分餐']['加餐']['碳水'], '没有记录');
    final diet = data.execute('get_diet_range', {
      'start_date': leap,
      'end_date': '2024-03-05',
    });
    expect(diet['逐日'], hasLength(5));
    expect(diet['逐日']['2024-03-01']['饮食'], '没有记录');
    expect(diet['蛋白质达标天数'], 2);
    expect(diet['碳水达标天数'], 1);
    expect(diet['蛋白质与碳水均达标天数'], 1);
    expect(diet['蛋白质或碳水未填天数'], 3);
    final snapshot = data.snapshot();
    expect(snapshot['今日'], day);
    expect(snapshot['近7天']['逐日'], hasLength(7));
    expect(snapshot['本周至今']['蛋白质达标天数'], 0);
    expect(snapshot['所选日']['日期'], leap);
    expect(snapshot['所选日']['蛋白质'], '120 g，范围内');
  });

  test('仅有休息备注的日期显示未训练，备注原文不发送给 AI', () async {
    await store.setRestNote(today, '出差晚归');
    final range = data.execute('get_training_range', {
      'start_date': today,
      'end_date': today,
    });
    expect(range['训练天数'], 0);
    expect(range['逐日'][today], {'训练': '未训练'});
    expect(jsonEncode(data.snapshot()), isNot(contains('出差晚归')));
    await store.setRestNote(today, '');
    expect(data.execute('get_day_summary', {'date': today})['训练'], '没有记录');
  });

  test('训练与历史过滤未来、隐藏、休息日，按实际训练日期倒序，备注不进入快照', () async {
    await store.addMoves(today, [Move.bench, Move.row]);
    await store.note(today, Move.bench, '需有人保护');
    await store.removeMove(today, Move.row);
    await store.setTraining(yesterday, false);
    store.history.addAll([
      LogEntry(1, Move.bench, leap, 0, 9999, [const Effort(5, 8)]),
      LogEntry(2, Move.bench, yesterday, 0, 10, [const Effort(6, 9)]),
      LogEntry(3, Move.bench, today, 0, 5, [const Effort(7.5, 11, rir: 2)]),
      LogEntry(4, Move.bench, '2024-03-05', 0, 1, [const Effort(8, 10)]),
      LogEntry(5, Move.row, today, 0, 6, [const Effort(7, 10, other: 9)]),
      LogEntry(6, Move.plank, today, 0, 7, [const Effort(0, 35)]),
    ]);
    final range = data.execute('get_training_range', {
      'start_date': leap,
      'end_date': '2024-03-05',
    });
    expect(range['训练天数'], 2);
    expect(range['逐日'][today]['部位'], contains('胸'));
    expect(range['逐日'][today]['动作'], isNot(contains(byId(Move.row).name)));
    expect(range['逐日'][today]['备注'][byId(Move.bench).name], '需有人保护');
    expect(range['逐日'][yesterday]['训练'], '未训练');
    expect(range['逐日']['2024-03-05'], isNull);
    expect(jsonEncode(data.snapshot()), isNot(contains('需有人保护')));
    final history = data.execute('search_exercise_history', {
      'name': '哑铃卧推',
    })['历史'];
    expect(history, hasLength(2));
    expect(history.first['日期'], today);
    expect(history.first['各组'].single, '7.5 kg × 11次，余力 2');
    expect(
      data.execute('search_exercise_history', {'name': '卧推', 'limit': 1})['历史'],
      hasLength(1),
    );
    expect(
      data
          .execute('search_exercise_history', {'name': '平板'})['历史']
          .first['各组']
          .single,
      '35秒',
    );
    expect(
      data.execute('search_exercise_history', {'name': '划船'})['状态'],
      '没有记录',
    );
  });
}
