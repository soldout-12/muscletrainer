import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/ai_client.dart';
import 'package:muscletrainer/ai_config.dart';
import 'package:muscletrainer/ai_settings.dart';

class _Vault extends AiVault {
  AiConfig? saved;
  bool cleared = false;

  @override
  Future<void> save(AiConfig config) async => saved = config;

  @override
  Future<void> clear() async => cleared = true;
}

// Deliberately allow completions after cancellation to exercise the page guards.
class _Client extends AiClient {
  final list = Completer<List<String>>();
  final connection = Completer<void>();
  bool cancelled = false;
  late final AiConfig request;

  @override
  Future<List<String>> models(AiConfig c) {
    request = c;
    return list.future;
  }

  @override
  Future<void> test(AiConfig c) {
    request = c;
    return connection.future;
  }

  @override
  void cancel() => cancelled = true;
}

const _existing = AiConfig(
  baseUrl: 'https://old.invalid/v1',
  key: 'stored-fixture',
  model: 'chosen',
  models: ['chosen', 'other'],
  share: true,
);

Finder _field(String name) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == name,
);

Future<void> _tap(WidgetTester t, String label) async {
  await t.ensureVisible(find.text(label));
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

class _Page {
  final clients = <_Client>[];
  final vault = _Vault();
  ({AiConfig? config})? returned;

  Future<void> open(
    WidgetTester t, {
    AiConfig? current,
    double width = 420,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 1250);
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                returned = await Navigator.push<({AiConfig? config})>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AiSettingsPage(
                      current: current,
                      vault: vault,
                      createClient: () {
                        final client = _Client();
                        clients.add(client);
                        return client;
                      },
                    ),
                  ),
                );
              },
              child: const Text('打开设置'),
            ),
          ),
        ),
      ),
    );
    await _tap(t, '打开设置');
  }
}

