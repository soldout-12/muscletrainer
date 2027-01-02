import 'catalog.dart';
import 'nutrition.dart';
import 'stat_data.dart';
import 'store.dart';

typedef _Json = Map<String, dynamic>;

/// Read-only projection. Never serialize a journal, a database row or a profile.
class FitnessData {
  final LibraryStore _store;
  final DateTime? _selected;
  final DateTime _today;

  FitnessData(this._store, {DateTime? selected, DateTime? now})
    : _selected = selected == null ? null : midnight(selected),
      _today = midnight(now ?? shanghaiNow());

  late final _report = Report(_store, Period(Span.week, _today), _today);

  static const _date = {'type': 'string', 'description': '上海日期 YYYY-MM-DD'};
  static const _range = {'start_date': _date, 'end_date': _date};
  static const _limit = 10;

  static _Json _tool(String name, String description, _Json fields) => {
    'type': 'function',
    'function': {
      'name': name,
      'description': description,
      'parameters': {
        'type': 'object',
        'properties': fields,
        'required': fields.keys.where((k) => k != 'limit').toList(),
        'additionalProperties': false,
      },
    },
  };

  List<Map<String, dynamic>> get tools => [
    _tool('get_nutrition_targets', '每日和每餐营养目标区间。', {}),
    _tool('get_day_summary', '指定日各餐、全天摄入、差值和训练动作。', {'date': _date}),
    _tool('get_diet_range', '逐日饮食汇总与达标天数，含首尾，最多31天。', _range),
    _tool('get_training_range', '训练天数、动作、部位和备注，含首尾，最多31天。', _range),
    _tool('search_exercise_history', '按动作名查询最近训练日期及各组详情，默认5条。', {
      'name': {'type': 'string', 'minLength': 1, 'maxLength': 80},
      'limit': {'type': 'integer', 'minimum': 1, 'maximum': _limit},
    }),
  ];

  static DateTime _parse(Object? input) {
    if (input is String &&
        RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(input)) {
      final date = DateTime.tryParse('${input}T00:00:00Z');
      if (date != null && date.year > 0 && dayKey(date) == input) return date;
    }
    throw const FormatException('请使用有效的 YYYY-MM-DD 日期。');
  }

  Map<String, dynamic> execute(String name, Map<String, dynamic> arguments) {
    final schema = tools
        .map((t) => t['function'] as _Json)
        .where((f) => f['name'] == name)
        .firstOrNull;
    if (schema == null) throw const FormatException('不支持该查询。');
    final properties = schema['parameters']['properties'] as _Json;
    if (!arguments.keys.every(properties.containsKey)) {
      throw const FormatException('查询包含未知参数。');
    }
    switch (name) {
      case 'get_nutrition_targets':
        return _targets();
      case 'get_day_summary':
        return _summary(_parse(arguments['date']));
      case 'get_diet_range':
      case 'get_training_range':
        final start = _parse(arguments['start_date']);
        final end = _parse(arguments['end_date']);
        final length = end.difference(start).inDays + 1;
        if (length < 1 || length > 31) {
          throw const FormatException('日期范围必须是正序的 1 至 31 天。');
        }
        final days = _days(start, end);
        return name == 'get_diet_range'
            ? _dietRange(days)
            : _trainingRange(days);
      case 'search_exercise_history':
        final query = arguments['name'];
        final limit = arguments.containsKey('limit') ? arguments['limit'] : 5;
        if (query is! String ||
            query.length > 80 ||
            query.replaceAll(RegExp(r'[\s\-（）()]'), '').isEmpty ||
            limit is! int ||
            limit < 1 ||
            limit > _limit) {
          throw const FormatException('请提供有效动作名和 1 至 10 的整数条数。');
        }
        return _history(query.trim(), limit);
      default:
        throw const FormatException('不支持该查询。');
    }
  }

  static _Json _targets() => {
    '蛋白质': Nutrition.protein.range,
    '碳水': Nutrition.carbs.range,
    '热量': Nutrition.calories.range,
    '脂肪': Nutrition.fat.range,
    '肌酸': Nutrition.creatine.range,
    '休息日饮水': Nutrition.water(false).range,
    '训练日饮水': Nutrition.water(true).range,
    '每餐': {
      for (final meal in Nutrition.meals)
        meal.name: {'蛋白质': meal.protein.range, '碳水': meal.carbs.range},
    },
  };

  static String _metric(int? value, Target target) => value == null
      ? '没有记录'
      : '${amount(value)} ${target.unit}，${target.difference(value)}';

