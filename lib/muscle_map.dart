import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'painter.dart';

/// Paired front and back views. A region is counted once per action per day.
class MuscleMap extends CustomPainter {
  final Map<String, int> hits;
  final String? family;
  MuscleMap(this.hits, this.family);
  @override
  bool shouldRepaint(MuscleMap old) => hits != old.hits;
  @override
  void paint(Canvas c, Size size) {
    final s = math.min(size.width / 320, size.height / 226);
    c.translate((size.width - s * 320) / 2, (size.height - s * 226) / 2);
    c.scale(s);
    const rest = Color(0xffe6ecf3);
    final maxHits = hits.values.fold<int>(1, math.max);
    Color tint(String name) {
      final v = hits[name] ?? 0;
      return v == 0
          ? rest
          : Color.lerp(
              const Color(0xffbad8ff),
              const Color(0xff204abc),
              v / maxHits,
            )!;
    }

    void fill(Path path, String zone) {
      c.drawPath(path, Paint()..color = tint(zone));
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .85
          ..color = Colors.white,
      );
    }

    for (final back in [false, true]) {
      c.save();
      c.translate(back ? 242 : 78, 0);
      final head = Path()
        ..moveTo(-10, 15)
        ..cubicTo(-11, -1, 11, -1, 10, 15)
        ..quadraticBezierTo(9, 25, 5, 27)
        ..lineTo(6, 34)
        ..lineTo(-6, 34)
        ..lineTo(-5, 27)
        ..quadraticBezierTo(-9, 25, -10, 15)
        ..close();
      fill(head, '');
      for (final side in [-1.0, 1.0]) {
        c.save();
        c.scale(side, 1);
        fill(
          Path()
            ..moveTo(0, 30)
            ..lineTo(6, 27)
            ..quadraticBezierTo(12, 36, 27, 36)
            ..lineTo(18, 49)
            ..lineTo(0, 48)
            ..close(),
          back ? '背' : '',
        );
        fill(
          Path()
            ..moveTo(20, 39)
            ..cubicTo(27, 31, 40, 38, 38, 56)
            ..quadraticBezierTo(31, 53, 27, 59)
            ..quadraticBezierTo(26, 44, 20, 39)
            ..close(),
          '肩',
        );
        fill(
          Path()
            ..moveTo(28, 57)
            ..quadraticBezierTo(34, 52, 38, 55)
            ..quadraticBezierTo(45, 65, 42, 77)
            ..quadraticBezierTo(37, 78, 34, 74)
            ..close(),
          '手臂',
        );
        fill(
          Path()
            ..moveTo(35, 76)
            ..lineTo(43, 76)
            ..quadraticBezierTo(49, 82, 52, 101)
            ..lineTo(46, 104)
            ..quadraticBezierTo(37, 91, 35, 76)
            ..close(),
          '手臂',
        );
        fill(
          Path()
            ..moveTo(46, 103)
            ..lineTo(52, 100)
            ..lineTo(59, 110)
            ..lineTo(56, 117)
            ..lineTo(50, 116)
            ..lineTo(45, 110)
            ..close(),
          '',
        );
        if (back) {
          fill(
            Path()
              ..moveTo(0, 33)
              ..lineTo(20, 38)
              ..lineTo(27, 53)
              ..quadraticBezierTo(26, 65, 18, 80)
              ..lineTo(8, 72)
              ..lineTo(0, 51)
              ..close(),
            '背',
          );
          fill(
            Path()
              ..moveTo(0, 51)
              ..lineTo(10, 74)
              ..lineTo(18, 80)
              ..lineTo(19, 94)
              ..lineTo(0, 101)
              ..close(),
            '核心',
          );
          fill(
            Path()
              ..moveTo(0, 101)
              ..quadraticBezierTo(12, 89, 19, 94)
              ..quadraticBezierTo(26, 106, 22, 117)
              ..quadraticBezierTo(11, 123, 0, 115)
              ..close(),
            '臀部',
          );
        } else {
          fill(
            Path()
              ..moveTo(0, 41)
              ..quadraticBezierTo(10, 36, 20, 39)
              ..quadraticBezierTo(27, 45, 27, 56)
              ..quadraticBezierTo(14, 67, 0, 59)
              ..close(),
            '胸',
          );
          fill(
            Path()
              ..moveTo(10, 62)
              ..lineTo(26, 57)
              ..quadraticBezierTo(15, 81, 20, 94)
              ..lineTo(8, 103)
              ..close(),
            '核心',
          );
          for (int i = 0; i < 4; i++) {
            final y = 60.0 + i * 9;
            fill(
              Path()
                ..moveTo(0, y)
                ..lineTo(10, y + 2)
                ..lineTo(9, y + 10)
                ..lineTo(0, y + 9)
                ..close(),
              '腹部',
            );
          }
          fill(
            Path()
              ..moveTo(0, 96)
              ..lineTo(9, 96)
              ..lineTo(19, 94)
              ..lineTo(22, 106)
              ..lineTo(2, 116)
              ..lineTo(0, 115)
              ..close(),
            '核心',
          );
        }
        final hip = back ? 117.0 : 104.0;
        fill(
          Path()
            ..moveTo(1, 115)
            ..lineTo(22, hip)
            ..cubicTo(28, 122, 24, 142, 20, 156)
            ..lineTo(9, 156)
            ..quadraticBezierTo(3, 140, 1, 115)
            ..close(),
          '腿部',
        );
        fill(
          Path()
            ..moveTo(10, 154)
            ..quadraticBezierTo(16, 150, 20, 156)
            ..lineTo(20, 164)
            ..lineTo(10, 164)
            ..close(),
          '',
        );
        fill(
          Path()
            ..moveTo(10, 163)
            ..lineTo(20, 163)
            ..cubicTo(28, 179, 19, 191, 19, 207)
            ..lineTo(13, 207)
            ..quadraticBezierTo(8, 186, 10, 163)
            ..close(),
          '腿部',
        );
        fill(
          Path()
            ..moveTo(13, 205)
            ..lineTo(19, 205)
            ..quadraticBezierTo(22, 213, 29, 215)
            ..quadraticBezierTo(33, 222, 12, 219)
            ..close(),
          '',
        );
        c.drawPath(
          Path()
            ..moveTo(14, hip + 5)
            ..quadraticBezierTo(21, 136, 15, 152)
            ..moveTo(15, 167)
            ..lineTo(16, 194),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white54
            ..strokeWidth = .7,
        );
        c.restore();
      }
      c.restore();
    }
    final text = TextPainter(textDirection: TextDirection.ltr);
    void label(String name, double x, double y, double dx, double dy) {
      final right = dx > x;
      final pen = Paint()
        ..style = PaintingStyle.stroke
        ..color = hits.containsKey(name) ? cobalt : const Color(0xffbbc6d6)
        ..strokeWidth = .7;
      c.drawPath(
        Path()
          ..moveTo(x, y)
          ..lineTo(dx, dy)
          ..relativeLineTo(right ? 11 : -11, 0),
        pen,
      );
      c.drawCircle(Offset(x, y), 1.7, Paint()..color = Colors.white);
      text.text = TextSpan(
        text: name,
        style: TextStyle(
          fontFamily: family,
          fontSize: 11.5,
          color: hits.containsKey(name) ? ink : muted,
          fontWeight: FontWeight.w600,
        ),
      );
      text.layout();
      text.paint(
        c,
        Offset(dx + (right ? 0 : -text.width), dy - text.height - 1),
      );
    }

    label('胸', 65, 51, 21, 40);
    label('手臂', 41, 69, 26, 67);
    label('腹部', 74, 81, 28, 94);
    label('腿部', 63, 139, 27, 149);
    label('肩', 274, 47, 303, 35);
    label('背', 255, 57, 300, 66);
    label('核心', 248, 86, 298, 97);
    label('臀部', 255, 109, 302, 127);
    text.dispose();
  }
}
