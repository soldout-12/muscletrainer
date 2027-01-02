import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'motion.dart';
import 'catalog.dart';

DateTime shanghaiNow() => DateTime.now().toUtc().add(const Duration(hours: 8));
String dayKey([DateTime? date]) =>
    (date ?? shanghaiNow()).toIso8601String().substring(0, 10);
String number(num n) => n.toStringAsFixed(n % 1 == 0 ? 0 : 1);

class Effort {
  final double kg;
  final int count;
  final int? other, rir;
  const Effort(this.kg, this.count, {this.other, this.rir});
  int get score => other != null && other! < count ? other! : count;
  Map<String, dynamic> toJson() => {
    'kg': kg,
    'reps': count,
    'right': other,
    'rir': rir,
  };
  factory Effort.fromJson(Map<String, dynamic> row) => Effort(
    (row['kg'] as num).toDouble(),
    row['reps'],
    other: row['right'],
    rir: row['rir'],
  );
  String describe(Move m) {
    final unit = m.timed ? '秒' : '次';
    final weight = m == Move.assisted
        ? '辅助 ${number(kg)} kg × '
        : kg > 0
        ? '${number(kg)} kg × '
        : '';
    return '$weight${other == null ? "$count$unit" : "左 $count / 右 $other $unit"}';
  }
}

class LogEntry {
  final int key, started, ended;
  final String date;
  final Move move;
  final List<Effort> sets;
  LogEntry(this.key, this.move, this.date, this.started, this.ended, this.sets);
  Effort get best => sets.reduce((a, b) => better(a, b, move) ? a : b);
  static bool better(Effort a, Effort b, Move move) {
    if (a.kg == b.kg) return a.score >= b.score;
    return move == Move.assisted ? a.kg < b.kg : a.kg > b.kg;
  }

  factory LogEntry.fromRow(Map<String, dynamic> r) => LogEntry(
    r['id'],
    Move.values.byName(r['exercise']),
    r['day'],
    r['started'],
    r['ended'],
    [for (final row in jsonDecode(r['sets'])) Effort.fromJson(row)],
  );
}

class DayLog {
  bool? trained;
  String restNote = '';
  final values = <String, int>{};
  final notes = <Move, String>{};
  final hidden = <Move>{};
  DayLog();
  DayLog.decode(Map<String, dynamic> data) {
    trained = data['trained'];
    restNote = data['restNote'] ?? '';
    values.addAll(Map<String, int>.from(data['values']));
    for (final e in (data['notes'] as Map).entries) {
      notes[Move.values.byName(e.key)] = e.value;
    }
    for (final id in data['hidden']) {
      hidden.add(Move.values.byName(id));
    }
  }
  String encode() => jsonEncode({
    'trained': trained,
    if (restNote.isNotEmpty) 'restNote': restNote,
    'values': values,
    'notes': {for (final e in notes.entries) e.key.name: e.value},
    'hidden': [for (final m in hidden) m.name],
  });
}

class LibraryStore extends ChangeNotifier {
  final _days = <String, DayLog>{};
  DayLog day(String key) => _days[key] ?? DayLog();
  bool training(String key) =>
      _days[key]?.trained ?? history.any((e) => e.date == key);
  bool visible(LogEntry row) =>
      _days[row.date]?.trained != false &&
      !(_days[row.date]?.hidden.contains(row.move) ?? false);
  Iterable<LogEntry> get activeLogs => history.where(visible);
  Iterable<String> get journalKeys => _days.keys;
  Set<String> get trainingDates => {
    for (final log in activeLogs) log.date,
    for (final entry in _days.entries)
      if (entry.value.trained == true) entry.key,
  };
  Set<Move> movesOn(String key) {
    final d = _days[key];
    if (d?.trained == false) return {};
    return {
      ...?d?.notes.keys,
      for (final log in history)
        if (log.date == key && visible(log)) log.move,
    };
  }

