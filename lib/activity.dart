import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'store.dart';
import 'catalog.dart';
import 'painter.dart';
import 'motion.dart';
import 'demo.dart';
import 'nutrition.dart';
import 'journal.dart';
import 'stat_data.dart';
import 'stat_charts.dart';
import 'muscle_map.dart';

const _title = TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: ink);
const _hint = TextStyle(fontSize: 12, color: muted, height: 1.5);
const _green = Color(0xff149576);
const _purple = Color(0xff7756cb);
Widget _panel(List<Widget> children) => Container(
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget _switch(
  List<String> options,
  int index,
  ValueChanged<int> changed, {
  bool stretch = false,
}) {
  final children = <Widget>[];
  for (final (i, s) in options.indexed) {
    final selected = i == index;
    final item = Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => changed(i),
        child: Container(
          alignment: Alignment.center,
          height: stretch ? 37 : 30,
          padding: EdgeInsets.symmetric(horizontal: stretch ? 5 : 11),
          decoration: BoxDecoration(
            color: selected ? Colors.white : null,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x100c2854),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              s,
              style: TextStyle(
                fontSize: stretch ? 14 : 13,
                color: selected ? cobalt : muted,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
    children.add(stretch ? Expanded(child: item) : item);
  }
  return Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0xffe6ecf6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: stretch ? MainAxisSize.max : MainAxisSize.min,
      children: children,
    ),
  );
}

void _open(BuildContext context, DateTime date, {int? meal}) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => DayPage(date, meal: meal)),
);

class ActivityStats extends StatefulWidget {
  final bool active;
  const ActivityStats({super.key, this.active = true});
  @override
  State<ActivityStats> createState() => _ActivityStatsState();
}

