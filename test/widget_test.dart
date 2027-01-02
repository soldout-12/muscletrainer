import 'dart:convert';
import 'dart:io';
import 'package:muscletrainer/painter.dart';
import 'package:muscletrainer/atlas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/catalog.dart';
import 'package:muscletrainer/demo.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/motion.dart';
import 'package:muscletrainer/store.dart';

class Session extends LibraryStore {
  @override
  Future<bool> schedule(Move m, {bool remove = false}) async {
    final items = queue[dayKey()] ??= [];
    remove ? items.remove(m) : items.add(m);
    notifyListeners();
    return true;
  }

  @override
  Future<bool> record(
    Move m,
    List<Effort> sets,
    int start, {
    String? date,
  }) async {
    history.insert(0, LogEntry(1, m, dayKey(), start, start, sets));
    notifyListeners();
    return true;
  }

  @override
  Future<void> toggle(Move m) async {
    if (!saved.remove(m)) saved.add(m);
    notifyListeners();
  }

  @override
  Future<void> setReduce(bool v) async {
    reduce = v;
    notifyListeners();
  }
}

void main() {
  for (final (id, keyword, label, weight) in [
    (Move.isoPulldown, '独立臂', '两侧挂片总重（kg）', ''),
    (Move.benchCrunch, '卷腹凳', '额外重量（kg）', '0'),
  ]) {
    testWidgets('$keyword 可搜索、切换演示视角并按器械记录重量', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 800);
      final store = Session();
      await t.pumpWidget(Trainer(store));
      Future<void> tap(Finder item) async {
        await t.tap(item);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
      }

      await tap(find.text('动作'));
      await t.enterText(find.byType(TextField), keyword);
      await t.pump();
      await tap(find.text(byId(id).name));
      await tap(find.byTooltip('切换视角'));
      await tap(find.text('开始记录'));
      final field = t.widget<TextField>(find.byType(TextField).first);
      expect(field.decoration!.labelText, label);
      expect(field.controller!.text, weight);
      if (weight.isEmpty) await t.enterText(find.byType(TextField).first, '20');
      await t.enterText(find.byType(TextField).at(1), '12');
      await t.ensureVisible(find.text('保存记录'));
      await tap(find.text('保存记录'));
      expect(store.records(id).single.sets.single.kg, weight.isEmpty ? 20 : 0);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('加入今日训练、单侧记录、日历和周统计联动', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    final store = Session();
    await t.pumpWidget(Trainer(store));
    Future<void> tap(Finder item) async {
      await t.tap(item);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    await tap(find.text('动作'));
    await t.enterText(find.byType(TextField), '单臂哑铃');
    await t.pump();
    await tap(find.text('单臂哑铃划船'));
    await tap(find.text('加入今日训练'));
    expect(store.queue[dayKey()], [Move.row]);
    await tap(find.text('开始记录'));
    for (final (i, v) in ['12.5', '9', '10', '2'].indexed) {
      await t.enterText(find.byType(TextField).at(i), v);
    }
    await t.ensureVisible(find.text('保存记录'));
    await tap(find.text('保存记录'));
    expect(store.history.single.best.score, 9);
    await tap(find.byType(BackButton));
    await tap(find.text('日历'));
    final cell = find.byKey(ValueKey('date-${dayKey()}'));
    await t.ensureVisible(cell);
    await tap(find.descendant(of: cell, matching: find.text('划船')));
    expect(find.textContaining('左 9 / 右 10'), findsOneWidget);
    await tap(find.byType(BackButton));
    await tap(find.byTooltip('上个月'));
    expect(find.textContaining('左 9 / 右 10'), findsNothing);
    await tap(find.text('今天'));
    expect(
      find.descendant(of: cell, matching: find.text('划船')),
      findsOneWidget,
    );
    await tap(find.text('统计'));
    await tap(find.text('周'));
    expect(find.text('1 / 3 天'), findsOneWidget);
    expect(find.text('共 1 个动作 · 1 组'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  test('动作字段、图集文件、类别、别名与替代关系齐全', () {
    expect(catalog.length, 55);
    expect(catalog.map((e) => e.id).toSet(), Move.values.toSet());
    for (final e in catalog) {
      expect(e.steps.length, greaterThanOrEqualTo(4));
      expect(e.errors.length, greaterThanOrEqualTo(2));
      expect(e.alternatives, isNotEmpty);
      for (final id in e.alternatives) {
        expect(byId(id).id, id);
      }
      if (e.warning.isNotEmpty) expect(e.fit, isFalse);
      if (e.single) expect(e.tip, contains('弱侧先做'));
      expect(jsonDecode(jsonEncode(e.toJson()))['id'], e.id.name);
      expect(File(atlasPath(e.id, true)).lengthSync(), greaterThan(10000));
      expect(File(atlasPath(e.id, false)).lengthSync(), greaterThan(10000));
      if (e.id.twoViews) {
        expect(
          File(atlasPath(e.id, false, alt: true)).lengthSync(),
          greaterThan(10000),
        );
      }
      expect(e.matches(e.english), isTrue);
      expect(e.matches(e.pinyin), isTrue);
      expect(e.matches(e.pinyin.split(' ').map((e) => e[0]).join()), isTrue);
      expect(e.name, isNotEmpty);
      expect(e.primary, isNotEmpty);
      expect(e.secondary, isNotEmpty);
      expect(e.rest, greaterThan(0));
      expect(e.alternatives.contains(e.id), isFalse);
      if (e.warning.isNotEmpty) {
        expect(byId(e.alternatives.first).warning, isEmpty);
      }
    }
    for (final region in parts) {
      expect((Filters()..region = region).apply({}), isNotEmpty);
    }
    for (final tool in gear) {
      expect((Filters()..equipment = tool).apply({}), isNotEmpty);
    }
    for (final arm in ['二头', '三头', '前臂']) {
      expect(
        (Filters()
              ..region = '手臂'
              ..arm = arm)
            .apply({})
            .length,
        greaterThanOrEqualTo(2),
      );
    }
  });
  test('中文、英文、拼音搜索和交集筛选', () {
    for (final (id, region, terms) in [
      (
        Move.isoPulldown,
        '背',
        ['独立臂下拉', '挂片式下拉机', 'ISO-LATERAL FRONT LAT PULLDOWN'],
      ),
      (Move.benchCrunch, '腹部', ['卷腹凳', '下斜卷腹', 'Decline Bench Crunch']),
      (Move.benchCrunch, '核心', ['腹肌板卷腹']),
    ]) {
      for (final q in terms) {
        final filter = Filters()
          ..region = region
          ..equipment = '器械'
          ..term = q;
        expect(filter.apply({}).single.id, id, reason: q);
      }
    }
    for (final q in [
      '哑铃站姿提肘',
      '站姿哑铃提肘',
      '哑铃提肘',
      '直立划船',
      '提肘',
      'ti zhou',
      'ylzztz',
      'upright row',
    ]) {
      final filter = Filters()
        ..region = '肩'
        ..equipment = '哑铃'
        ..term = q;
      expect(filter.apply({}).single.id, Move.uprightRow, reason: q);
    }
    for (final q in ['卧推', 'wt', 'wo tui', 'bench', 'BENCH PRESS']) {
      expect(
        (Filters()..term = q).apply({}).map((e) => e.id),
        containsAll([Move.bench, Move.incline, Move.barBench]),
      );
    }
    final f = Filters()
      ..region = '背'
      ..equipment = '哑铃'
      ..term = 'hua chuan';
    expect(f.apply({}).single.id, Move.row);
    f.term = 'row';
    f.favorites = true;
    expect(f.apply({}), isEmpty);
    expect(f.apply({Move.row}).single.id, Move.row);
    f.equipment = '绳索';
    expect(f.apply({Move.row}), isEmpty);
    final warning = Filters()..level = '进阶';
    expect(warning.apply({}).map((e) => e.id), contains(Move.squat));
    warning.safe = true;
    expect(warning.apply({}).map((e) => e.id), isNot(contains(Move.squat)));
    expect(
      (Filters()..suitable = true)
          .apply({})
          .every((e) => e.fit && e.warning.isEmpty),
      isTrue,
    );
  });
  for (final width in [360, 375, 393, 430]) {
    testWidgets('$width dp 动作库、筛选、收藏、演示与返回', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width.toDouble(), 800);
      final store = Session();
      await t.pumpWidget(Trainer(store));
      await t.pump();
      expect(find.text('浏览动作库'), findsOneWidget);
      await t.tap(find.text('动作'));
      await t.pump();
      expect(find.text('哑铃卧推'), findsOneWidget);
      expect(find.text('杠铃深蹲'), findsNothing);
      await t.enterText(find.byType(TextField), 'wt');
      await t.pump();
      expect(find.text('高位下拉'), findsNothing);
      await t.tap(find.byTooltip('收藏').first);
      await t.pump();
      expect(store.saved, contains(Move.bench));
      await t.tap(find.text('背'));
      await t.pump();
      expect(find.text('清除筛选'), findsOneWidget);
      await t.tap(find.text('清除筛选'));
      await t.pump();
      await t.tap(find.byTooltip('筛选'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('只看收藏'));
      await t.pump();
      await t.tap(find.text('应用筛选'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('高位下拉'), findsNothing);
      await t.tap(find.text('哑铃卧推'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byType(Preview), findsOneWidget);
      await t.tap(find.byTooltip('暂停'));
      await t.pump();
      expect(find.byTooltip('播放'), findsOneWidget);
      await t.tap(find.text('1×'));
      await t.pump();
      expect(find.text('1.5×'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('高位下拉'), findsNothing);
      await t.tap(find.text('我的'));
      await t.pump();
      await t.tap(find.text('减少动态效果'));
      await t.pump();
      expect(store.reduce, isTrue);
      await t.tap(find.text('动作'));
      await t.pump();
      await t.tap(find.text('哑铃卧推'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.byTooltip('播放'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('仅在可见时播放，共享时间轴受帧率与生命周期限制，滚动位置保持', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    await t.pumpWidget(Trainer(Session()));
    await t.pump();
    await t.tap(find.text('动作'));
    await t.pump();
    await t.pump();
    final items = t.widgetList<Demo>(find.byType(Demo));
    final clock = items.first.time;
    expect(items.every((e) => e.time == clock), isTrue);
    final start = clock.value;
    await t.pump(const Duration(milliseconds: 20));
    expect(clock.value, start);
    await t.pump(const Duration(milliseconds: 20));
    expect(clock.value, greaterThan(start));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final frozen = clock.value;
    await t.pump(const Duration(milliseconds: 200));
    expect(clock.value, frozen);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    await t.timedDrag(
      find.byType(GridView),
      const Offset(0, -615),
      const Duration(milliseconds: 900),
    );
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('哑铃卧推'), findsNothing);
    final item = find.text('杠铃深蹲');
    final before = t.getTopLeft(item);
    await t.tap(item);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.drag(find.byType(Slider), const Offset(60, 0));
    await t.pump();
    expect(find.byTooltip('播放'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(t.getTopLeft(item), before);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
