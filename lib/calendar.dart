import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'catalog.dart';
import 'store.dart';
import 'nutrition.dart';
import 'painter.dart';
import 'journal.dart';

class ActivityCalendar extends StatefulWidget {
  const ActivityCalendar({super.key});
  @override
  State<ActivityCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<ActivityCalendar> {
  DateTime month = shanghaiNow();
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void shift(int? offset) {
    setState(
      () => month = offset == null
          ? shanghaiNow()
          : DateTime.utc(month.year, month.month + offset),
    );
    if (scroll.hasClients) scroll.jumpTo(0);
    if (offset == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = todayKey.currentContext;
        if (target != null) Scrollable.ensureVisible(target, alignment: .5);
      });
    }
  }

  final todayKey = GlobalKey();
  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final first = DateTime.utc(month.year, month.month);
    final last = DateTime.utc(month.year, month.month + 1, 0);
    final start = first.weekday - 1;
    final weeks = ((last.day + start) / 7).ceil();
    final today = dayKey();
    final dates = [
      for (var d = 1; d <= last.day; d++)
        DateTime.utc(month.year, month.month, d),
    ];
    final days = store.trainingDates;
    final total = dates.where((d) => days.contains(dayKey(d))).length;
    final meals = dates.fold<int>(
      0,
      (n, d) =>
          n +
          Nutrition.meals
              .take(3)
              .where(
                (m) => m.status(store.day(dayKey(d)).values) == Verdict.pass,
              )
              .length,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1060),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${month.year} 年 ${month.month} 月',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 23,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '上个月',
                    onPressed: () => shift(-1),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  TextButton(
                    onPressed: () => shift(null),
                    child: const Text('今天'),
                  ),
                  IconButton(
                    tooltip: '下个月',
                    onPressed: () => shift(1),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 9),
              child: Row(
                children: [
                  const Icon(
                    Icons.fitness_center_rounded,
                    size: 15,
                    color: cobalt,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '训练 $total 天',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 18),
                  const Icon(Icons.restaurant_rounded, size: 15, color: cobalt),
                  const SizedBox(width: 6),
                  Text(
                    '正餐合格 $meals 餐',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Material(
                color: Colors.white,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(19),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SizedBox(
                      height: 36,
                      child: Row(
                        children: [
                          for (final w in '一二三四五六日'.split(''))
                            Expanded(
                              child: Center(
                                child: Text(
                                  w,
                                  style: const TextStyle(
                                    color: muted,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: scroll,
                        child: Column(
                          children: [
                            for (int i = 0; i < weeks; i++)
                              Row(
                                children: [
                                  for (int j = 0; j < 7; j++)
                                    Expanded(
                                      child: Builder(
                                        builder: (context) {
                                          final ix = i * 7 + j - start;
                                          if (ix < 0 || ix >= dates.length) {
                                            return const SizedBox.shrink();
                                          }
                                          final date = dates[ix];
                                          final key = dayKey(date);
                                          return _Cell(
                                            date,
                                            store,
                                            days.contains(key),
                                            today == key,
                                            key: today == key
                                                ? todayKey
                                                : ValueKey(key),
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            const SizedBox(height: 15),
                            Wrap(
                              spacing: 14,
                              runSpacing: 4,
                              alignment: WrapAlignment.center,
                              children: [
                                for (final v in [
                                  Verdict.pass,
                                  Verdict.fail,
                                  Verdict.empty,
                                ])
                                  Text(
                                    '●  ${v.label}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: statusColor(v),
                                    ),
                                  ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                '点早、中、晚记录饮食，点日期查看当天训练',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final DateTime date;
  final LibraryStore store;
  final bool trained, today;
  const _Cell(this.date, this.store, this.trained, this.today, {super.key});
  @override
  Widget build(BuildContext context) {
    final id = dayKey(date);
    final log = store.day(id);
    final restNote = trained ? '' : log.restNote.trim();
    final moves = store.movesOn(id).map(byId).toList();
    final regions = {for (final e in moves) ...e.regions}.toList();
    final cols = regions.length <= 2
        ? 1
        : regions.length <= 6
        ? 2
        : 3;
    final rows = (regions.length / cols).ceil();
    void open([int? meal]) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => DayPage(date, meal: meal)),
    );
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final names = moves.length < 2 || (wide && moves.length <= 3)
        ? moves.map((e) => e.shortName).join('、')
        : '${moves.first.shortName} +${moves.length - 1}';
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.12,
      child: InkWell(
        key: ValueKey('date-$id'),
        onTap: () => open(),
        child: Container(
          height: 112,
          decoration: BoxDecoration(
            color: today ? const Color(0xffedf3ff) : null,
            border: Border.all(
              color: today ? cobalt : const Color(0xffedf0f6),
              width: today ? 1.2 : .5,
            ),
            borderRadius: today ? BorderRadius.circular(9) : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
          child: Column(
            children: [
              Container(
                height: 23,
                width: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: today ? cobalt : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${date.day}',
                  style: TextStyle(
                    color: today ? Colors.white : ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              SizedBox(
                height: 26,
                child: Row(
                  children: [
                    for (final (i, m) in Nutrition.meals.take(3).indexed)
                      Expanded(
                        child: Semantics(
                          label: '${m.name} ${m.status(log.values).label}',
                          button: true,
                          child: GestureDetector(
                            key: ValueKey('$id-${m.key}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => open(i),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '早中晚'[i],
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor(m.status(log.values)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (restNote.isNotEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      restNote.replaceAll(RegExp(r'\s+'), ' '),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.2,
                        color: ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int r = 0; r < rows; r++)
                        SizedBox(
                          height: rows == 3 ? 11 : 16,
                          child: Row(
                            children: [
                              for (final region
                                  in regions.skip(r * cols).take(cols))
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(.5),
                                    child: RegionTag(region, compact: true),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              SizedBox(
                height: 20,
                child: Center(
                  child: trained && names.isNotEmpty
                      ? FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            names,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            trained ? '已训练' : '未训练',
                            style: TextStyle(
                              fontSize: 11,
                              color: trained ? cobalt : const Color(0xff818da3),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