class _ActivityStatsState extends State<ActivityStats> {
  Span span = Span.month;
  DateTime? selected;
  int tab = 0, metric = 0, body = 0;
  String nutrient = 'protein';
  Move? choice;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void change(VoidCallback fn) {
    setState(fn);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final today = midnight(shanghaiNow());
    final period = Period(span, selected ?? today);
    final store = context.watch<LibraryStore>();
    final r = Report(store, period, today);
    final current = period.contains(today);
    void jump(int i) {
      if (r.annual) {
        change(() {
          span = Span.month;
          selected = DateTime.utc(period.start.year, i + 1);
        });
      } else {
        _open(context, r.days[i].date, meal: tab == 1 ? 0 : null);
      }
    }

    final panels = switch (tab) {
      0 => training(r, jump),
      1 => food(r, jump),
      _ => progress(r, jump),
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 14, 10),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '数据统计',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                      ),
                    ),
                  ),
                  _switch(
                    ['周', '月', '年'],
                    span.index,
                    (i) => change(() {
                      if (!current) selected = period.start;
                      span = Span.values[i];
                      if (Period(span, selected ?? today).contains(today)) {
                        selected = null;
                      }
                    }),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _switch(
                ['训练概览', '饮食分析', '动作进展'],
                tab,
                (i) => change(() => tab = i),
                stretch: true,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  tooltip: '上一期',
                  onPressed: () => change(() => selected = period.shift(-1)),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: () => change(() => selected = null),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        period.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '下一期',
                  onPressed: current
                      ? null
                      : () => change(() => selected = period.shift(1)),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
                if (!current)
                  TextButton(
                    onPressed: () => change(() => selected = null),
                    child: Text('本${['周', '月', '年'][span.index]}'),
                  ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) {
                  final wide = box.maxWidth >= 760;
                  Widget stack(List<Widget> children) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in children)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: item,
                        ),
                    ],
                  );
                  return SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(13, 0, 13, 22),
                    child: wide && panels.length > 1
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: stack([panels.first, ...panels.skip(2)]),
                              ),
                              const SizedBox(width: 14),
                              Expanded(child: panels[1]),
                            ],
                          )
                        : stack(panels),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget metricTile(
    int i,
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    final on = i == metric;
    return Expanded(
      child: Semantics(
        selected: on,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => metric = i),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
            decoration: BoxDecoration(
              color: on ? color.withAlpha(19) : null,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(icon, size: 14, color: on ? color : muted),
                      const SizedBox(width: 4),
                      Text(label, style: _hint),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: on ? color : ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> training(Report r, ValueChanged<int> jump) {
    final count = r.training.length, week = span == Span.week;
    final times = r.times, volume = r.volume;
    final data = r.series(
      (d) => switch (metric) {
        0 => d.trained ? 1.0 : null,
        1 => d.minutes,
        _ => d.volume,
      },
    );
    final counts = r.regions.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final hits = counts.fold(0, (n, e) => n + e.value);
    final onlyNotes = r.training.any(
      (d) => d.moves.any((m) => d.logs.every((e) => e.move != m)),
    );
    final plot = metric == 0 && !r.annual
        ? r.series((d) => d.trained ? d.moves.length.toDouble() : null)
        : data;
    final unit = [r.annual ? '天' : '项', '分钟', 'kg'][metric];
    return [
      _panel([
        Row(
          children: [
            metricTile(
              0,
              Icons.calendar_today_outlined,
              '训练天数',
              week ? '$count / 3 天' : '$count 天',
              _green,
            ),
            metricTile(
              1,
              Icons.schedule_rounded,
              '训练时长',
              times == null
                  ? '—'
                  : times >= 120
                  ? '${number(times / 60)} h'
                  : '${number(times)} 分',
              _purple,
            ),
            metricTile(
              2,
              Icons.fitness_center,
              '训练容量',
              volume == null
                  ? '—'
                  : volume >= 1000
                  ? '${number(volume / 1000)} t'
                  : '${number(volume)} kg',
              cobalt,
            ),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: Text(
                [r.annual ? '每月训练天数' : '每日动作数', '训练时长', '容量趋势'][metric],
                style: _title,
              ),
            ),
            if (week) Text('连续训练 ${r.streak} 周', style: _hint),
          ],
        ),
        HistoryPlot(
          r,
          plot,
          unit,
          jump,
          key: ValueKey('${r.period.start}$span$metric'),
          color: [_green, _purple, cobalt][metric],
          line: metric == 2,
          empty: ['还没有训练记录，去日历添加动作吧', '在日历的训练页填写总时长', '在日历的动作下记录重量与次数'][metric],
        ),
        const SizedBox(height: 12),
        if (metric == 0)
          Text('共 ${r.moves.length} 个动作 · ${r.sets} 组', style: _hint),
        if (metric == 1)
          Text(
            '按日历填写的分钟数统计，已填 ${r.training.where((d) => d.minutes != null).length} / $count 天',
            style: _hint,
          ),
        if (metric == 2)
          const Text('记录重量 × 次数，单侧次数相加。仅计负重组，不含计时和辅助重量。', style: _hint),
        if (onlyNotes && metric != 1)
          const Text('只有备注的动作不计入组数和容量。', style: _hint),
      ]),
      _panel([
        Row(
          children: [
            const Expanded(child: Text('训练部位', style: _title)),
            _switch(['占比', '热力图'], body, (i) => setState(() => body = i)),
          ],
        ),
        const SizedBox(height: 14),
        if (hits == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Center(child: Text('添加动作后可查看部位分布', style: _hint)),
          )
        else if (body == 0) ...[
          Row(
            children: [
              Expanded(
                flex: 5,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: CustomPaint(
                        painter: Ring(Map.fromEntries(counts)),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${counts.length}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text('个部位', style: _hint),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    for (final e in counts)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              height: 9,
                              width: 9,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color.lerp(
                                  regionColors[e.key]!.$1,
                                  regionColors[e.key]!.$2,
                                  .23,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(e.key, style: const TextStyle(fontSize: 13)),
                            const Spacer(),
                            Text(
                              '${(e.value * 100 / hits).round()}%',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('同一天同一动作计一次，涉及多个部位时分别计数。', style: _hint),
        ] else ...[
          CustomPaint(
            painter: MuscleMap(
              r.regions,
              DefaultTextStyle.of(context).style.fontFamily,
            ),
            size: const Size(double.infinity, 224),
          ),
          const SizedBox(height: 8),
          const Text(
            '颜色越深，训练越频繁。全身动作不分摊到局部。',
            style: _hint,
            textAlign: TextAlign.center,
          ),
        ],
      ]),
      if (r.annual) yearGrid(r, jump),
      if (r.training.isNotEmpty)
        _panel([
          const Text('最近训练', style: _title),
          for (final d in r.training.reversed.take(3))
            ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: () => _open(context, d.date),
              title: Text(
                d.moves.isEmpty
                    ? '已训练'
                    : d.moves.map((m) => byId(m).shortName).join('、'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14),
              ),
              leading: Text(shortDate(d.date), style: _hint),
              trailing: const Icon(Icons.chevron_right_rounded, color: muted),
            ),
        ]),
    ];
  }

  Widget yearGrid(Report r, ValueChanged<int> jump) => _panel([
    const Text('年度训练图', style: _title),
    const SizedBox(height: 12),
    for (int i = 0; i < 12; i++)
      InkWell(
        onTap: r.buckets[i].isEmpty ? null : () => jump(i),
        child: SizedBox(
          height: 22,
          child: Row(
            children: [
              SizedBox(width: 38, child: Text('${i + 1} 月', style: _hint)),
              for (int j = 0; j < 31; j++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: j >= r.buckets[i].length
                            ? Colors.transparent
                            : r.buckets[i][j].trained
                            ? _green
                            : wash,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    const SizedBox(height: 8),
    const Text('每格代表一天，点月份查看月报。', style: _hint),
  ]);
  List<Widget> food(Report r, ValueChanged<int> jump) {
    const options = {
      'protein': '蛋白质',
      'carbs': '碳水',
      'water': '饮水',
      'energy': '热量',
      'fat': '脂肪',
      'creatine': '肌酸',
      'weight': '晨起体重',
    };
    final w = nutrient == 'weight';
    final target = r.days.first.target(nutrient);
    final values = r.series(
      (d) => d.intake(nutrient) == null ? null : d.intake(nutrient)! / 100,
      mean: true,
    );
    final logged = r.days.where((d) => d.intake(nutrient) != null);
    final success = logged.where((d) => d.pass(nutrient)).length;
    final unit = target?.unit ?? 'kg';
    final meals = Nutrition.meals.take(3);
    final breakfast = r.days.where((d) => d.filled(meals.first)).length;
    return [
      _panel([
        Row(
          children: [
            Expanded(child: Text(w ? '体重变化' : '摄入趋势', style: _title)),
            DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: nutrient,
                isDense: true,
                style: DefaultTextStyle.of(context).style.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: cobalt,
                ),
                icon: const Icon(Icons.expand_more, color: cobalt),
                items: [
                  for (final e in options.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (k) => setState(() => nutrient = k!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          w
              ? '称重 ${logged.length} 天'
              : '达标 $success 天   ·   已填 ${logged.length} 天',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          w
              ? (r.annual ? '按月显示平均体重' : '蓝线为体重，橙线为近 7 天已填均值')
              : nutrient == 'water'
              ? '休息日 ${Nutrition.water(false).range} · 训练日 ${Nutrition.water(true).range}'
              : '每日目标 ${target!.range}',
          style: _hint,
        ),
        HistoryPlot(
          r,
          values,
          unit,
          jump,
          key: ValueKey('${r.period.label}$nutrient'),
          line: true,
          overlay: w && !r.annual ? r.series((d) => r.rolling(d.date)) : null,
          empty: '日历 → 饮食，填写${options[nutrient]}后可查看趋势',
        ),
        if (r.annual && !w) const Text('每月按有记录的日期取平均。', style: _hint),
      ]),
      _panel([
        const Text('三餐达标', style: _title),
        for (final meal in meals)
          Builder(
            builder: (_) {
              final filled = r.days.where((d) => d.filled(meal));
              final pass = filled
                  .where((d) => meal.status(d.values) == Verdict.pass)
                  .length;
              return Padding(
                padding: const EdgeInsets.only(top: 17),
                child: Row(
                  children: [
                    SizedBox(
                      width: 50,
                      child: Text(
                        meal.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: filled.isEmpty ? 0 : pass / filled.length,
                        backgroundColor: wash,
                        color: _green,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    SizedBox(
                      width: 88,
                      child: Text(
                        filled.isEmpty ? '未填写' : '$pass / ${filled.length} 餐',
                        textAlign: TextAlign.end,
                        style: _hint,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        const SizedBox(height: 13),
        const Text('仅比较蛋白质和碳水都已填写的正餐。', style: _hint),
        const Divider(height: 29, color: wash),
        Row(
          children: [
            Expanded(
              child: Text(
                '早餐打卡率   ${(breakfast * 100 / r.days.length).round()}%',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text('$breakfast / ${r.days.length} 天', style: _hint),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '截至 ${shortDate(r.days.last.date)}，近 14 天蛋白质达标 ${r.protein14} 天',
          style: _hint,
        ),
      ]),
      _panel([
        const Text('每日饮食', style: _title),
        for (final d in r.days.reversed.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Text(shortDate(d.date), style: _hint),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final m in meals)
                  Text(
                    m.name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: statusColor(m.status(d.values)),
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
            trailing: const Icon(Icons.chevron_right_rounded, color: muted),
            onTap: () => _open(context, d.date, meal: 0),
          ),
      ]),
    ];
  }

  List<Widget> progress(Report r, ValueChanged<int> jump) {
    final options = {...r.moves, Move.bench, Move.press, Move.pull};
    final m = options.contains(choice) ? choice! : options.first;
    final ex = byId(m);
    final dates = r.days.where((d) => d.moves.contains(m)).toList();
    final records = dates.where((d) => d.best(m) != null);
    final assisted = m == Move.assisted;
    final weighted = assisted || records.any((d) => d.best(m)!.kg > 0);
    final unit = weighted
        ? 'kg'
        : m.timed
        ? '秒'
        : '次';
    Effort? best(Iterable<StatDay> days) => days
        .map((d) => d.best(m))
        .whereType<Effort>()
        .fold<Effort?>(
          null,
          (a, b) => a == null || LogEntry.better(b, a, m) ? b : a,
        );
    double? score(Effort? e) => e == null
        ? null
        : weighted
        ? e.kg
        : e.score.toDouble();
    final points = [for (final b in r.buckets) score(best(b))];
    final pr = best(dates);
    final diff = records.length > 1
        ? score(records.last.best(m))! - score(records.first.best(m))!
        : null;
    final label = assisted
        ? '最低辅助重量'
        : weighted
        ? '单组最高重量'
        : m.timed
        ? '最长支撑时间'
        : '单组最多次数';
    return [
      _panel([
        DropdownButtonHideUnderline(
          child: DropdownButton<Move>(
            value: m,
            isExpanded: true,
            menuMaxHeight: 390,
            style: DefaultTextStyle.of(context).style.merge(_title),
            icon: const Icon(Icons.keyboard_arrow_down_rounded, color: cobalt),
            items: [
              for (final id in options)
                DropdownMenuItem(
                  value: id,
                  child: Text(byId(id).name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) => change(() => choice = id),
          ),
        ),
        Row(
          children: [
            const Icon(
              Icons.emoji_events_outlined,
              color: Color(0xffb4791d),
              size: 19,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                '阶段最佳  ${pr?.describe(m) ?? "—"}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '训练 ${dates.length} 天   ·   $label${diff == null ? "" : "   ${diff > 0 ? "+" : ""}${number(diff)} $unit"}',
          style: _hint,
        ),
        HistoryPlot(
          r,
          points,
          unit,
          jump,
          key: ValueKey('${r.period.label}$m'),
          line: true,
          empty: '在日历中保存具体组数后，\n这里会显示动作进展。',
        ),
        if (diff != null)
          Text(
            '变化按首末记录日比较${assisted ? "，辅助重量越低表示需要的辅助越少" : ""}。',
            style: _hint,
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            icon: const Icon(Icons.history, size: 18),
            label: const Text('动作详情与全部历史'),
            onPressed: () => openDemo(context, ex),
          ),
        ),
      ]),
      _panel([
        const Text('训练明细', style: _title),
        if (dates.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 15),
            child: Text('本期还没有这个动作的记录。', style: _hint),
          ),
        for (final d in dates.reversed.take(6))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${d.date.month} 月 ${d.date.day} 日',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              [
                for (final l in d.logs.where((l) => l.move == m))
                  l.sets.map((s) => s.describe(m)).join('，'),
                if (d.notes[m]?.trim().isNotEmpty == true) d.notes[m]!,
                if (d.best(m) == null && d.notes[m]?.trim().isNotEmpty != true)
                  '已添加动作',
              ].join('\n'),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: _hint,
            ),
            trailing: const Icon(Icons.chevron_right_rounded, color: muted),
            onTap: () => _open(context, d.date),
          ),
        if (dates.length > 6)
          TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (ctx) => SafeArea(
                child: ListView(
                  children: [
                    for (final d in dates.reversed)
                      ListTile(
                        title: Text(dayKey(d.date)),
                        subtitle: Text(
                          d.best(m)?.describe(m) ?? d.notes[m] ?? '',
                        ),
                        onTap: () {
                          Navigator.pop(ctx);
                          _open(context, d.date);
                        },
                      ),
                  ],
                ),
              ),
            ),
            child: Text('查看全部 ${dates.length} 天'),
          ),
      ]),
    ];
  }
}
