import 'motion.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'store.dart';
import 'catalog.dart';
import 'painter.dart';

class Records extends StatelessWidget {
  final Exercise ex;
  const Records(this.ex, {super.key});
  @override
  Widget build(BuildContext context) {
    final rows = context.watch<LibraryStore>().records(ex.id);
    if (rows.isEmpty) {
      return const Text('还没练过这个动作', style: TextStyle(color: muted));
    }
    final last = rows.first;
    final best = rows.reduce(
      (a, b) => LogEntry.better(a.best, b.best, ex.id) ? a : b,
    );
    final points = rows.take(8).toList().reversed.toList();
    final weighted = ex.id == Move.assisted || points.any((p) => p.best.kg > 0);
    final units = ex.id == Move.assisted
        ? '辅助重量 · kg'
        : weighted
        ? '最高重量 · kg'
        : ex.id.timed
        ? '最长支撑 · 秒'
        : '单组最多次数';
    final values = [
      for (final p in points) weighted ? p.best.kg : p.best.score.toDouble(),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('上次 · ${last.date}', style: const TextStyle(color: muted)),
        for (final s in last.sets)
          Text(
            s.describe(ex.id),
            style: const TextStyle(
              fontSize: 16,
              height: 1.7,
              fontWeight: FontWeight.w600,
            ),
          ),
        const SizedBox(height: 10),
        Text(
          '历史最佳   ${best.best.describe(ex.id)}',
          style: const TextStyle(fontWeight: FontWeight.bold, color: mint),
        ),
        const SizedBox(height: 16),
        Text(
          '近 ${points.length} 次  ·  $units',
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        SizedBox(height: 90, child: CustomPaint(painter: Trend(values))),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              points.first.date.substring(5),
              style: const TextStyle(color: muted, fontSize: 12),
            ),
            if (points.length > 1)
              Text(
                last.date.substring(5),
                style: const TextStyle(color: muted, fontSize: 12),
              ),
          ],
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text('查看全部 ${rows.length} 条记录'),
          children: [
            for (final row in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(row.date),
                subtitle: Text(
                  row.sets
                      .map(
                        (s) =>
                            s.describe(ex.id) +
                            (s.rir == null ? '' : ' · 余力 ${s.rir}'),
                      )
                      .join('\n'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class Trend extends CustomPainter {
  final List<double> data;
  Trend(this.data);
  @override
  bool shouldRepaint(Trend old) => old.data != data;
  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    final min = data.reduce(math.min), max = data.reduce(math.max);
    final line = Paint()
      ..strokeWidth = 2.5
      ..color = cobalt
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    for (int i = 0; i < data.length; i++) {
      final x = data.length == 1
          ? size.width / 2
          : 17 + (size.width - 34) * i / (data.length - 1);
      final y =
          30 +
          (size.height - 46) *
              (max == min ? 0.5 : (max - data[i]) / (max - min));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3.5, Paint()..color = cobalt);
      if (i == 0 || i == data.length - 1 || data.length <= 6) {
        final tp = TextPainter(
          text: TextSpan(
            text: number(data[i]),
            style: const TextStyle(
              color: ink,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, y - 22));
        tp.dispose();
      }
    }
    canvas.drawPath(path, line);
  }
}

void openRecord(BuildContext context, Exercise ex, {String? date}) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => RecordPage(ex, date: date)));

class RecordPage extends StatefulWidget {
  final Exercise ex;
  final String? date;
  const RecordPage(this.ex, {super.key, this.date});
  @override
  State<RecordPage> createState() => _RecordPageState();
}

class _RecordPageState extends State<RecordPage> {
  final start = DateTime.now().millisecondsSinceEpoch;
  final weight = TextEditingController(),
      count = TextEditingController(),
      right = TextEditingController(),
      rir = TextEditingController();
  final sets = <Effort>[];
  String? error;
  bool saving = false;
  Exercise get ex => widget.ex;
  @override
  void initState() {
    super.initState();
    final last = context
        .read<LibraryStore>()
        .records(ex.id)
        .where((r) => r.date.compareTo(widget.date ?? dayKey()) <= 0)
        .firstOrNull
        ?.sets
        .lastOrNull;
    if (last != null) {
      weight.text = number(last.kg);
    } else if (ex.tool == '自重' ||
        ex.tool == '弹力带' ||
        ex.id == Move.benchCrunch) {
      weight.text = '0';
    }
  }

  @override
  void dispose() {
    for (final c in [weight, count, right, rir]) {
      c.dispose();
    }
    super.dispose();
  }

  Effort? parse() {
    final kg = double.tryParse(weight.text.trim());
    final left = int.tryParse(count.text),
        other = int.tryParse(right.text),
        r = int.tryParse(rir.text);
    String? issue;
    if (kg == null ||
        !kg.isFinite ||
        kg < 0 ||
        kg > 1000 ||
        (kg * 2) % 1 != 0) {
      issue = '请填写有效重量，按 0.5 kg 递增，自重填 0。';
    } else if (left == null ||
        left < 1 ||
        left > 9999 ||
        (ex.single && (other == null || other < 1 || other > 9999))) {
      issue = ex.id.timed ? '请输入正整数秒数。' : '请输入正整数次数，单侧动作请左右分别填写。';
    } else if (rir.text.isNotEmpty && (r == null || r < 0 || r > 10)) {
      issue = '余力填 0–10 或留空。';
    }
    setState(() => error = issue);
    if (issue != null) return null;
    return Effort(kg!, left!, other: ex.single ? other : null, rir: r);
  }

  void add() {
    final s = parse();
    if (s == null) return;
    setState(() {
      sets.add(s);
      count.clear();
      right.clear();
      rir.clear();
    });
    FocusScope.of(context).unfocus();
  }

  Future<void> save() async {
    if (saving) return;
    final result = [...sets];
    if (result.isEmpty ||
        count.text.isNotEmpty ||
        right.text.isNotEmpty ||
        rir.text.isNotEmpty) {
      final s = parse();
      if (s == null) return;
      result.add(s);
    }
    setState(() => saving = true);
    final ok = await context.read<LibraryStore>().record(
      ex.id,
      result,
      start,
      date: widget.date,
    );
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已保存 ${ex.name} · ${result.length} 组')),
      );
    }
  }

  Widget field(TextEditingController c, String label, {bool decimal = false}) =>
      TextField(
        controller: c,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide.none,
          ),
        ),
      );
  void adjust(double delta) {
    final next = ((double.tryParse(weight.text) ?? 0) + delta).clamp(0, 1000);
    weight.text = number(next);
  }

  @override
  Widget build(BuildContext context) {
    final unit = ex.id.timed ? '秒数' : '次数';
    final last = context
        .read<LibraryStore>()
        .records(ex.id)
        .where((r) => r.date.compareTo(widget.date ?? dayKey()) <= 0)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.date == null ? '记录动作' : '记录动作 · ${widget.date}'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              ex.name,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              '${ex.prescription}  ·  组间休息 ${ex.rest} 秒',
              style: const TextStyle(color: muted),
            ),
            if (last != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '上次  ${last.sets.map((s) => s.describe(ex.id)).join("，")}',
                ),
              ),
            if (ex.warning.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Text(
                  ex.warning,
                  style: const TextStyle(color: Color(0xffb43b20)),
                ),
              ),
            if (ex.single)
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text(equalSides, style: TextStyle(color: cobalt)),
              ),
            for (final (i, s) in sets.indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Text('第 ${i + 1} 组'),
                title: Text(s.describe(ex.id)),
                subtitle: s.rir == null ? null : Text('余力 ${s.rir} 次'),
                trailing: IconButton(
                  tooltip: '移除本组',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => sets.removeAt(i)),
                ),
              ),
            const SizedBox(height: 22),
            Text(
              '第 ${sets.length + 1} 组',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                IconButton(
                  tooltip: '减 0.5 kg',
                  onPressed: () => adjust(-.5),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Expanded(
                  child: field(
                    weight,
                    ex.tool == '哑铃'
                        ? '每只重量（kg）'
                        : ex.id == Move.assisted
                        ? '辅助重量（kg）'
                        : ex.id == Move.isoPulldown
                        ? '两侧挂片总重（kg）'
                        : '额外重量（kg）',
                    decimal: true,
                  ),
                ),
                IconButton(
                  tooltip: '加 0.5 kg',
                  onPressed: () => adjust(.5),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: field(count, ex.single ? '左侧$unit' : unit)),
                if (ex.single) ...[
                  const SizedBox(width: 10),
                  Expanded(child: field(right, '右侧$unit')),
                ],
              ],
            ),
            const SizedBox(height: 12),
            field(rir, '余力次数（可选）'),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  error!,
                  style: const TextStyle(color: Color(0xffb43b20)),
                ),
              ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: saving ? null : add,
              icon: const Icon(Icons.add),
              label: const Text('完成本组，继续下一组'),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: saving ? null : save,
              child: const Text('保存记录'),
            ),
            const SizedBox(height: 12),
            const Text(
              '保存后可在动作详情回看。离开前请先保存本次记录。',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
        ),
      ),
    );
  }
}
