import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'ai_client.dart';
import 'ai_config.dart';
import 'ai_data.dart';
import 'ai_settings.dart';
import 'painter.dart';
import 'store.dart';

void openAiChat(BuildContext context, {DateTime? selected}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => AiChatPage(selected: selected)),
  );
}

class AiChatEntry extends StatelessWidget {
  const AiChatEntry({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(Icons.auto_awesome_outlined, color: cobalt),
      title: const Text('AI 对话'),
      subtitle: const Text('问饮食和训练，管理模型与数据授权'),
      trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      onTap: () => openAiChat(context),
    ),
  );
}

class AiChatPage extends StatefulWidget {
  const AiChatPage({
    super.key,
    this.selected,
    this.createClient,
    this.loadConfig,
  });
  final DateTime? selected;
  final AiClient Function()? createClient;
  final Future<AiConfig?> Function()? loadConfig;

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _Turn {
  _Turn(this.question);
  final String question;
  String answer = '';
  String? error, scope;
  int? usage;
  bool complete = false;
}

class _AiChatPageState extends State<AiChatPage> with WidgetsBindingObserver {
  final _draft = TextEditingController();
  final _scroll = ScrollController();
  final _turns = <_Turn>[];
  AiConfig? _config;
  AiClient? _active;
  bool _loading = true, _readFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  Future<void> _load() async {
    try {
      _config = await (widget.loadConfig?.call() ?? const AiVault().read());
      _readFailed = false;
    } catch (_) {
      _readFailed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancel();
    _draft.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_active != null &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      _stop('应用已转入后台，生成中断');
    }
  }

  void _cancel() {
    final client = _active;
    _active = null;
    client?.cancel();
  }

  void _stop([String reason = '已停止生成']) {
    if (_active == null) return;
    _cancel();
    setState(() => _turns.last.error = reason);
  }

  void _clear() {
    _cancel();
    _draft.clear();
    setState(_turns.clear);
  }

  Future<void> _settings() async {
    FocusScope.of(context).unfocus();
    _stop();
    final result = await openAiSettings(context, _config);
    if (!mounted) return;
    if (identical(result, _config)) {
      if (_readFailed) {
        setState(() => _loading = true);
        await _load();
      }
      return;
    }
    _clear();
    setState(() {
      _config = result;
      _readFailed = false;
    });
  }

