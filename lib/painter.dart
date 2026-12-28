import 'package:flutter/material.dart';

const ink = Color(0xff172848),
    cobalt = Color(0xff3059d9),
    coral = Color(0xffff674f),
    muted = Color(0xff61728c),
    wash = Color(0xfff1f5fb),
    mint = Color(0xff087967);
const parts = ['全部', '胸', '背', '肩', '手臂', '腹部', '腿部', '臀部', '核心', '全身'];

// The same ink and pale surface are used across the library, picker and month.
const regionColors = <String, (Color, Color)>{
  '胸': (Color(0xff993d58), Color(0xffffdfe7)),
  '背': (Color(0xff1d509b), Color(0xffd9eaff)),
  '腿部': (Color(0xff6035a9), Color(0xffebe0ff)),
  '肩': (Color(0xff8d4b00), Color(0xffffe7bd)),
  '手臂': (Color(0xff246555), Color(0xffd2f0e5)),
  '核心': (Color(0xff006376), Color(0xffcef3f7)),
  '有氧': (Color(0xff992a79), Color(0xffffddf6)),
  '全身': (Color(0xff9b421f), Color(0xffffded1)),
  '臀部': (Color(0xff85448c), Color(0xfff5dff9)),
  '腹部': (Color(0xff4751a6), Color(0xffdfe4ff)),
};

class RegionTag extends StatelessWidget {
  final String region;
  final bool compact;
  const RegionTag(this.region, {super.key, this.compact = false});
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = regionColors[region]!;
    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 1)
          : const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(compact ? 3 : 7),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          region,
          style: TextStyle(
            color: fg,
            fontSize: compact ? 11 : 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class RegionIcon extends CustomPainter {
  final String part;
  final bool active;
  RegionIcon(this.part, this.active);
  @override
  bool shouldRepaint(RegionIcon old) =>
      part != old.part || active != old.active;
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 36, size.height / 36);
    final b = Paint()..strokeCap = StrokeCap.round;
    final base = active ? const Color(0xff89a8f2) : const Color(0xffa8b8d0);
    Color tint(String key) =>
        part == key || part == '全身' ? (regionColors[part]?.$1 ?? cobalt) : base;
    void stroke(
      double x,
      double y,
      double u,
      double v,
      double width,
      Color col,
    ) => c.drawLine(
      Offset(x, y),
      Offset(u, v),
      b
        ..strokeWidth = width
        ..color = col,
    );
    if (part == '全部') {
      for (final x in [5.0, 19.5]) {
        for (final y in [5.0, 19.5]) {
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, 11.5, 11.5),
              const Radius.circular(3.5),
            ),
            b..color = active ? cobalt : muted,
          );
        }
      }
    } else {
      c.drawCircle(const Offset(18, 4), 3, b..color = tint(''));
      stroke(18, 11, 18, 21, 8, tint(''));
      for (final d in [-1, 1]) {
        stroke(18 + 6.0 * d, 11, 18 + 9.0 * d, 21, 3, tint('手臂'));
        stroke(18 + 2.3 * d, 22, 18 + 3.5 * d, 33, 3.6, tint('腿部'));
        stroke(18 + 1.5 * d, 11, 18 + 4.0 * d, 11, 4, tint('胸'));
        if (part == '背') {
          stroke(18 + 4.0 * d, 10, 18 + 2.0 * d, 15, 4, tint('背'));
        }
        if (part == '肩') {
          stroke(18 + 5.0 * d, 10, 18 + 6.5 * d, 12, 4, tint('肩'));
        }
        if (part == '臀部') {
          stroke(18 + 1.8 * d, 20, 18 + 2.0 * d, 22, 4.5, tint('臀部'));
        }
      }
      if (part == '腹部' || part == '核心') {
        stroke(18, 15, 18, 18, part == '核心' ? 8 : 5, tint(part));
      }
    }
    c.restore();
  }
}
