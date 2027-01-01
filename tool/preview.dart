import 'package:muscletrainer/atlas.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/painter.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/store.dart';

Future<void> save(ui.Image image, String file) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('build/review/$file.png').writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

void main() {
  testWidgets('动作库与轨迹预览', (t) async {
    Directory('build/review').createSync(recursive: true);
    await t.runAsync(() async {
      for (final name in ['msyh', 'msyhbd', 'msyhl']) {
        final font = FontLoader('Review')
          ..addFont(
            Future.value(
              ByteData.sublistView(
                File('C:/Windows/Fonts/$name.ttc').readAsBytesSync(),
              ),
            ),
          );
        await font.load();
      }
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                    'build/flutter_assets/fonts/MaterialIcons-Regular.otf',
                  ).existsSync()
                  ? File(
                      'build/flutter_assets/fonts/MaterialIcons-Regular.otf',
                    ).readAsBytesSync()
                  : File(
                      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
                    ).readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Trainer(LibraryStore(), font: 'Review'),
      ),
    );
    await t.pump();
    Future<void> shot(String file) async {
      await t.pump();
      final panel =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(
        () async => save(await panel.toImage(pixelRatio: 2), file),
      );
    }

    await t.runAsync(() async {
      final ctx = t.element(find.text('动作'));
      for (final m in studioMoves.take(6)) {
        await precacheImage(AssetImage(atlasPath(m, true)), ctx);
      }
      await precacheImage(AssetImage(atlasPath(Move.bench, false)), ctx);
    });
    await t.pump();
    await shot('home');
    await t.tap(find.text('动作'));
    await t.pump();
    await t.pump();
    for (int i = 0; i < 34; i++) {
      await t.pump(const Duration(milliseconds: 35));
    }
    expect(
      t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .where((x) => x.painter is AtlasPainter)
          .length,
      greaterThanOrEqualTo(6),
    );
    await shot('library');
    await t.tap(find.text('哑铃卧推'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 820));
    await shot('detail');
    await t.runAsync(overview);
    const demos = [
      Move.incline,
      Move.supportedRow,
      Move.lateral,
      Move.hammer,
      Move.split,
      Move.birdDog,
    ];
    await t.runAsync(() async {
      final images = <Move, ui.Image>{};
      for (final move in demos) {
        final data = await rootBundle.load(atlasPath(move, false));
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        images[move] = (await codec.getNextFrame()).image;
        codec.dispose();
      }
      const video = bool.fromEnvironment('VIDEO');
      for (int i = 0; i < (video ? 300 : 1); i++) {
        final rec = ui.PictureRecorder();
        final c = Canvas(rec)..drawColor(wash, BlendMode.src);
        for (final (k, m) in demos.indexed) {
          final x = 14.0 + (k % 3) * 396;
          final y = 14.0 + (k ~/ 3) * 382;
          final time = ValueNotifier(1.25 + i / 30);
          c.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(x, y, 382, 368),
              const Radius.circular(24),
            ),
            Paint()..color = Colors.white,
          );
          c.save();
          c.translate(x + 11, y + 6);
          AtlasPainter(
            m,
            images[m]!,
            time,
            true,
          ).paint(c, const Size(360, 310));
          c.restore();
          final tp = TextPainter(
            text: TextSpan(
              text: byId(m).name,
              style: const TextStyle(
                fontFamily: 'Review',
                fontSize: 24,
                color: ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(c, Offset(x + 191 - tp.width / 2, y + 318));
          tp.dispose();
          time.dispose();
        }
        final pic = rec.endRecording();
        await save(await pic.toImage(1202, 778), 'six$i');
        pic.dispose();
      }
      for (final image in images.values) {
        image.dispose();
      }
    });
    await t.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> overview() async {
  final rows = [...catalog]
    ..sort((a, b) {
      final compare = parts
          .indexOf(a.regions.first)
          .compareTo(parts.indexOf(b.regions.first));
      return compare == 0 ? a.id.index.compareTo(b.id.index) : compare;
    });
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..drawColor(wash, BlendMode.src);
  void label(
    Canvas canvas,
    String s,
    double x,
    double y,
    double size,
    Color color, {
    bool center = false,
  }) {
    final p = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Review',
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(x, y);
    if (center) {
      final k = (273 / p.width).clamp(0.0, 1.0);
      canvas.scale(k);
    }
    p.paint(canvas, Offset(center ? -p.width / 2 : 0, 0));
    canvas.restore();
    p.dispose();
  }

  label(c, '增肌助手   /   动作图鉴', 28, 18, 34, ink);
  label(c, '共 ${rows.length} 个动作', 922, 27, 23, cobalt);
  for (final (i, ex) in rows.indexed) {
    final x = 16.0 + (i % 4) * 300, y = 88.0 + (i ~/ 4) * 282;
    final data = await rootBundle.load(atlasPath(ex.id, true));
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final r = ui.PictureRecorder();
    final card = Canvas(r);
    card.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 286, 268),
        const Radius.circular(18),
      ),
      Paint()..color = Colors.white,
    );
    card.save();
    card.translate(25, 0);
    final time = ValueNotifier<double>(ex.id.alternating ? .25 : .43);
    AtlasPainter(ex.id, image, time, false).paint(card, const Size(236, 204));
    card.restore();
    label(card, ex.name, 143, 201, 21, ink, center: true);
    label(
      card,
      [
        ex.regions.first,
        ex.tool,
        if (ex.warning.isNotEmpty) '谨慎',
      ].join('  ·  '),
      143,
      233,
      16,
      ex.warning.isNotEmpty ? const Color(0xffb43b20) : muted,
      center: true,
    );
    final pic = r.endRecording();
    final tile = await pic.toImage(286, 268);
    c.drawImage(tile, Offset(x, y), Paint());
    tile.dispose();
    pic.dispose();
    image.dispose();
    time.dispose();
  }
  final pic = rec.endRecording();
  await save(
    await pic.toImage(1218, 88 + 282 * ((rows.length + 3) ~/ 4)),
    'catalog',
  );
  pic.dispose();
}