  Future<void> _send(String text, {_Turn? retry}) async {
    final config = _config;
    final question = text.trim();
    if (config == null || _active != null || question.isEmpty) return;
    if (retry != null) {
      if (_turns.last != retry) return;
      _turns.removeLast();
    } else {
      _draft.clear();
    }
    final prior = _turns.reversed
        .where((turn) => turn.complete)
        .take(5)
        .toList();
    final messages = [
      for (final turn in prior.reversed) ...[
        {'role': 'user', 'content': turn.question},
        {
          'role': 'assistant',
          'content': turn.answer.characters.take(3000).toString(),
        },
      ],
      {'role': 'user', 'content': question},
    ];
    final turn = _Turn(question);
    if (config.share && prior.any((item) => item.scope != null)) {
      turn.scope = '此前对话中的健身信息';
    }
    final client = widget.createClient?.call() ?? AiClient();
    setState(() {
      _active = client;
      _turns.add(turn);
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    bool current() =>
        mounted && identical(_active, client) && _turns.last == turn;
    try {
      final selected = config.share ? widget.selected : null;
      await client.chat(
        config,
        messages,
        selected: selected,
        data: config.share
            ? FitnessData(context.read<LibraryStore>(), selected: selected)
            : null,
        onText: (part) {
          if (current()) setState(() => turn.answer += part);
        },
        onData: (scope) {
          if (current()) setState(() => turn.scope = scope);
        },
        onUsage: (usage) {
          if (current()) setState(() => turn.usage = usage);
        },
      );
      if (!current()) return;
      if (turn.answer.trim().isEmpty) throw const AiError('模型没有返回内容');
      turn.complete = true;
    } catch (error) {
      if (current()) {
        turn.error = error is AiError ? error.toString() : '生成失败，请重试';
      }
    } finally {
      if (current()) setState(() => _active = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 对话'),
        actions: [
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: '清空对话',
              onPressed: _clear,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          IconButton(
            tooltip: 'AI 设置',
            onPressed: _loading ? null : _settings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : config == null
                ? _welcome()
                : Column(
                    children: [
                      _status(config),
                      Expanded(
                        child: _turns.isEmpty ? _welcome() : _conversation(),
                      ),
                      _composer(),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _status(AiConfig config) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    child: Column(
      children: [
        Text(
          config.model,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          !config.share
              ? '通用问答 · 未带入本地数据'
              : '允许按需查询${widget.selected == null ? '' : ' · 已选 ${dayKey(widget.selected)}'}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: config.share ? mint : muted),
        ),
      ],
    ),
  );

  Widget _welcome() {
    final configured = _config != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 30, 20, 16),
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: CircleAvatar(
            radius: 25,
            backgroundColor: cobalt,
            child: Icon(Icons.auto_awesome_rounded, color: Colors.white),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          configured ? '想聊聊饮食还是训练？' : '连接你的 AI 模型',
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          _readFailed
              ? '无法读取已保存的配置。请进入设置重新填写或清除。'
              : !configured
              ? '填写供应商地址和 API Key，选择模型后即可对话。仅在你授权后，才会发送本地健身记录。'
              : _config!.share
              ? '可以查询饮食和训练记录，无法修改记录。退出此页后对话会清空。'
              : '当前只能回答通用问题。要分析个人记录，请在设置中开启“发送本地健身数据”。',
          style: const TextStyle(color: muted, height: 1.6),
        ),
        const SizedBox(height: 24),
        if (!configured)
          FilledButton.icon(
            onPressed: _settings,
            icon: const Icon(Icons.tune_rounded),
            label: const Text('前往设置'),
          )
        else
          for (final question in const [
            '今天还差多少蛋白质？',
            '本周饮食达标几天？',
            '最近一周练了哪些部位？',
            '明天适合练什么？',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  title: Text(question),
                  trailing: const Icon(
                    Icons.north_east_rounded,
                    color: cobalt,
                    size: 19,
                  ),
                  onTap: () => _send(question),
                ),
              ),
            ),
      ],
    );
  }

  Widget _conversation() => ListView.builder(
    controller: _scroll,
    reverse: true,
    padding: const EdgeInsets.all(14),
    itemCount: _turns.length,
    itemBuilder: (_, index) {
      final turn = _turns[_turns.length - 1 - index];
      return Column(
        key: ObjectKey(turn),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              margin: const EdgeInsets.only(left: 36, top: 16, bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: cobalt,
                borderRadius: BorderRadius.circular(18),
              ),
              child: SelectableText(
                turn.question,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (turn.answer.isNotEmpty)
                  SelectionArea(child: _Answer(turn.answer))
                else if (turn.error == null)
                  const Text('正在生成…', style: TextStyle(color: muted)),
                if (turn.error != null) ...[
                  Text(
                    turn.error!,
                    style: const TextStyle(color: Color(0xffae3131)),
                  ),
                  if (index == 0)
                    TextButton.icon(
                      onPressed: () => _send(turn.question, retry: turn),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('重试'),
                    ),
                ],
                const SizedBox(height: 8),
                Text(
                  [
                    turn.scope == null ? '未带入本地数据' : '已带入：${turn.scope}',
                    if (turn.usage != null) '${turn.usage} tokens',
                  ].join(' · '),
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _composer() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: TextField(
            controller: _draft,
            minLines: 1,
            maxLines: 4,
            maxLength: 2000,
            textInputAction: TextInputAction.send,
            onSubmitted: (question) => _send(question),
            decoration: InputDecoration(
              counterText: '',
              hintText: '输入问题',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderSide: BorderSide.none,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (_active != null)
          IconButton.filled(
            tooltip: '停止生成',
            icon: const Icon(Icons.stop_rounded),
            onPressed: _stop,
          )
        else
          IconButton.filled(
            tooltip: '发送',
            icon: const Icon(Icons.arrow_upward_rounded),
            onPressed: () => _send(_draft.text),
          ),
      ],
    ),
  );
}

// Only style text. Links, HTML and image references cannot open or fetch URLs.
class _Answer extends StatelessWidget {
  const _Answer(this.text);
  final String text;

  static final _heading = RegExp(r'^(#{1,6})\s+');
  static final _bullet = RegExp(r'^[-*+]\s+');
  static final _inline = RegExp(
    r'\*\*([^*]+)\*\*|__([^_]+)__|`([^`]+)`|\*([^*]+)\*|~~([^~]+)~~|!?\[([^\]]{0,256})\]\([^)]{0,2048}\)',
  );

  static const _code = TextStyle(
    fontFamily: 'monospace',
    backgroundColor: wash,
  );

  Iterable<TextSpan> _spans(String value) sync* {
    var start = 0;
    for (final match in _inline.allMatches(value)) {
      if (match.start > start) {
        yield TextSpan(text: value.substring(start, match.start));
      }
      final bold = match[1] ?? match[2];
      yield TextSpan(
        text: bold ?? match[3] ?? match[4] ?? match[5] ?? match[6],
        style: bold != null
            ? const TextStyle(fontWeight: FontWeight.bold)
            : match[3] != null
            ? _code
            : match[4] != null
            ? const TextStyle(fontStyle: FontStyle.italic)
            : match[5] != null
            ? const TextStyle(decoration: TextDecoration.lineThrough)
            : const TextStyle(color: muted),
      );
      start = match.end;
    }
    if (start < value.length) yield TextSpan(text: value.substring(start));
  }

  @override
  Widget build(BuildContext context) {
    var fenced = false;
    final spans = <TextSpan>[];
    for (var line in text.split('\n')) {
      if (line.trimLeft().startsWith('```')) {
        fenced = !fenced;
        continue;
      }
      if (spans.isNotEmpty) spans.add(const TextSpan(text: '\n'));
      if (fenced) {
        spans.add(TextSpan(text: line, style: _code));
        continue;
      }
      final heading = _heading.firstMatch(line);
      final quote = line.startsWith('> ');
      if (heading != null) line = line.substring(heading.end);
      if (quote) line = '┃ ${line.substring(2)}';
      spans.add(
        TextSpan(
          style: heading != null
              ? TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: heading[1]!.length == 1 ? 20 : 17,
                )
              : quote
              ? const TextStyle(color: muted)
              : null,
          children: _spans(line.replaceFirst(_bullet, '• ')).toList(),
        ),
      );
    }
    return Text.rich(
      TextSpan(children: spans),
      style: const TextStyle(fontSize: 15, height: 1.55),
    );
  }
}