  static _Json _diet(StatDay d, {bool details = false}) {
    const fields = {
      'protein': '蛋白质',
      'carbs': '碳水',
      'energy': '热量',
      'fat': '脂肪',
      'creatine': '肌酸',
      'water': '饮水',
    };
    if (!fields.keys.any((k) => d.intake(k) != null)) {
      return {'饮食': '没有记录'};
    }
    return {
      for (final f in fields.entries)
        if (f.key == 'protein' || f.key == 'carbs' || d.intake(f.key) != null)
          f.value: _metric(d.intake(f.key), d.target(f.key)!),
      if (details)
        '分餐': {
          for (final m in Nutrition.meals)
            m.name: {
              '蛋白质': _metric(d.values[m.field(true)], m.protein),
              '碳水': _metric(d.values[m.field(false)], m.carbs),
              '判定': m.status(d.values).label,
            },
        },
    };
  }

  String _status(StatDay d) {
    if (d.trained) return '已训练';
    final log = _store.day(dayKey(d.date));
    return log.trained == false || log.restNote.trim().isNotEmpty
        ? '未训练'
        : '没有记录';
  }

  static String _note(String text) => text.runes.take(251).length > 250
      ? '${String.fromCharCodes(text.runes.take(250))}…'
      : text;

  _Json _training(StatDay d, {bool notes = false}) => {
    '训练': _status(d),
    if (d.trained) ...{
      '组数': d.sets,
      if (d.minutes != null) '分钟': d.minutes,
      '动作': [for (final m in d.moves) byId(m).name],
      '部位': {for (final m in d.moves) ...byId(m).regions}.toList(),
      if (notes && d.notes.values.any((n) => n.trim().isNotEmpty))
        '备注': {
          for (final entry in d.notes.entries)
            if (entry.value.trim().isNotEmpty)
              byId(entry.key).name: _note(entry.value),
        },
    },
  };

  _Json _summary(DateTime date) {
    if (date.isAfter(_today)) return {'日期': dayKey(date), '状态': '未来日期，不提供记录'};
    final d = _report.at(date);
    return {'日期': dayKey(date), ..._diet(d, details: true), ..._training(d)};
  }

  List<StatDay> _days(DateTime start, DateTime end) => [
    for (
      var date = start;
      !date.isAfter(end) && !date.isAfter(_today);
      date = date.add(const Duration(days: 1))
    )
      _report.at(date),
  ];

  static _Json _counts(List<StatDay> days) => {
    '蛋白质达标天数': days.where((d) => d.pass('protein')).length,
    '碳水达标天数': days.where((d) => d.pass('carbs')).length,
    '蛋白质与碳水均达标天数': days
        .where((d) => d.pass('protein') && d.pass('carbs'))
        .length,
    '蛋白质或碳水未填天数': days
        .where((d) => d.intake('protein') == null || d.intake('carbs') == null)
        .length,
  };

  static _Json _dietRange(List<StatDay> days) => {
    ..._counts(days),
    '逐日': {for (final d in days) dayKey(d.date): _diet(d)},
  };

  _Json _trainingRange(List<StatDay> days) => {
    '训练天数': days.where((d) => d.trained).length,
    '逐日': {for (final d in days) dayKey(d.date): _training(d, notes: true)},
  };

  _Json _history(String name, int limit) {
    final exact = catalog.where(
      (e) => e.name == name || e.english.toLowerCase() == name.toLowerCase(),
    );
    final matches =
        (exact.isNotEmpty ? exact : catalog.where((e) => e.matches(name)))
            .map((e) => e.id)
            .toSet();
    final rows = <_Json>[];
    final dates =
        _store.trainingDates
            .where((key) => key.compareTo(dayKey(_today)) <= 0)
            .toList()
          ..sort((a, b) => b.compareTo(a));
    for (final key in dates) {
      final d = _report.at(_parse(key));
      for (final move in d.moves.where(matches.contains)) {
        final sets = d.logs
            .where((l) => l.move == move)
            .expand((l) => l.sets)
            .toList();
        final note = d.notes[move];
        rows.add({
          '日期': key,
          '动作': byId(move).name,
          '组数': sets.length,
          '各组': [
            for (final set in sets.take(50))
              '${set.describe(move)}${set.rir == null ? "" : "，余力 ${set.rir}"}',
          ],
          if (sets.length > 50) '截断': '仅展示前50组',
          if (note != null && note.trim().isNotEmpty) '备注': _note(note),
        });
        if (rows.length == limit) return {'历史': rows};
      }
    }
    return {'历史': rows, if (rows.isEmpty) '状态': '没有记录'};
  }

  Map<String, dynamic> snapshot() {
    final recent = _days(_today.subtract(const Duration(days: 6)), _today);
    final week = _report.days;
    return {
      '目标': _targets(),
      '今日': _summary(_today),
      if (_selected != null) '所选日期': dayKey(_selected),
      if (_selected != null && _selected != _today) '所选日': _summary(_selected),
      '近7天': {
        ..._counts(recent),
        '训练天数': recent.where((d) => d.trained).length,
        '逐日': {
          for (final d in recent)
            dayKey(d.date): {..._diet(d), ..._training(d)},
        },
      },
      '本周至今': {
        '周一': dayKey(monday(_today)),
        ..._counts(week),
        '训练天数': week.where((d) => d.trained).length,
      },
    };
  }
}
