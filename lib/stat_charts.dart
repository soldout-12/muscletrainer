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

// Keep the angles proportional to the original counts even when the
// displayed percentages have been rounded.
class _Slice {
  final String name;
  final double sweep;
  final String percent;
  late final Color color;
  late final double mid;
  late final double font;
  late final Offset anchor;
  Offset? outside;

  _Slice(this.name, int count, int total)
    : sweep = math.pi * 2 * count / total,
      percent = count * 100 < total
          ? '<1%'
          : count < total && count * 200 >= total * 199
          ? '>99%'
          : '${(count * 100 / total).round()}%' {
    final (fg, bg) = regionColors[name]!;
    color = Color.lerp(fg, bg, .09)!;
  }

  void place(double angle, double diameter) {
    mid = angle;
    final radius = diameter * (sweep < .46 ? .39 : .36);
    anchor = Offset.fromDirection(angle, radius);
    final ideal = (diameter * .05).clamp(13.0, 17.0);
    if (sweep >= math.pi) {
      font = ideal;
      return;
    }
    // The two lines remain upright. Project their bounding rectangle
    // onto both radial edge normals, leaving room for the white gap.
    final room = radius * math.sin(sweep / 2) - 2.1;
    double limit(double edge) =>
        room / (1.02 * math.sin(edge).abs() + 1.16 * math.cos(edge).abs());
    font = math.min(
      ideal,
      math.min(limit(mid - sweep / 2), limit(mid + sweep / 2)),
    );
  }
}

class RegionRing extends StatelessWidget {
  final Map<String, int> counts;
  const RegionRing(this.counts, {super.key});
  @override
  Widget build(BuildContext context) {
    final entries = counts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) return const SizedBox.shrink();
    final total = entries.fold<int>(0, (n, e) => n + e.value);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 332),
        child: LayoutBuilder(
          builder: (context, box) {
            final size = box.maxWidth;
            final slices = [
              for (final e in entries) _Slice(e.key, e.value, total),
            ];
            // Keep adjacent narrow slices near twelve o'clock where horizontal
            // labels have the most space, e.g. two 5% regions on a phone.
            final tail = slices
                .where((e) => e.sweep < .46)
                .fold<double>(0, (n, e) => n + e.sweep);
            var angle = -math.pi / 2 + tail / 2;
            for (final item in slices) {
              item.place(
                slices.length == 1 ? -math.pi / 2 : angle + item.sweep / 2,
                size,
              );
              angle += item.sweep;
            }
            final tiny = slices.where((s) => s.font < 10.5).toList()
              ..sort((a, b) => a.anchor.dx.compareTo(b.anchor.dx));
            final head = tiny.isEmpty ? 0.0 : 56.0;
            final origin = Offset(size / 2, size / 2 + head);
            final slot = math.min(54.0, size / math.max(1, tiny.length));
            for (final (i, s) in tiny.indexed) {
              s.outside = Offset(
                size / 2 + slot * (i - (tiny.length - 1) / 2),
                16,
              );
            }
            return SizedBox(
              width: size,
              height: size + head,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _Bands(slices, origin, size)),
                  ),
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: origin,
                      width: size * .37,
                      height: size * .37,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${slices.length}',
                            style: const TextStyle(
                              fontSize: 29,
                              height: 1.12,
                              fontWeight: FontWeight.w800,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            '个部位',
                            style: TextStyle(fontSize: 13, color: muted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (final s in slices) _label(s, origin, slot),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _label(_Slice slice, Offset center, double slot) {
    final small = slice.outside != null;
    final f = small ? 12.0 : slice.font;
    final color = small ? regionColors[slice.name]!.$1 : Colors.white;
    return Positioned.fromRect(
      rect: Rect.fromCenter(
        center: slice.outside ?? center + slice.anchor,
        width: small ? slot - 2 : f * 2.14,
        height: f * 2.34,
      ),
      child: Semantics(
        label: '${slice.name} ${slice.percent}',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                slice.name,
                key: ValueKey('region-${slice.name}'),
                style: TextStyle(
                  fontSize: f,
                  height: 1.1,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              Text(
                slice.percent,
                key: ValueKey('share-${slice.name}'),
                style: TextStyle(
                  fontSize: f,
                  height: 1.18,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bands extends CustomPainter {
  final List<_Slice> slices;
  final Offset origin;
  final double diameter;
  _Bands(this.slices, this.origin, this.diameter);
  @override
  bool shouldRepaint(_Bands old) =>
      slices != old.slices || origin != old.origin;
  @override
  void paint(Canvas canvas, Size size) {
    final radius = diameter * .353;
    final rect = Rect.fromCircle(center: origin, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = diameter * .28;
    for (final slice in slices) {
      final gap = slices.length == 1
          ? 0.0
          : math.min(2.3 / radius, slice.sweep * .15);
      canvas.drawArc(
        rect,
        slice.mid - (slice.sweep - gap) / 2,
        slice.sweep - gap,
        false,
        paint..color = slice.color,
      );
      // Only exceptionally thin sectors need a callout, directly above
      // their arc. No minimum wedge angle or separate legend is used.
      final point = slice.outside;
      if (point != null) {
        final edge = origin + Offset.fromDirection(slice.mid, diameter * .493);
        final line = Paint()
          ..color = slice.color
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round;
        final elbow = Offset(edge.dx, origin.dy - diameter / 2 - 3);
        canvas.drawLine(edge, elbow, line);
        canvas.drawLine(elbow, point + const Offset(0, 17), line);
        canvas.drawCircle(edge, 2.2, line);
      }
    }
  }
}
