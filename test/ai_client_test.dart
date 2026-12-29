import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/ai_client.dart';
import 'package:muscletrainer/ai_config.dart';
import 'package:muscletrainer/ai_data.dart';
import 'package:muscletrainer/store.dart';

const config = AiConfig(
  baseUrl: 'https://example.invalid/v1/',
  key: 'test-only',
  model: 'demo',
);
const shared = AiConfig(
  baseUrl: 'https://example.invalid',
  key: 'test-only',
  model: 'demo',
  share: true,
);
AiResponse reply(Object obj, {int status = 200, bool split = false}) {
  final bytes = utf8.encode(obj is String ? obj : jsonEncode(obj));
  return (
    status: status,
    bytes: split
        ? Stream.fromIterable(bytes.map((b) => [b]))
        : Stream.value(bytes),
  );
}

Map<String, dynamic> chunk(Map<String, dynamic> delta) => {
  'choices': [
    {'delta': delta},
  ],
};
String event(Object json) => 'data: ${jsonEncode(json)}\r\n\r\n';
final answer = {
  'choices': [
    {
      'message': {'content': '完成'},
    },
  ],
};
Future<void> ask(
  AiClient client, {
  bool share = false,
  void Function(String)? text,
  void Function(String)? scope,
  void Function(int)? usage,
}) => client.chat(
  share ? shared : config,
  [
    {'role': 'user', 'content': '查一下'},
  ],
  data: FitnessData(LibraryStore(), selected: DateTime.utc(2025, 4, 3)),
  selected: DateTime.utc(2025, 4, 3),
  onText: text ?? (_) {},
  onData: scope ?? (_) {},
  onUsage: usage ?? (_) {},
);
Matcher error(String text) =>
    isA<AiError>().having((e) => e.message, 'message', contains(text));
