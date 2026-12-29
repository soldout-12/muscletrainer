import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'ai_chat.dart';
import 'store.dart';
import 'nutrition.dart';
import 'painter.dart';
import 'day_training.dart';
import 'daily_number.dart';

Color statusColor(Verdict v) => switch (v) {
  Verdict.empty => const Color(0xff8490a4),
  Verdict.pass => const Color(0xff07804f),
  Verdict.fail => const Color(0xffc3343a),
};

class DayPage extends StatelessWidget {
  final DateTime date;
  final int? meal;
  const DayPage(this.date, {super.key, this.meal});
  @override
  Widget build(BuildContext context) {
    final id = dayKey(date);
    return DefaultTabController(
      length: 2,
      initialIndex: meal == null ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              tooltip: 'AI 对话',
              onPressed: () => openAiChat(context, selected: date),
              icon: const Icon(Icons.auto_awesome_outlined, color: cobalt),
            ),
          ],
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${date.year} 年 ${date.month} 月 ${date.day} 日   周${"一二三四五六日"[date.weekday - 1]}',
            ),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: '饮食'),
              Tab(text: '训练'),
            ],
            dividerColor: Colors.transparent,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: TabBarView(children: [Diet(id, meal), DailyTraining(id)]),
            ),
          ),
        ),
      ),
    );
  }
}

class Diet extends StatefulWidget {
  final String id;
  final int? meal;
  const Diet(this.id, this.meal, {super.key});
  @override
  State<Diet> createState() => _DietState();
}

class _DietState extends State<Diet> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  final anchors = List.generate(Nutrition.meals.length, (_) => GlobalKey());
  late int? focus = widget.meal;
  @override
  void initState() {
    super.initState();
    final i = focus;
    if (i != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final target = anchors[i].currentContext;
        if (target != null) Scrollable.ensureVisible(target, alignment: .18);
      });
    }
  }

  Widget input(String field, String label, Target target, {int? index}) {
    final store = context.read<LibraryStore>();
    final value = store.day(widget.id).values[field];
    final result = target.judge(value);
    final c = statusColor(result);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          key: ValueKey(field),
          initialValue: value == null ? '' : amount(value),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          inputFormatters: [
            TextInputFormatter.withFunction((old, next) {
              final text = next.text.replaceAll('。', '.').replaceAll('．', '.');
              return RegExp(r'^[0-9]{0,6}(?:\.[0-9]{0,2})?$').hasMatch(text)
                  ? next.copyWith(text: text)
                  : old;
            }),
          ],
          onTap: () => setState(() => focus = index),
          onChanged: (v) => store.intake(widget.id, field, parseIntake(v)),
          decoration: InputDecoration(
            labelText: label,
            suffixText: target.unit,
            hintText: '未填写',
            filled: true,
            fillColor: wash,
            contentPadding: const EdgeInsets.fromLTRB(11, 12, 10, 9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          '目标 ${target.range}',
          style: const TextStyle(fontSize: 12, color: muted),
        ),
        if (target.aim != null)
          Text(
            '参考 ${target.aim} ${target.unit}',
            style: const TextStyle(fontSize: 12, color: muted),
          ),
        const SizedBox(height: 3),
        Text(
          value == null
              ? result.label
              : '${result.label} · ${target.difference(value)}',
          style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget pair(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 12),
      Expanded(child: b),
    ],
  );
  Widget total(String label, Target target, int? value) {
    final result = target.judge(value);
    final color = statusColor(result);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value == null ? '—' : '${amount(value)} g',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
              ),
              Text(
                result.label,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 7),
          LinearProgressIndicator(
            value: ((value ?? 0) / target.high).clamp(0, 1),
            minHeight: 6,
            borderRadius: BorderRadius.circular(5),
            color: color,
            backgroundColor: wash,
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 10,
            children: [
              Text(
                '目标 ${target.range} · 参考 ${target.aim} g',
                style: const TextStyle(fontSize: 12, color: muted),
              ),
              if (value != null)
                Text(
                  target.difference(value),
                  style: TextStyle(
                    fontSize: 12,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget panel(List<Widget> children, {Key? key, bool active = false}) =>
      Container(
        key: key,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            width: 1.5,
            color: active ? cobalt : Colors.transparent,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final store = context.watch<LibraryStore>();
    final values = store.day(widget.id).values;
    final training = store.training(widget.id);
    const title = TextStyle(fontSize: 17, fontWeight: FontWeight.w800);
    return SingleChildScrollView(
      key: const PageStorageKey('diet'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          panel([
            const Row(
              children: [
                Expanded(child: Text('全天摄入', style: title)),
                Text('自动保存', style: TextStyle(fontSize: 12, color: muted)),
              ],
            ),
            total('蛋白质', Nutrition.protein, Nutrition.total(values, true)),
            total('碳水', Nutrition.carbs, Nutrition.total(values, false)),
            const SizedBox(height: 10),
            const Text(
              '含加餐，差值按合格范围的上下限计算。',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ]),
          for (final (i, m) in Nutrition.meals.indexed)
            panel(
              [
                Row(
                  children: [
                    Icon(
                      [
                        Icons.wb_twilight,
                        Icons.wb_sunny_outlined,
                        Icons.dark_mode_outlined,
                        Icons.bakery_dining_outlined,
                      ][i],
                      size: 20,
                      color: cobalt,
                    ),
                    const SizedBox(width: 8),
                    Text(m.name, style: title),
                    if (i == 3)
                      const Text(
                        '  可选',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    const Spacer(),
                    Text(
                      m.status(values).label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: statusColor(m.status(values)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                pair(
                  input(m.field(true), '蛋白质', m.protein, index: i),
                  input(m.field(false), '碳水', m.carbs, index: i),
                ),
              ],
              key: anchors[i],
              active: i == focus,
            ),
          panel([
            const Text('其他全天目标', style: title),
            const SizedBox(height: 4),
            Text(
              training
                  ? '训练日饮水目标已增加 ${Nutrition.trainingExtraMl} ml'
                  : '按全天总量选填，不影响三餐判定',
              style: const TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 15),
            pair(
              input('water', '饮水', Nutrition.water(training)),
              input('energy', '总热量', Nutrition.calories),
            ),
            const SizedBox(height: 15),
            pair(
              input('fat', '脂肪', Nutrition.fat),
              input('creatine', '肌酸', Nutrition.creatine),
            ),
            const SizedBox(height: 16),
            DailyNumber(widget.id, 'weight', '晨起体重', 'kg'),
          ]),
        ],
      ),
    );
  }
}
