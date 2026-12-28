import 'dart:io';
import 'package:muscletrainer/catalog.dart';

void main(List<String> args) {
  final target = File(args.single);
  final out = StringBuffer('# 增肌助手 · ${catalog.length} 个动作\n\n');
  out.writeln('按主要部位分组，每个动作只列一次。App 的部位筛选也会显示关联部位的动作。');
  out.writeln(
    '\n共 ${catalog.where((e) => e.fit).length} 个动作标注「适合你」，${catalog.where((e) => e.warning.isNotEmpty).length} 个动作标注「谨慎」。',
  );
  for (final region in ['胸', '背', '肩', '手臂', '腹部', '核心', '腿部', '臀部', '全身']) {
    final exercises = catalog.where((e) => e.regions.first == region);
    if (exercises.isEmpty) continue;
    out.writeln('\n## $region · ${exercises.length} 个\n');
    out.writeln('|动作|器械|主要肌群|推荐组次|休息|标签|替代动作|');
    out.writeln('|---|---|---|---|---|---|---|');
    for (final e in exercises) {
      out.writeln(
        '|${e.name}|${e.tool}|${e.primary}|${e.prescription}|${e.rest} 秒|${e.tags.join("、")}|${e.alternatives.map((a) => byId(a).name).join("、")}|',
      );
    }
  }
  out.writeln('\n## 谨慎动作的提示\n');
  for (final e in catalog.where((e) => e.warning.isNotEmpty)) {
    out.writeln('- **${e.name}**　${e.warning}');
  }
  target.writeAsStringSync(out.toString());
}
