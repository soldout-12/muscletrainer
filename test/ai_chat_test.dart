import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/ai_chat.dart';
import 'package:muscletrainer/ai_client.dart';
import 'package:muscletrainer/ai_config.dart';
import 'package:muscletrainer/ai_data.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/store.dart';
import 'package:provider/provider.dart';

class _Client extends AiClient {
  final done = Completer<void>();
  bool cancelled = false;
  late final void Function(String) emit;
  late final List<Map<String, String>> sent;
  FitnessData? records;
  DateTime? date;

  @override
  void cancel() => cancelled = true;

  @override
  Future<void> chat(
    AiConfig config,
    List<Map<String, String>> messages, {
    required FitnessData? data,
    required DateTime? selected,
    required void Function(String) onText,
    required void Function(String) onData,
    required void Function(int) onUsage,
  }) {
    records = data;
    date = selected;
    emit = onText;
    sent = messages;
    if (data != null) onData('当日记录');
    onUsage(42);
    return done.future;
  }
}

Future<List<_Client>> _open(WidgetTester t, {bool share = false}) async {
  final clients = <_Client>[];
  await t.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => LibraryStore(),
      child: MaterialApp(
        home: AiChatPage(
          selected: DateTime.utc(2026, 5, 10),
          loadConfig: () async => AiConfig(
            baseUrl: 'https://example.invalid',
            key: 'fixture',
            model: 'demo-model',
            share: share,
          ),
          createClient: () {
            final client = _Client();
            clients.add(client);
            return client;
          },
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return clients;
}

Future<void> _tap(WidgetTester t, Finder button) async {
  await t.ensureVisible(button);
  await t.tap(button);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('我的页保留 AI 对话入口，安全配置不可读时允许重新设置', (t) async {
    const channel = MethodChannel('com.hiroshi.muscletrainer/aiVault');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'READ_FAILED');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(Trainer(LibraryStore()));
    await _tap(t, find.text('我的'));
    await _tap(t, find.text('AI 对话'));
    expect(find.text('前往设置'), findsOneWidget);
    expect(find.textContaining('无法读取已保存的配置'), findsOneWidget);
  });

  for (final width in [360.0, 1280.0]) {
    testWidgets('$width dp 日期、数据提示、流式 Markdown、用量和清空', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 800);
      addTearDown(() {
        t.view.resetPhysicalSize();
        t.view.resetDevicePixelRatio();
      });
      final clients = await _open(t, share: true);
      expect(find.textContaining('2026-05-10'), findsOneWidget);
      await _tap(t, find.text('今天还差多少蛋白质？'));
      final c = clients.single;
      expect(c.records, isNotNull);
      expect(c.date, DateTime.utc(2026, 5, 10));
      c.emit('## 今日\n- **蛋白质** ');
      await t.pump();
      expect(find.textContaining('• 蛋白质'), findsOneWidget);
      c.emit('10 g\n![图](https://example.invalid/a)');
      c.done.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('蛋白质 10 g'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.text('已带入：当日记录 · 42 tokens'), findsOneWidget);
      await _tap(t, find.byTooltip('清空对话'));
      await _tap(t, find.text('本周饮食达标几天？'));
      expect(clients.last.sent, hasLength(1));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('通用问答不提供日期和查询，停止、失败、后台均能重试，忽略迟到的结果', (t) async {
    final clients = await _open(t);
    expect(find.textContaining('通用问答'), findsOneWidget);
    await _tap(t, find.text('今天还差多少蛋白质？'));
    final first = clients.single;
    expect(first.records, isNull);
    expect(first.date, isNull);
    await _tap(t, find.byTooltip('停止生成'));
    expect(first.cancelled, isTrue);
    await _tap(t, find.text('重试'));
    first.emit('旧请求');
    first.done.complete();
    clients.last.done.completeError(const AiError('网络连接失败'));
    await t.pumpAndSettle();
    expect(find.text('网络连接失败'), findsOneWidget);
    expect(find.text('旧请求'), findsNothing);
    await _tap(t, find.text('重试'));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
    expect(clients.last.cancelled, isTrue);
    expect(find.text('重试'), findsOneWidget);
    await _tap(t, find.text('重试'));
    final last = clients.last;
    await _tap(t, find.byTooltip('清空对话'));
    expect(last.cancelled, isTrue);
    last.emit('已清空');
    last.done.complete();
    await t.pumpAndSettle();
    expect(find.text('已清空'), findsNothing);
    expect(find.byTooltip('清空对话'), findsNothing);
  });

  testWidgets('在设置中关闭共享并保存后，不再携带先前的回答、数据和选中日', (t) async {
    const channel = MethodChannel('com.hiroshi.muscletrainer/aiVault');
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'write');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(600, 1350);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    final clients = await _open(t, share: true);
    await _tap(t, find.text('本周饮食达标几天？'));
    clients.single.emit('此处包含此前的个人记录');
    clients.single.done.complete();
    await t.pumpAndSettle();
    await _tap(t, find.byTooltip('AI 设置'));
    await _tap(t, find.text('发送本地健身数据'));
    await _tap(t, find.text('保存配置'));
    expect(find.text('此处包含此前的个人记录'), findsNothing);
    await _tap(t, find.text('明天适合练什么？'));
    expect(clients.last.sent, hasLength(1));
    expect(clients.last.records, isNull);
    expect(clients.last.date, isNull);
  });

  testWidgets('上下文最多六轮，退出聊天中断请求', (t) async {
    final clients = await _open(t);
    for (var i = 0; i < 7; i++) {
      await t.enterText(find.byType(TextField), '提问$i');
      await _tap(t, find.byTooltip('发送'));
      clients.last.emit('回答$i');
      clients.last.done.complete();
      await t.pumpAndSettle();
    }
    await t.enterText(find.byType(TextField), '提问7');
    await _tap(t, find.byTooltip('发送'));
    expect(clients.last.sent, hasLength(11));
    expect(clients.last.sent.first['content'], '提问2');
    await t.pumpWidget(const SizedBox.shrink());
    expect(clients.last.cancelled, isTrue);
  });
}