void main() {
  test('规范化地址，保留自定义端点，拒绝凭据、参数和明文 HTTP', () {
    for (final suffix in ['', '/', '/v1', '/v1/', '/v1/chat/completions/']) {
      final api = AiEndpoint('https://example.invalid$suffix');
      expect(api.chat.path, '/v1/chat/completions');
      expect(api.models.path, '/v1/models');
    }
    expect(
      AiEndpoint('https://example.invalid/proxy/api/v2/').models.path,
      '/proxy/api/v2/models',
    );
    expect(
      AiEndpoint('https://example.invalid/chat/completions').chat.path,
      '/chat/completions',
    );
    for (final url in [
      'http://example.invalid',
      'https://a:b@example.invalid',
      'https://example.invalid?debug=true',
      'https://example.invalid#x',
      'bad',
      'https://',
      'https://bad address',
      'https://example.invalid:99999',
    ]) {
      expect(() => AiEndpoint(url), throwsA(isA<AiError>()), reason: url);
    }
  });
  test('自动取模型、去重、保留非对话模型，测试连接不带个人数据', () async {
    final client = AiClient(
      transport: (url, key, body) async {
        if (body == null) {
          expect(url.path, '/v1/models');
          return reply({
            'data': [
              for (final id in ['tts-a', 'demo', 'demo', 'image-b', 'b', ''])
                {'id': id},
            ],
          });
        }
        expect(url.path, '/v1/chat/completions');
        expect(body.containsKey('stream'), false);
        expect(body['messages'], hasLength(1));
        expect(body.containsKey('tools'), false);
        return reply(answer);
      },
    );
    expect(await client.models(config), ['demo', 'b', 'tts-a', 'image-b']);
    await client.test(shared);
    await expectLater(
      AiClient(
        transport: (_, _, _) async => reply({'data': []}),
      ).models(config),
      throwsA(error('没有返回')),
    );
  });
  test('通用模式无工具、无所选日期，逐字节解析中文 SSE、脱敏和用量', () async {
    var value = '', tokens = 0;
    final client = AiClient(
      transport: (_, _, body) async {
        expect(body!.containsKey('tools'), false);
        expect(jsonEncode(body), isNot(contains('2025-04-03')));
        return reply(
          ': keepalive\n\n${event(chunk({'content': '肌肉test-'}))}${event(chunk({'content': 'only恢复'}))}${event({
            'choices': [],
            'usage': {'total_tokens': 99},
          })}data: [DONE]\n\n',
          split: true,
        );
      },
    );
    await ask(
      client,
      text: (s) => value += s,
      scope: (_) => fail('不应使用数据'),
      usage: (n) => tokens = n,
    );
    expect(value, '肌肉••••恢复');
    expect(tokens, 99);
  });
  test('工具调用分片后在本地查询，仅回传结果并累计 token', () async {
    var step = 0, scope = '', tokens = 0;
    final client = AiClient(
      transport: (_, _, body) async {
        expect(body!['tools'], hasLength(5));
        if (++step == 1) {
          final one = chunk({
            'tool_calls': [
              {
                'index': 0,
                'id': 'call1',
                'function': {
                  'name': 'get_day_summary',
                  'arguments': '{"date":"2025-',
                },
              },
            ],
          });
          final two = chunk({
            'tool_calls': [
              {
                'index': 0,
                'function': {'arguments': '04-03"}'},
              },
            ],
          });
          return reply(
            '${event(one)}${event(two)}${event({
              'usage': {'total_tokens': 10},
            })}data: [DONE]\n\n',
            split: true,
          );
        }
        final messages = body['messages'] as List;
        expect(messages.last['role'], 'tool');
        expect(messages.last['tool_call_id'], 'call1');
        expect(messages.last['content'], contains('没有记录'));
        expect(messages.last['content'], contains('2025-04-03'));
        return reply({
          ...answer,
          'usage': {'total_tokens': 6},
        });
      },
    );
    await ask(
      client,
      share: true,
      scope: (s) => scope = s,
      usage: (n) => tokens = n,
    );
    expect(step, 2);
    expect(scope, contains('当日记录'));
    expect(tokens, 16);
  });
  test('明确拒绝参数时逐次降级，快照仅发送一次', () async {
    var step = 0;
    final client = AiClient(
      transport: (_, _, body) async {
        final b = body!;
        switch (step++) {
          case 0:
            return reply('unsupported temperature', status: 400);
          case 1:
            expect(b.containsKey('temperature'), false);
            return reply(
              'replace max_tokens by max_completion_tokens',
              status: 400,
            );
          case 2:
            expect(b['max_completion_tokens'], 2048);
            return reply('stream unsupported', status: 422);
          case 3:
            expect(b.containsKey('stream'), false);
            return reply('tools are not supported', status: 400);
          default:
            expect(b.containsKey('tools'), false);
            expect(b['messages'], hasLength(3));
            expect(jsonEncode(b), contains('近7天'));
            return reply(answer);
        }
      },
    );
    await ask(client, share: true);
    expect(step, 5);
  });
  test('错误分类，禁止回显原始错误，工具格式错误不触发快照', () async {
    for (final (status, hint) in [
      (301, '重定向'),
      (400, '400'),
      (401, '401'),
      (403, '403'),
      (404, '模型不存在'),
      (429, '429'),
      (503, '503'),
    ]) {
      var hits = 0;
      final client = AiClient(
        transport: (_, _, _) async {
          hits++;
          return reply('model invalid tool format test-only', status: status);
        },
      );
      await expectLater(
        ask(client, share: true),
        throwsA(
          allOf(
            error(hint),
            isA<AiError>().having(
              (e) => e.message,
              'message',
              isNot(contains(config.key)),
            ),
          ),
        ),
      );
      expect(hits, 1);
    }
    await expectLater(
      ask(
        AiClient(
          transport: (_, _, _) async => throw const SocketException('private'),
        ),
      ),
      throwsA(error('网络')),
    );
    await expectLater(
      ask(
        AiClient(
          transport: (_, _, _) async => throw TimeoutException('private'),
        ),
      ),
      throwsA(error('超时')),
    );
  });
  testWidgets('持续输出超过三分钟时按空闲间隔计时', (t) async {
    Stream<List<int>> input() async* {
      for (final word in ['持续', '输出', '完成']) {
        await Future<void>.delayed(const Duration(seconds: 95));
        yield utf8.encode(event(chunk({'content': word})));
      }
      yield utf8.encode('data: [DONE]\n\n');
    }

    final client = AiClient(
      transport: (_, _, _) async => (status: 200, bytes: input()),
    );
    var text = '';
    var finished = false;
    unawaited(ask(client, text: (s) => text += s).then((_) => finished = true));
    await t.pump();
    await t.pump(const Duration(seconds: 286));
    await t.pump();
    expect(finished, isTrue);
    expect(text, '持续输出完成');
  });
  test('流突然断开不当作完成，取消后不发起后续请求', () async {
    final client = AiClient(
      transport: (_, _, _) async => reply(event(chunk({'content': '开头'}))),
    );
    await expectLater(ask(client), throwsA(error('中断')));
    client.cancel();
    await expectLater(ask(client), throwsA(error('已停止')));
  });
  test('未授权工具和越权工具不执行，工具循环有界', () async {
    var attempts = 0;
    final client = AiClient(
      transport: (_, _, body) async {
        attempts++;
        final turns = body!['messages'] as List;
        if (turns.length > 2) expect(turns.last['content'], contains('无效查询'));
        return reply(
          chunk({
            'tool_calls': [
              {
                'id': 'n',
                'function': {'name': 'update_day', 'arguments': '{}'},
              },
            ],
          }),
        );
      },
    );
    await expectLater(ask(client), throwsA(error('超出')));
    expect(attempts, 1);
    await expectLater(ask(client, share: true), throwsA(error('超出')));
    expect(attempts, 5);
  });
}
