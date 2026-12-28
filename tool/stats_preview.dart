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
  testWidgets('统计视图预览', (t) async {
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
    t.view.physicalSize = const Size(375, 990);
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
          'snack_p': 900 + d * 127 % 650,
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
      for (var d = 1; d <= 21; d++) {
        final key = id(d);
        if (!store.training(key)) continue;
        await store.intake(key, 'minutes', (40 + d * 3 % 38) * 100);
        await store.intake(key, 'weight', 6200 + d * 2);
        for (final m in store.movesOn(key)) {
          final kg = 10 + (d ~/ 4) * 2.5;
          await store.record(m, [Effort(kg, 10), Effort(kg, 9)], 1, date: key);
        }
      }
      for (int month = 1; month < now.month; month++) {
        for (int d = 1; d <= 28; d++) {
          final date = DateTime.utc(now.year, month, d);
          if (![2, 4, 7].contains(date.weekday) || (d + month) % 5 == 0) {
            continue;
          }
          final k = dayKey(date);
          final m = switch (date.weekday) {
            2 => Move.press,
            4 => Move.row,
            _ => Move.legs,
          };
          await store.addMoves(k, [m]);
          await store.intake(k, 'minutes', (40 + (month + d) % 30) * 100);
          await store.record(
            m,
            [
              Effort(10 + month.toDouble(), 10),
              Effort(10 + month.toDouble(), 9),
            ],
            1,
            date: k,
          );
        }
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

    await tap(find.text('统计'));
    await t.pump();
    await shot('overview');
    await tap(find.text('热力图'));
    await tap(find.text('训练时长'));
    await shot('anatomy');
    await tap(find.text('训练容量'));
    await shot('capacity');
    await tap(find.text('饮食分析'));
    await shot('nutrition');
    await tap(find.text('动作进展'));
    await shot('progress');
    await tap(find.text('训练概览'));
    await tap(find.text('训练天数'));
    await tap(find.text('年'));
    t.view.physicalSize = const Size(1100, 850);
    await t.pump();
    await t.pump();
    await shot('year');
    await t.pumpWidget(const SizedBox.shrink());
    await t.runAsync(store.close);
  });
}
