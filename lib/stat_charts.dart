import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'painter.dart';
import 'stat_data.dart';
import 'store.dart';

class HistoryPlot extends StatefulWidget {
  final List<double?> data;
  final List<double?>? overlay;
  final Report report;
  final String unit;
  final Color color;
  final bool line;
  final ValueChanged<int> jump;
  final String empty;
  const HistoryPlot(
    this.report,
    this.data,
    this.unit,
    this.jump, {
    this.color = cobalt,
    this.overlay,
    this.line = false,
    this.empty = '暂无记录',
    super.key,
  });
  @override
  State<HistoryPlot> createState() => _PlotState();
}

class _PlotState extends State<HistoryPlot> {
  int? picked;
  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final r = widget.report;
    final filled = data.whereType<double>();
    if (filled.isEmpty) {
      return Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: Text(
          widget.empty,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, fontSize: 13, height: 1.6),
        ),
      );
    }
    final last = picked != null && picked! < data.length
        ? picked!
        : data.lastIndexWhere((v) => v != null);
    final value = data[last];
    final avg = average(data)!;
    final scale = [...data, ...?widget.overlay].whereType<double>();
    final high = scale.reduce(math.max);
    final low = widget.line ? scale.reduce(math.min) : 0.0;
    Widget tick(double v) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        number(v),
        style: const TextStyle(fontSize: 11, color: muted),
      ),
    );

    final future = r.buckets[last].isEmpty;
    final detail = value == null ? '未记录' : '${number(value)} ${widget.unit}';
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '均值  ${number(avg)} ${widget.unit}',
                style: const TextStyle(fontSize: 12.5, color: muted),
              ),
            ),
            InkWell(
              key: const ValueKey('plot-open'),
              onTap: future ? null : () => widget.jump(last),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${r.bucketName(last)}   $detail',
                      style: const TextStyle(
                        fontSize: 13,
                        color: cobalt,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (!future)
                      const Icon(Icons.chevron_right, size: 16, color: cobalt),
                  ],
                ),
              ),
            ),
          ],
        ),
        Row(
          children: [
            SizedBox(
              width: 34,
              height: 130,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 3, 6, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: high == low
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.spaceBetween,
                  children: [
                    tick(high),
                    if (high != low) ...[
                      if (widget.line) tick((high + low) / 2),
                      tick(low),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  void pick(Offset pos) {
                    final k = (pos.dx / box.maxWidth * data.length)
                        .floor()
                        .clamp(0, data.length - 1);
                    if (r.buckets[k].isNotEmpty && k != picked) {
                      setState(() => picked = k);
                    }
                  }

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => pick(d.localPosition),
                    onHorizontalDragUpdate: (d) => pick(d.localPosition),
                    child: CustomPaint(
                      size: Size(box.maxWidth, 130),
                      painter: _Plot(
                        data,
                        widget.overlay,
                        widget.color,
                        widget.line,
                        last,
                        avg,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            const SizedBox(width: 34),
            for (int i = 0; i < data.length; i++)
              Expanded(
                child: Center(
                  child: OverflowBox(
                    maxWidth: 32,
                    minWidth: 0,
                    maxHeight: 19,
                    minHeight: 0,
                    fit: OverflowBoxFit.deferToChild,
                    child: Text(
                      (data.length <= 12 || i % 5 == 0) ? r.tick(i) : '',
                      style: TextStyle(
                        fontSize: 11,
                        color: i == last ? ink : muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Plot extends CustomPainter {
  final List<double?> ys;
  final List<double?>? other;
  final Color color;
  final bool line;
  final int picked;
  final double avg;
  _Plot(this.ys, this.other, this.color, this.line, this.picked, this.avg);
  @override
  bool shouldRepaint(_Plot old) => true;
  @override
  void paint(Canvas canvas, Size size) {
    final all = [...ys, ...?other].whereType<double>();
    final bottom = line ? all.reduce(math.min) : 0.0;
    final top = all.reduce(math.max);
    final step = size.width / ys.length;
    double x(int i) => (i + .5) * step;
    double y(double n) => top == bottom
        ? (top == 0 ? size.height - 6 : size.height / 2)
        : size.height - 7 - (n - bottom) / (top - bottom) * (size.height - 17);
    final pen = Paint()..strokeCap = StrokeCap.round;
    void horizontal(double pos, Color c, double width) {
      canvas.drawLine(
        Offset(0, pos),
        Offset(size.width, pos),
        pen
          ..color = c
          ..strokeWidth = width,
      );
    }

    if (line) {
      for (int i = 0; i < 3; i++) {
        horizontal(10 + (size.height - 17) * i / 2, wash, 1.4);
      }
      canvas.drawLine(
        Offset(x(picked), 6),
        Offset(x(picked), size.height),
        pen
          ..color = color.withAlpha(42)
          ..strokeWidth = 1,
      );
      void curve(List<double?> values, Color tint, bool dots) {
        Offset? prev;
        for (final (i, n) in values.indexed) {
          if (n == null) continue;
          final point = Offset(x(i), y(n));
          if (prev != null) {
            canvas.drawLine(
              prev,
              point,
              pen
                ..color = tint
                ..strokeWidth = 2.4,
            );
          }
          prev = point;
        }
        if (!dots) return;
        for (final (i, n) in values.indexed) {
          if (n == null) continue;
          final pos = Offset(x(i), y(n));
          if (i == picked) {
            canvas.drawCircle(pos, 8, pen..color = tint.withAlpha(30));
          }
          canvas.drawCircle(pos, i == picked ? 5 : 3.4, pen..color = tint);
          canvas.drawCircle(
            pos,
            i == picked ? 2.5 : 1.7,
            pen..color = Colors.white,
          );
        }
      }

      if (other != null) curve(other!, const Color(0xfff29447), false);
      curve(ys, color, true);
    } else {
      final width = (step * .58).clamp(3.0, 20.0);
      for (final (i, n) in ys.indexed) {
        void bar(double start, Color c) => canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              x(i) - width / 2,
              start,
              x(i) + width / 2,
              size.height,
            ),
            Radius.circular(width / 2),
          ),
          pen..color = c,
        );
        bar(3, const Color(0xffeff3f8));
        if (n != null && n > 0) {
          bar(y(n), i == picked ? color : color.withAlpha(183));
        }
        if (i == picked) {
          canvas.drawCircle(
            Offset(x(i), n == null ? size.height - 3 : y(n)),
            3.2,
            pen..color = color,
          );
        }
      }
      for (double dx = 0; dx < size.width; dx += 7) {
        canvas.drawLine(
          Offset(dx, y(avg)),
          Offset(dx + 3, y(avg)),
          pen
            ..color = muted.withAlpha(148)
            ..strokeWidth = 1,
        );
      }
    }
  }
}

class Ring extends CustomPainter {
  final Map<String, int> parts;
  Ring(this.parts);
  @override
  bool shouldRepaint(Ring old) => parts != old.parts;
  @override
  void paint(Canvas c, Size s) {
    final center = s.center(Offset.zero), radius = s.shortestSide * .39;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final brush = Paint()
      ..strokeWidth = s.shortestSide * .21
      ..style = PaintingStyle.stroke;
    final total = parts.values.fold(0, (a, b) => a + b);
    double start = -math.pi / 2;
    for (final e in parts.entries) {
      final angle = 2 * math.pi * e.value / total;
      final gap = parts.length == 1 ? 0.0 : math.min(.036, angle * .18);
      final (fg, bg) = regionColors[e.key]!;
      c.drawArc(
        rect,
        start + gap / 2,
        angle - gap,
        false,
        brush..color = Color.lerp(fg, bg, .23)!,
      );
      start += angle;
    }
  }
}
