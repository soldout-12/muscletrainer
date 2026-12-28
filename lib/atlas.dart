import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'motion.dart';
import 'painter.dart';

const studioMoves = Move.values;
String atlasPath(Move id, bool small, {bool alt = false}) =>
    'assets/anatomy/${id.name}${small
        ? '_sm'
        : alt && id.twoViews
        ? '_alt'
        : ''}.webp';

// Only one outbound movement is stored. Play those exact poses in reverse
// for the return. The dead bug has two separate, mirrored limb chains.
int frameIndex(Move id, double phase) {
  final t = phase.clamp(0.0, 1.0);
  if (id.alternating) {
    final local = (t * 2) % 1;
    final progress = .5 - .5 * math.cos(local * 2 * math.pi);
    final i = (35 * progress).round();
    return i == 0 ? 0 : i + (t < .5 ? 36 : 0);
  }
  final amount = t <= .5
      ? ((t - .08) / .42).clamp(0.0, 1.0)
      : ((1 - t) / .4).clamp(0.0, 1.0);
  return (35 * (.5 - .5 * math.cos(amount * math.pi))).round();
}

class AtlasPainter extends CustomPainter {
  final Move id;
  final ui.Image image;
  final ValueListenable<double> time;
  final bool seconds;
  AtlasPainter(this.id, this.image, this.time, this.seconds)
    : super(repaint: time);
  @override
  bool shouldRepaint(AtlasPainter old) =>
      old.image != image ||
      old.id != id ||
      old.time != time ||
      old.seconds != seconds;
  @override
  void paint(Canvas canvas, Size size) {
    final phase = seconds
        ? (time.value * 1000 / id.durationMs) % 1
        : time.value;
    final index = frameIndex(id, phase);
    final nx = id.alternating ? 8 : 6, ny = id.alternating ? 9 : 6;
    final w = image.width / nx, h = image.height / ny;
    final src = Rect.fromLTWH(
      index % nx * w,
      index ~/ nx * h,
      w,
      h,
    ).deflate(.6);
    final scale = math.min(size.width / w, size.height / h);
    final dest = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: w * scale,
      height: h * scale,
    );
    canvas.drawImageRect(
      image,
      src,
      dest,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
}

/// Resolve through Flutter's image cache: visible cards share one small
/// texture per exercise. Opening a detail page requests its high-res atlas.
class Figure extends StatefulWidget {
  final Move id;
  final ValueListenable<double> time;
  final bool small, alt;
  const Figure(
    this.id,
    this.time, {
    super.key,
    this.small = false,
    this.alt = false,
  });
  @override
  State<Figure> createState() => _FigureState();
}

class _FigureState extends State<Figure> {
  ImageStream? stream;
  ImageInfo? frame;
  bool failed = false;
  late final listener = ImageStreamListener(
    (info, sync) {
      if (!mounted) {
        info.dispose();
        return;
      }
      frame?.dispose();
      frame = info;
      if (!sync) setState(() {});
    },
    onError: (Object error, StackTrace? trace) {
      if (mounted) setState(() => failed = true);
    },
  );
  void release() {
    stream?.removeListener(listener);
    stream = null;
    frame?.dispose();
    frame = null;
  }

  void load() {
    release();
    failed = false;
    if (studioMoves.contains(widget.id)) {
      stream = AssetImage(
        atlasPath(widget.id, widget.small, alt: widget.alt),
      ).resolve(createLocalImageConfiguration(context));
      stream!.addListener(listener);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    load();
  }

  @override
  void didUpdateWidget(Figure old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id ||
        old.small != widget.small ||
        old.alt != widget.alt) {
      load();
    }
  }

  @override
  void dispose() {
    release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Center(
        child: TextButton(
          onPressed: () => setState(load),
          child: const Text('重新加载演示', style: TextStyle(color: cobalt)),
        ),
      );
    }
    if (frame == null) return const SizedBox.expand();
    return CustomPaint(
      painter: AtlasPainter(widget.id, frame!.image, widget.time, widget.small),
      size: Size.infinite,
    );
  }
}
