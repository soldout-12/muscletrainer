// Source: 增肌每日营养目标.md. Inputs and comparisons use hundredths
// so 31.50 + 38.50 is exact at inclusive boundaries.
enum Verdict {
  empty('未填写'),
  pass('合格'),
  fail('不合格');

  const Verdict(this.label);
  final String label;
}

String amount(int v) =>
    (v / 100).toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
int? parseIntake(String input) {
  if (!RegExp(
    r'^(?:[0-9]{1,6}(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$',
  ).hasMatch(input)) {
    return null;
  }
  final pieces = input.split('.');
  return (int.tryParse(pieces.first) ?? 0) * 100 +
      (pieces.length == 1 ? 0 : int.parse(pieces.last.padRight(2, '0')));
}

class Target {
  final int low, high;
  final int? aim;
  final String unit;
  const Target(int min, int max, {this.aim, this.unit = 'g'})
    : low = min * 100,
      high = max * 100;
  const Target.single(int grams)
    : low = grams * 90,
      high = grams * 110,
      aim = grams,
      unit = 'g';
  String get range => '${amount(low)}–${amount(high)} $unit';
  Verdict judge(int? value) => value == null
      ? Verdict.empty
      : value >= low && value <= high
      ? Verdict.pass
      : Verdict.fail;
  String difference(int? value) {
    if (value == null) return Verdict.empty.label;
    if (value < low) return '还差 ${amount(low - value)} $unit';
    if (value > high) return '超出 ${amount(value - high)} $unit';
    return '范围内';
  }
}

class Meal {
  final String key, name;
  final Target protein, carbs;
  const Meal(this.key, this.name, this.protein, this.carbs);
  String field(bool isProtein) => '${key}_${isProtein ? "p" : "c"}';
  Verdict status(Map<String, int> values) {
    final p = protein.judge(values[field(true)]),
        c = carbs.judge(values[field(false)]);
    if (p == Verdict.fail || c == Verdict.fail) return Verdict.fail;
    if (p == Verdict.empty || c == Verdict.empty) return Verdict.empty;
    return Verdict.pass;
  }
}

abstract final class Nutrition {
  static const protein = Target(100, 120, aim: 110);
  static const carbs = Target(320, 370, aim: 340);
  static const calories = Target(2400, 2550, unit: '大卡');
  static const fat = Target(65, 80);
  static const creatine = Target(3, 5);
  static const waterMl = 2500, trainingExtraMl = 500;
  static Target water(bool training) {
    final extra = training ? trainingExtraMl : 0;
    return Target(2300 + extra, 2700 + extra, aim: waterMl + extra, unit: 'ml');
  }

  static const meals = [
    Meal('breakfast', '早餐', Target(25, 30), Target(70, 80)),
    Meal('lunch', '午餐', Target.single(35), Target(110, 120)),
    Meal('dinner', '晚餐', Target.single(35), Target(110, 120)),
    Meal('snack', '加餐', Target(10, 15), Target(30, 40)),
  ];
  static int? total(Map<String, int> values, bool protein) {
    int? value;
    for (final m in meals) {
      final n = values[m.field(protein)];
      if (n != null) value = (value ?? 0) + n;
    }
    return value;
  }
}
