import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';

Future<void> save(ui.Image image, String file) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('build/review/$file.png').writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

void main() {
  testWidgets('日历和每日详情预览', (t) async {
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
    late LibraryStore store;
    final now = shanghaiNow();
    String id(int d) => dayKey(DateTime.utc(now.year, now.month, d));
    await t.runAsync(() async {
      sqfliteFfiInit();
      store = LibraryStore(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );

      await store.load();
      expect(store.error, isNull);
      await store.setReduce(true);
      for (var d = 1; d <= 21; d++) {
        if (d == 13 || d == 18) continue;
        final day = id(d);
        for (final field in {
          'breakfast_p': d % 5 == 1 ? 1800 : 2750,
          'breakfast_c': 7400,
          'lunch_p': 3500,
          'lunch_c': d % 4 == 0 ? 10600 : 11600,
          if (d != 21) 'dinner_p': d % 6 == 0 ? 2900 : 3500,
          if (d != 21) 'dinner_c': 11500,
          'snack_p': 1200,
          'snack_c': 3500,
        }.entries) {
          await store.intake(day, field.key, field.value);
        }
        if (d % 7 == 2) {
          await store.addMoves(day, [Move.bench, Move.press, Move.pushdown]);
        }
        if (d % 7 == 4) await store.addMoves(day, [Move.pull, Move.row]);
        if (d % 7 == 0) await store.addMoves(day, [Move.squat, Move.bug]);
      }
      await store.note(id(2), Move.bench, '4 组 × 10 次，最后一组还剩 2 次余力。');
    });
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: Trainer(store, font: 'Review'),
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

    Future<void> tap(Finder finder) async {
      await t.tap(finder);
      await t.pump();
      await t.pump(const Duration(milliseconds: 550));
      await t.pump();
    }

    await tap(find.text('日历'));
    await shot('calendar');
    await tap(find.byKey(ValueKey('${id(4)}-lunch')));
    await shot('meal');
    await t.drag(find.text('午餐'), const Offset(0, 850));
    await t.pump(const Duration(seconds: 1));
    await shot('diet');
    await tap(find.byType(BackButton));
    await tap(
      find.descendant(
        of: find.byKey(ValueKey('date-${id(2)}')),
        matching: find.text('2'),
      ),
    );
    await shot('daily');
    await tap(find.text('从动作库添加'));
    await t.runAsync(
      () async => Future<void>.delayed(const Duration(milliseconds: 650)),
    );
    await t.pump();
    await shot('picker');
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(store.close);
  });
}