  final Set<String> _dirty = {};
  Future<bool> _saveDay(String key, void Function(DayLog) change) {
    final d = _days.putIfAbsent(key, DayLog.new);
    change(d);
    _dirty.add(key);
    notifyListeners();
    return persistDay(key, d);
  }

  @protected
  Future<bool> persistDay(String key, DayLog d) {
    return _write((db) async {
      if (!_dirty.contains(key)) return;
      final data = d.encode();
      await _persist(db, key, data);
      if (data == d.encode()) _dirty.remove(key);
    });
  }

  Future<void> _persist(DatabaseExecutor db, String key, String data) async {
    await db.insert('journal', {
      'day': key,
      'data': data,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> retry() async {
    if (_db == null || _dirty.isEmpty) {
      await load();
      return;
    }
    for (final key in _dirty.toList()) {
      await _saveDay(key, (_) {});
    }
  }

  Future<bool> intake(String key, String field, int? value) =>
      _saveDay(key, (d) {
        if (value == null) {
          d.values.remove(field);
        } else {
          d.values[field] = value;
        }
      });
  Future<bool> setTraining(String key, bool value) =>
      _saveDay(key, (d) => d.trained = value);
  Future<bool> setRestNote(String key, String value) =>
      _saveDay(key, (d) => d.restNote = value.trim().isEmpty ? '' : value);
  Future<bool> addMoves(String key, Iterable<Move> moves) => _saveDay(key, (d) {
    d.trained = true;
    for (final m in moves) {
      d.hidden.remove(m);
      d.notes.putIfAbsent(m, () => '');
    }
  });
  Future<bool> note(String key, Move m, String value) =>
      _saveDay(key, (d) => d.notes[m] = value);
  Future<bool> removeMove(String key, Move m) => _saveDay(key, (d) {
    d.notes.remove(m);
    d.hidden.add(m);
  });
  final DatabaseFactory? factory;
  final String path;
  LibraryStore({this.factory, this.path = 'muscletrainer.db'});
  Database? _db;
  final Set<Move> saved = {};
  final queue = <String, List<Move>>{};
  final history = <LogEntry>[];
  List<Move> get today => queue[dayKey()] ?? const [];
  List<LogEntry> records(Move m) =>
      activeLogs.where((e) => e.move == m).toList();
  bool reduce = false;
  String? error;
  Future<void> _pending = Future.value();
  static Future<void> _upgrade(Database d) async {
    await d.execute(
      'CREATE TABLE IF NOT EXISTS journal(day TEXT PRIMARY KEY,data TEXT NOT NULL)',
    );
    await d.execute(
      'CREATE TABLE IF NOT EXISTS queued(day TEXT NOT NULL, exercise TEXT NOT NULL, PRIMARY KEY(day,exercise))',
    );
    await d.execute(
      'CREATE TABLE IF NOT EXISTS workouts(id INTEGER PRIMARY KEY AUTOINCREMENT, day TEXT NOT NULL, exercise TEXT NOT NULL, started INTEGER NOT NULL, ended INTEGER NOT NULL, sets TEXT NOT NULL)',
    );
  }

  Future<void> load() async {
    try {
      final db = await (factory ?? databaseFactory).openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 3,
          onUpgrade: (d, old, next) => _upgrade(d),
          onCreate: (d, v) async {
            await d.execute(
              'CREATE TABLE exercises(id TEXT PRIMARY KEY, version INTEGER NOT NULL, data TEXT NOT NULL)',
            );
            await d.execute('CREATE TABLE favorites(id TEXT PRIMARY KEY)');
            await d.execute(
              'CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)',
            );
            await _upgrade(d);
          },
        ),
      );
      await db.transaction((txn) async {
        final versions = {
          for (final row in await txn.query(
            'exercises',
            columns: ['id', 'version'],
          ))
            row['id']: row['version'] as int,
        };
        for (final e in catalog) {
          if ((versions[e.id.name] ?? 0) < seedVersion) {
            await txn.insert('exercises', {
              'id': e.id.name,
              'version': seedVersion,
              'data': jsonEncode(e.toJson()),
            }, conflictAlgorithm: ConflictAlgorithm.replace);
          }
        }
      });
      final ids = (await db.query('favorites')).map((r) => r['id']).toSet();
      final rows = await db.query('queued', orderBy: 'rowid');
      final entries = (await db.query(
        'workouts',
        orderBy: 'ended DESC,id DESC',
      )).map(LogEntry.fromRow).toList();
      reduce =
          (await db.query(
            'settings',
            where: 'key=?',
            whereArgs: ['reduce'],
          )).firstOrNull?['value'] ==
          '1';
      final journals = await db.query('journal');
      _days
        ..clear()
        ..addEntries(
          journals.map(
            (row) => MapEntry(
              row['day'] as String,
              DayLog.decode(jsonDecode(row['data'] as String)),
            ),
          ),
        );
      queue.clear();
      for (final row in rows) {
        (queue[row['day'] as String] ??= []).add(
          Move.values.byName(row['exercise'] as String),
        );
      }
      history
        ..clear()
        ..addAll(entries);
      saved
        ..clear()
        ..addAll(Move.values.where((m) => ids.contains(m.name)));
      _db = db;
      error = null;
    } catch (_) {
      error = '无法打开本地数据，请检查存储空间后重试。';
    }
    notifyListeners();
  }

  Future<void> close() async {
    await _pending;
    await _db?.close();
  }

  Future<bool> _write(Future<void> Function(Database db) fn) {
    final op = _pending.then((_) async {
      try {
        await fn(_db!);
        if (_dirty.isEmpty) error = null;
        return true;
      } catch (_) {
        error = '保存失败，请检查存储空间后重试。';
        return false;
      } finally {
        notifyListeners();
      }
    });
    _pending = op.then((_) {});
    return op;
  }

  Future<void> toggle(Move m) async {
    await _write((db) async {
      if (saved.contains(m)) {
        await db.delete('favorites', where: 'id=?', whereArgs: [m.name]);
        saved.remove(m);
      } else {
        await db.insert('favorites', {
          'id': m.name,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        saved.add(m);
      }
    });
  }

  Future<void> setReduce(bool v) async {
    await _write((db) async {
      await db.insert('settings', {
        'key': 'reduce',
        'value': v ? '1' : '0',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      reduce = v;
    });
  }

  Future<bool> schedule(Move m, {bool remove = false}) => _write((db) async {
    final key = dayKey();
    final list = queue[key] ??= [];
    if (remove) {
      await db.delete(
        'queued',
        where: 'day=? AND exercise=?',
        whereArgs: [key, m.name],
      );
      list.remove(m);
    } else if (!list.contains(m)) {
      await db.insert('queued', {
        'day': key,
        'exercise': m.name,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      list.add(m);
    }
  });
  Future<bool> record(Move m, List<Effort> sets, int start, {String? date}) =>
      _write((db) async {
        if (sets.isEmpty) throw ArgumentError('没有训练组');
        final now = DateTime.now().millisecondsSinceEpoch,
            key = date ?? dayKey();
        final id = await db.transaction((t) async {
          await t.insert('queued', {
            'day': key,
            'exercise': m.name,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          final current = _days[key];
          if (current != null &&
              (current.trained == false || current.hidden.contains(m))) {
            final copy = DayLog.decode(jsonDecode(current.encode()));
            copy.trained = true;
            copy.hidden.remove(m);
            await _persist(t, key, copy.encode());
          }
          return t.insert('workouts', {
            'day': key,
            'exercise': m.name,
            'started': start,
            'ended': now,
            'sets': jsonEncode(sets.map((s) => s.toJson()).toList()),
          });
        });
        final list = queue[key] ??= [];
        if (!list.contains(m)) list.add(m);
        _days[key]?.trained = true;
        _days[key]?.hidden.remove(m);
        history.insert(
          0,
          LogEntry(id, m, key, start, now, List.unmodifiable(sets)),
        );
      });
}
