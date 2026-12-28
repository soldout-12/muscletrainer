import 'store.dart';
import 'catalog.dart';
import 'motion.dart';
import 'nutrition.dart';

enum Span { week, month, year }

DateTime midnight(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime monday(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day - d.weekday + 1);
String shortDate(DateTime d) => '${d.month}/${d.day}';

class Period {
  final Span span;
  final DateTime start, end;
  Period._(this.span, this.start, this.end);
  factory Period(Span span, DateTime date) {
    final y = date.year, m = date.month;
    return switch (span) {
      Span.week => Period._(
        span,
        monday(date),
        monday(date).add(const Duration(days: 7)),
      ),
      Span.month => Period._(span, DateTime.utc(y, m), DateTime.utc(y, m + 1)),
      Span.year => Period._(span, DateTime.utc(y), DateTime.utc(y + 1)),
    };
  }
  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);
  DateTime shift(int delta) => switch (span) {
    Span.week => start.add(Duration(days: delta * 7)),
    Span.month => DateTime.utc(start.year, start.month + delta),
    Span.year => DateTime.utc(start.year + delta),
  };
  String get label {
    final last = end.subtract(const Duration(days: 1));
    return switch (span) {
      Span.week =>
        '${start.year}.${start.month}.${start.day} – ${last.year != start.year ? "${last.year}." : ""}${last.month}.${last.day}',
      Span.month => '${start.year} 年 ${start.month} 月',
      Span.year => '${start.year} 年',
    };
  }
}

class StatDay {
  final DateTime date;
  final bool trained;
  final Map<String, int> values;
  final Map<Move, String> notes;
  final List<LogEntry> logs;
  StatDay(this.date, this.trained, this.values, this.notes, this.logs);
  late final moves = <Move>{...notes.keys, for (final row in logs) row.move};
  int get sets => logs.fold(0, (a, l) => a + l.sets.length);
  double? get minutes => trained ? _value('minutes') : null;
  double? _value(String name) =>
      values[name] == null ? null : values[name]! / 100;
  double? get volume {
    double? sum;
    for (final l in logs) {
      if (l.move.timed || l.move == Move.assisted) continue;
      for (final set in l.sets) {
        if (set.kg == 0) continue;
        sum = (sum ?? 0) + set.kg * (set.count + (set.other ?? 0));
      }
    }
    return sum;
  }

  int? intake(String key) => switch (key) {
    'protein' => Nutrition.total(values, true),
    'carbs' => Nutrition.total(values, false),
    _ => values[key],
  };
  Target? target(String key) => switch (key) {
    'protein' => Nutrition.protein,
    'carbs' => Nutrition.carbs,
    'energy' => Nutrition.calories,
    'water' => Nutrition.water(trained),
    'fat' => Nutrition.fat,
    'creatine' => Nutrition.creatine,
    _ => null,
  };
  bool pass(String key) => target(key)?.judge(intake(key)) == Verdict.pass;
  bool filled(Meal meal) =>
      values.containsKey(meal.field(true)) &&
      values.containsKey(meal.field(false));
  Effort? best(Move m) => logs
      .where((l) => l.move == m)
      .map((e) => e.best)
      .fold<Effort?>(
        null,
        (a, b) => a == null || LogEntry.better(b, a, m) ? b : a,
      );
}

double? sumData(Iterable<double?> data) {
  final items = data.whereType<double>();
  return items.isEmpty ? null : items.reduce((a, b) => a + b);
}

double? average(Iterable<double?> data) {
  final items = data.whereType<double>().toList();
  return items.isEmpty ? null : sumData(items)! / items.length;
}

class Report {
  final Period period;
  final DateTime today;
  final Map<String, StatDay> _index = {};
  final List<StatDay> days = [];
  final Map<String, int> regions = {};
  final Map<Move, int> frequencies = {};
  Report(LibraryStore store, this.period, DateTime now)
    : today = midnight(now) {
    final logs = <String, List<LogEntry>>{};
    final limit = dayKey(today);
    for (final l in store.activeLogs) {
      if (l.date.compareTo(limit) <= 0) (logs[l.date] ??= []).add(l);
    }
    for (final key in {...store.journalKeys, ...logs.keys}) {
      if (key.compareTo(limit) > 0) continue;
      final d = store.day(key);
      final trained = d.trained ?? logs.containsKey(key);
      _index[key] = StatDay(
        DateTime.parse('${key}T00:00:00Z'),
        trained,
        d.values,
        trained ? d.notes : {},
        logs[key] ?? [],
      );
    }
    for (
      var day = period.start;
      day.isBefore(period.end) && !day.isAfter(today);
      day = day.add(const Duration(days: 1))
    ) {
      final entry = at(day);
      days.add(entry);
      for (final m in entry.moves) {
        frequencies[m] = (frequencies[m] ?? 0) + 1;
        for (final part in byId(m).regions) {
          regions[part] = (regions[part] ?? 0) + 1;
        }
      }
    }
  }
  StatDay at(DateTime day) =>
      _index[dayKey(day)] ?? StatDay(day, false, const {}, const {}, const []);
  late final training = days.where((d) => d.trained).toList();
  late final times = sumData(training.map((d) => d.minutes));
  late final volume = sumData(training.map((d) => d.volume));
  late final sets = training.fold<int>(0, (n, d) => n + d.sets);
  late final moves = frequencies.keys.toList()
    ..sort(
      (a, b) => frequencies[b]!.compareTo(frequencies[a]!) != 0
          ? frequencies[b]!.compareTo(frequencies[a]!)
          : a.index.compareTo(b.index),
    );
  int get streak {
    if (days.isEmpty) return 0;
    final weeks = {
      for (final day in _index.values)
        if (day.trained && !day.date.isAfter(days.last.date)) monday(day.date),
    };
    var w = monday(days.last.date);
    if (period.contains(today) && !weeks.contains(w)) {
      w = w.subtract(const Duration(days: 7));
    }
    int n = 0;
    while (weeks.contains(w)) {
      n++;
      w = w.subtract(const Duration(days: 7));
    }
    return n;
  }

  int get protein14 => days.isEmpty
      ? 0
      : List.generate(
          14,
          (i) => at(days.last.date.subtract(Duration(days: i))),
        ).where((d) => d.pass('protein')).length;
  double? rolling(DateTime date) => average(
    List.generate(
      7,
      (i) => at(date.subtract(Duration(days: i)))._value('weight'),
    ),
  );
  bool get annual => period.span == Span.year;
  late final buckets = annual
      ? List.generate(
          12,
          (i) => days.where((d) => d.date.month == i + 1).toList(),
        )
      : [
          for (final d in days) [d],
        ];
  String tick(int i) => annual
      ? '${i + 1}'
      : period.span == Span.week
      ? '一二三四五六日'[i]
      : '${days[i].date.day}';
  String bucketName(int i) => annual ? '${i + 1} 月' : shortDate(days[i].date);
  List<double?> series(double? Function(StatDay) read, {bool mean = false}) => [
    for (final b in buckets) mean ? average(b.map(read)) : sumData(b.map(read)),
  ];
}