void main() {
  testWidgets('360 dp 直接粘贴地址与密钥，不打开键盘，自动拉取模型并保存', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    var clipboard = '  https://paste.invalid/v1/\n';
    var reads = 0;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        reads++;
        return {'text': clipboard};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final p = _Page();
    await p.open(t, width: 360);
    expect(reads, 0);
    expect(find.text('粘贴'), findsNWidgets(2));
    await t.tap(find.byTooltip('粘贴Base URL'));
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isFalse);
    expect(
      t.widget<TextField>(_field('Base URL')).controller!.text,
      'https://paste.invalid/v1/',
    );
    clipboard = '  clipboard-fixture\r\n';
    await t.tap(find.byTooltip('粘贴API Key'));
    await t.pump(const Duration(seconds: 1));
    expect(reads, 2);
    expect(t.testTextInput.isVisible, isFalse);
    expect(t.widget<TextField>(_field('API Key')).obscureText, isTrue);
    expect(p.clients.single.request.key, 'clipboard-fixture');
    expect(p.clients.single.request.endpoint.models.path, '/v1/models');
    p.clients.single.list.complete(['sample-model']);
    await t.pumpAndSettle();
    expect(find.text('sample-model'), findsOneWidget);
    await _tap(t, '保存配置');
    expect(p.vault.saved?.key, 'clipboard-fixture');
    expect(p.vault.saved?.share, isFalse);
  });

  testWidgets('空剪贴板、拒绝读取和粘错字段不会覆盖原配置或发出请求', (t) async {
    final messenger = t.binding.defaultBinaryMessenger;
    String? clipboard;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method != 'Clipboard.getData') return null;
      if (clipboard == null) throw PlatformException(code: 'denied');
      return {'text': clipboard};
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final p = _Page();
    await p.open(t, current: _existing);
    for (final value in [null, '  ', 'https://wrong.invalid/', 'two\nlines']) {
      clipboard = value;
      await t.tap(find.byTooltip('粘贴API Key'));
      await t.pumpAndSettle();
    }
    clipboard = 'not-a-url-fixture';
    await t.tap(find.byTooltip('粘贴Base URL'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(_field('Base URL')).controller!.text,
      _existing.baseUrl,
    );
    expect(t.widget<TextField>(_field('API Key')).controller!.text, isEmpty);
    expect(p.clients, isEmpty);
    expect(t.testTextInput.isVisible, isFalse);
    await _tap(t, '保存配置');
    expect(p.vault.saved?.key, _existing.key);
    expect(p.vault.saved?.share, isTrue);
  });

  testWidgets('自动获取、单模型选中、替换密钥时忽略迟到的列表和连接结果', (t) async {
    final p = _Page();
    await p.open(t, width: 360);
    await t.enterText(_field('Base URL'), 'https://provider.invalid');
    await t.pump();
    expect(
      find.textContaining('https://provider.invalid/v1/chat/completions'),
      findsOneWidget,
    );
    await t.enterText(_field('API Key'), 'first-fixture');
    await t.pump(const Duration(milliseconds: 500));
    expect(p.clients, isEmpty);
    await t.pump(const Duration(milliseconds: 400));
    final old = p.clients.single;
    expect(old.request.key, 'first-fixture');
    await t.enterText(_field('API Key'), 'next-fixture');
    await t.pump(const Duration(seconds: 1));
    expect(old.cancelled, isTrue);
    expect(p.clients.last.request.key, 'next-fixture');
    p.clients.last.list.complete(['one']);
    await t.pumpAndSettle();
    old.list.complete(['stale']);
    await t.pumpAndSettle();
    expect(find.text('one'), findsOneWidget);
    expect(find.text('stale'), findsNothing);
    await _tap(t, '测试连接');
    final check = p.clients.last;
    expect(check.request.model, 'one');
    await t.enterText(_field('API Key'), 'replacement-fixture');
    await t.pump(const Duration(seconds: 1));
    expect(check.cancelled, isTrue);
    p.clients.last.list.complete(['new']);
    check.connection.complete();
    await t.pumpAndSettle();
    expect(find.textContaining('测试通过'), findsNothing);
    expect(find.text('new'), findsOneWidget);
    await _tap(t, '保存配置');
    expect(p.vault.saved?.key, 'replacement-fixture');
    expect(p.returned?.config?.model, 'new');
    expect(p.returned?.config?.share, isFalse);
  });

  testWidgets('切换供应商不沿用密钥和授权，搜索选择后刷新保留模型，授权可取消', (t) async {
    final p = _Page();
    await p.open(t, current: _existing, width: 1280);
    final field = t.widget<TextField>(_field('API Key'));
    expect(field.obscureText, isTrue);
    expect(field.controller?.text, isEmpty);
    expect(find.textContaining(_existing.key), findsNothing);
    expect(find.text('chosen'), findsOneWidget);
    await t.enterText(_field('Base URL'), 'http://new.invalid/');
    await t.pump();
    expect(find.textContaining('请使用 https'), findsOneWidget);
    await t.enterText(_field('Base URL'), 'https://new.invalid/');
    await t.pump(const Duration(seconds: 1));
    expect(p.clients, isEmpty);
    expect(find.text('chosen'), findsNothing);
    expect(find.textContaining('仅通用问答'), findsOneWidget);
    await t.enterText(_field('API Key'), 'new-fixture');
    await t.pump(const Duration(seconds: 1));
    expect(p.clients.single.request.endpoint.chat.host, 'new.invalid');
    expect(p.clients.single.request.key, 'new-fixture');
    p.clients.single.list.complete(['chosen', 'second']);
    await t.pumpAndSettle();
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, '保存配置'))
          .onPressed,
      isNull,
    );
    await _tap(t, '搜索并选择模型');
    await t.enterText(find.byType(TextField).last, 'SEC');
    await t.pumpAndSettle();
    expect(find.text('chosen'), findsNothing);
    await _tap(t, 'second');
    await t.tap(find.text('刷新'));
    await t.pump();
    p.clients.last.list.complete(['third', 'second']);
    await t.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    await _tap(t, '发送本地健身数据');
    expect(find.textContaining('发送至 new.invalid'), findsOneWidget);
    await _tap(t, '取消');
    expect(find.textContaining('仅通用问答'), findsOneWidget);
    await _tap(t, '发送本地健身数据');
    await _tap(t, '允许');
    await _tap(t, '保存配置');
    expect(p.vault.saved?.share, isTrue);
    expect(p.vault.saved?.model, 'second');
    expect(p.vault.saved?.models, ['third', 'second']);
    expect(p.returned?.config, same(p.vault.saved));
  });

  testWidgets('供应商无模型列表时手动输入，测试可用后保存', (t) async {
    final p = _Page();
    await p.open(t);
    await t.enterText(_field('Base URL'), 'https://manual.invalid');
    await t.enterText(_field('API Key'), 'manual-fixture');
    await t.pump(const Duration(seconds: 1));
    p.clients.single.list.completeError(const AiError('供应商没有返回可选模型。'));
    await t.pumpAndSettle();
    expect(find.textContaining('自动获取失败'), findsOneWidget);
    await t.enterText(_field('模型名'), 'manual-model');
    await t.pump();
    await _tap(t, '测试连接');
    expect(p.clients.last.request.model, 'manual-model');
    p.clients.last.connection.complete();
    await t.pumpAndSettle();
    expect(find.textContaining('测试通过'), findsOneWidget);
    await _tap(t, '保存配置');
    expect(p.vault.saved?.model, 'manual-model');
    expect(p.vault.saved?.models, isEmpty);
  });

  testWidgets('清除密钥需要确认，取消保留配置，确认返回空配置', (t) async {
    final p = _Page();
    await p.open(t, current: _existing);
    await _tap(t, '清除配置和密钥');
    await _tap(t, '取消');
    expect(p.vault.cleared, isFalse);
    await _tap(t, '清除配置和密钥');
    await _tap(t, '清除');
    expect(p.vault.cleared, isTrue);
    expect(p.returned, isNotNull);
    expect(p.returned!.config, isNull);
  });
}
