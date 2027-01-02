import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/store.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/ai_data.dart';
import 'package:muscletrainer/stat_data.dart';

void main() {
  test('既有动作库补入提肘、独立臂下拉和卷腹凳，保留旧训练并支持统计和别名查询', () async {
    sqfliteFfiInit();
    final factory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('muscle_upright_');
    final path = '${dir.path}/training.db';
    LibraryStore open() => LibraryStore(factory: factory, path: path);
    final old = open();
    await old.load();
    const day = '2026-12-20';
    final now = DateTime.utc(2026, 12, 20);
    await old.record(Move.bench, [const Effort(12, 8)], 1, date: day);
    await old.close();
    final db = await factory.openDatabase(path);
    await db.delete(
      'exercises',
      where: 'id IN (?,?,?)',
      whereArgs: ['uprightRow', 'isoPulldown', 'benchCrunch'],
    );
    await db.close();
    final upgraded = open();
    await upgraded.load();
    expect(upgraded.error, isNull);
    expect(upgraded.records(Move.bench).single.sets.single.count, 8);
    await upgraded.record(Move.uprightRow, [const Effort(5, 12)], 2, date: day);
    await upgraded.record(
      Move.isoPulldown,
      [const Effort(20, 10)],
      3,
      date: day,
    );
    await upgraded.record(
      Move.benchCrunch,
      [const Effort(0, 15)],
      4,
      date: day,
    );
    await upgraded.close();
    final restored = open();
    await restored.load();
    expect(restored.records(Move.uprightRow).single.sets.single.kg, 5);
    expect(restored.records(Move.isoPulldown).single.sets.single.kg, 20);
    expect(restored.records(Move.benchCrunch).single.sets.single.count, 15);
    expect(restored.records(Move.pull), isEmpty);
    expect(restored.records(Move.crunch), isEmpty);
    final report = Report(restored, Period(Span.week, now), now);
    expect(report.regions['肩'], 1);
    expect(report.regions['背'], 1);
    expect(report.regions['腹部'], 1);
    expect(report.regions['核心'], 1);
    expect(report.frequencies[Move.uprightRow], 1);
    final data = FitnessData(restored, now: now);
    for (final (alias, name) in [
      ('哑铃直立划船', '哑铃站姿提肘'),
      ('独立臂下拉', '独立臂坐姿下拉机'),
      ('卷腹凳', '卷腹凳卷腹'),
    ]) {
      final history = data.execute('search_exercise_history', {'name': alias});
      expect(history['历史'].single['动作'], name);
    }
    await restored.close();
    final check = await factory.openDatabase(path);
    expect((await check.query('exercises')).length, catalog.length);
    await check.close();
    await factory.deleteDatabase(path);
    await dir.delete();
  });

  test('旧版 SQLite 升级后保留星标和减弱动画，单侧组记录重启可读', () async {
    sqfliteFfiInit();
    final factory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('muscle_p2_');
    final path = '${dir.path}/upgrade.db';
    final old = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          await db.execute(
            'CREATE TABLE exercises(id TEXT PRIMARY KEY,version INTEGER NOT NULL,data TEXT NOT NULL)',
          );
          await db.execute('CREATE TABLE favorites(id TEXT PRIMARY KEY)');
          await db.execute(
            'CREATE TABLE settings(key TEXT PRIMARY KEY,value TEXT)',
          );
          await db.insert('favorites', {'id': 'bench'});
          await db.insert('settings', {'key': 'reduce', 'value': '1'});
          await db.insert('exercises', {
            'id': 'bench',
            'version': 1,
            'data': '{}',
          });
        },
      ),
    );
    await old.close();
    LibraryStore create() => LibraryStore(factory: factory, path: path);
    final app = create();
    await app.load();
    expect(app.error, isNull);
    expect(app.reduce, isTrue);
    expect(app.saved, contains(Move.bench));
    await app.schedule(Move.incline);
    await app.schedule(Move.incline);
    expect(app.today, [Move.incline]);
    await app.record(Move.row, [
      const Effort(12.5, 9, other: 10, rir: 2),
      const Effort(12.5, 10, other: 10),
    ], DateTime.now().millisecondsSinceEpoch);
    await app.close();
    final restored = create();
    await restored.load();
    expect(restored.error, isNull);
    expect(restored.today, [Move.incline, Move.row]);
    final log = restored.records(Move.row).single;
    expect(log.sets.first.count, 9);
    expect(log.sets.first.other, 10);
    expect(log.sets.first.rir, 2);
    expect(log.best.score, 10);
    expect(log.best.kg, 12.5);
    await restored.schedule(Move.row, remove: true);
    expect(restored.history.length, 1);
    await restored.close();
    final check = await factory.openDatabase(path);
    expect(
      (await check.query(
        'exercises',
        where: 'version=?',
        whereArgs: [seedVersion],
      )).length,
      catalog.length,
    );
    await check.close();
    await factory.deleteDatabase(path);
    await dir.delete();
  });
}
