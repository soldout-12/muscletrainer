import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/store.dart';
import 'package:muscletrainer/motion.dart';

void main() {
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
