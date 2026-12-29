import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ai_config.dart';
import 'ai_client.dart';
import 'painter.dart';

Future<AiConfig?> openAiSettings(
  BuildContext context,
  AiConfig? current,
) async {
  final result = await Navigator.push<({AiConfig? config})>(
    context,
    MaterialPageRoute(builder: (_) => AiSettingsPage(current: current)),
  );
  return result == null ? current : result.config;
}

class AiSettingsPage extends StatefulWidget {
  final AiConfig? current;
  final AiClient Function()? createClient;
  final AiVault vault;
  const AiSettingsPage({
    super.key,
    this.current,
    this.createClient,
    this.vault = const AiVault(),
  });
  @override
  State<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends State<AiSettingsPage> {
  late final _url = TextEditingController(text: widget.current?.baseUrl);
  final _secret = TextEditingController();
  late final _model = TextEditingController(text: widget.current?.model);
  late bool _share = widget.current?.share ?? false,
      _stream = widget.current?.stream ?? true;
  late List<String> _models = widget.current?.models ?? [];
  late bool _manual = widget.current != null && !_models.contains(_model.text);
  bool _loading = false, _testing = false, _saving = false, _success = false;
  String? _notice;
  Timer? _timer;
  AiClient? _active;
  final _cache = <String, List<String>>{};
  final _choices = <String, String>{};
  AiEndpoint? get _endpoint {
    try {
      return AiEndpoint(_url.text);
    } on AiError {
      return null;
    }
  }

  bool get _same =>
      widget.current != null &&
      _endpoint?.base == widget.current!.endpoint.base;
  String get _key =>
      _secret.text.isEmpty && _same ? widget.current!.key : _secret.text.trim();
  bool get _ready =>
      _endpoint != null &&
      _key.isNotEmpty &&
      _model.text.trim().isNotEmpty &&
      !_model.text.contains(_key) &&
      !_loading;
  AiConfig _config() => AiConfig(
    baseUrl: _url.text.trim(),
    key: _key,
    model: _model.text.trim(),
    share: _share,
    stream: _stream,
    models: _models.take(500).toList(),
  );

  @override
  void initState() {
    super.initState();
    final c = widget.current;
    if (c != null) {
      _choices[c.endpoint.base] = c.model;
      _cache[c.endpoint.base] = c.models;
    }
  }

  @override
  void dispose() {
    _stop();
    _url.dispose();
    _secret.dispose();
    _model.dispose();
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    _active?.cancel();
    _active = null;
    _loading = _testing = false;
  }

  void _tip(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _paste({required bool url}) async {
    FocusScope.of(context).unfocus();
    if (!url && _endpoint == null) {
      _tip('请先填写供应商的 HTTPS 地址。');
      return;
    }
    final previousUrl = _url.text;
    final previousKey = _secret.text;
    final String text;
    try {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      text = clip?.text?.trim() ?? '';
    } on PlatformException {
      if (mounted) _tip('无法读取剪贴板，请允许粘贴或手动输入。');
      return;
    }
    if (!mounted ||
        _saving ||
        _url.text != previousUrl ||
        _secret.text != previousKey ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (text.isEmpty) {
      _tip('剪贴板中没有可粘贴的文字。');
      return;
    }
    if (url) {
      // Never show a misplaced key in the unmasked address field.
      try {
        AiEndpoint(text);
      } on AiError catch (e) {
        _tip(e.message);
        return;
      }
      if (text == previousUrl) return;
    } else if (text.contains('://') || RegExp(r'[^\x21-\x7e]').hasMatch(text)) {
      _tip('请单独复制 API Key，不要包含地址、空格或换行。');
      return;
    }
    final controller = url ? _url : _secret;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _changed(url: url);
  }

  // Keep the button outside the editable area so tapping it never opens an IME.
  Widget _providerField({required bool url}) {
    final label = url ? 'Base URL' : 'API Key';
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: url ? _url : _secret,
            keyboardType: url ? TextInputType.url : TextInputType.text,
            obscureText: !url,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            decoration: _field(
              label,
              url
                  ? 'https://api.openai.com/v1'
                  : _same
                  ? '••••••••  已保存'
                  : '填写供应商密钥',
            ),
            onChanged: (_) => _changed(url: url),
          ),
        ),
        const SizedBox(width: 4),
        Tooltip(
          message: '粘贴$label',
          child: TextButton(
            onPressed: () => _paste(url: url),
            child: const Text('粘贴'),
          ),
        ),
      ],
    );
  }

  void _changed({bool url = false}) {
    _stop();
    if (url) {
      _secret.clear();
      _share = false;
    }
    final base = _endpoint?.base;
    final valid = base != null && _key.isNotEmpty;
    setState(() {
      _notice = null;
      _success = false;
      _models = valid && _secret.text.isEmpty ? _cache[base] ?? [] : [];
      _model.text = valid && _secret.text.isEmpty ? _choices[base] ?? '' : '';
      _manual = false;
      if (valid) {
        _loading = true;
        _timer = Timer(const Duration(milliseconds: 800), _load);
      }
    });
  }

  Future<void> _load() async {
    _stop();
    final base = _endpoint?.base;
    if (base == null || _key.isEmpty) return;
    final client = _active = widget.createClient?.call() ?? AiClient();
    setState(() {
      _loading = true;
      _notice = null;
      _success = false;
    });
    try {
      final list = await client.models(_config());
      if (!mounted || _active != client) return;
      _cache[base] = list;
      final last = _choices[base];
      _models = list;
      _model.text = list.length == 1
          ? list.first
          : list.contains(last)
          ? last!
          : '';
      _manual = false;
    } on AiError catch (e) {
      if (!mounted || _active != client) return;
      _notice = '自动获取失败。$e 可手动填写模型名。';
      _manual = true;
    } finally {
      if (mounted && _active == client) {
        setState(() {
          _loading = false;
          _active = null;
        });
      }
    }
  }

  Future<void> _test() async {
    _stop();
    final client = _active = widget.createClient?.call() ?? AiClient();
    setState(() {
      _testing = true;
      _notice = null;
      _success = false;
    });
    try {
      await client.test(_config());
      if (!mounted || _active != client) return;
      _success = true;
      _notice = '测试通过，当前模型可以回复。';
    } on AiError catch (e) {
      if (!mounted || _active != client) return;
      _notice = e.message;
    } finally {
      if (mounted && _active == client) {
        setState(() {
          _testing = false;
          _active = null;
        });
      }
    }
  }

  Future<bool> _confirm(String title, String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> _persist({bool clear = false}) async {
    if (clear &&
        !await _confirm('清除 AI 配置？', '将移除本机保存的密钥、模型和当前对话。健身记录会保留。', '清除')) {
      return;
    }
    if (!mounted) return;
    _stop();
    final value = clear ? null : _config();
    setState(() {
      _saving = true;
      _notice = null;
    });
    try {
      if (value == null) {
        await widget.vault.clear();
      } else {
        await widget.vault.save(value);
      }
      if (mounted) Navigator.pop(context, (config: value));
    } on AiError catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _success = false;
          _notice = e.message;
        });
      }
    }
  }

  Future<void> _choose() async {
    final list = _models;
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        var filter = '';
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: FractionallySizedBox(
            heightFactor: .8,
            child: StatefulBuilder(
              builder: (ctx, update) {
                final items = list
                    .where((m) => m.toLowerCase().contains(filter))
                    .toList();
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: '搜索模型',
                        ),
                        onChanged: (v) =>
                            update(() => filter = v.trim().toLowerCase()),
                      ),
                    ),
                    if (items.isEmpty) const Text('没有匹配的模型'),
                    Expanded(
                      child: ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (_, i) => ListTile(
                          title: Text(items[i]),
                          selected: _model.text == items[i],
                          onTap: () => Navigator.pop(ctx, items[i]),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
    if (value != null && mounted) {
      setState(() {
        _model.text = value;
        _choices[_endpoint!.base] = value;
        _notice = null;
        _success = false;
      });
    }
  }

  InputDecoration _field(String label, String hint) => InputDecoration(
    labelText: label,
    floatingLabelBehavior: FloatingLabelBehavior.always,
    hintText: hint,
    filled: true,
    fillColor: wash,
    border: OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(12),
    ),
  );
  @override
  Widget build(BuildContext context) {
    String? problem;
    if (_url.text.isNotEmpty) {
      try {
        AiEndpoint(_url.text);
      } on AiError catch (e) {
        problem = e.message;
      }
    }
    final canFetch = _endpoint != null && _key.isNotEmpty;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('AI 设置')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 660),
              child: AbsorbPointer(
                absorbing: _saving,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                  children: [
                    const Text(
                      '使用兼容 OpenAI 的服务。对话将发送至你填写的地址，费用由供应商收取。',
                      style: TextStyle(color: muted),
                    ),
                    const SizedBox(height: 14),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              '供应商',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _providerField(url: true),
                            const SizedBox(height: 7),
                            Text(
                              problem ??
                                  (_endpoint == null
                                      ? '推荐填写 https://供应商域名/v1'
                                      : '请求地址\n${_endpoint!.chat}'),
                              style: TextStyle(
                                fontSize: 12,
                                color: problem == null
                                    ? muted
                                    : Colors.red.shade800,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _providerField(url: false),
                            const SizedBox(height: 6),
                            const Text(
                              '先粘贴地址，再粘贴密钥，即可自动获取模型。更换地址需重新填写密钥。',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    '对话模型',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (_loading)
                                  const SizedBox.square(
                                    dimension: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  ),
                                TextButton.icon(
                                  onPressed: canFetch && !_loading && !_testing
                                      ? _load
                                      : null,
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: const Text('刷新'),
                                ),
                              ],
                            ),
                            if (_manual)
                              TextField(
                                controller: _model,
                                enabled: !_testing,
                                decoration: _field('模型名', '填写供应商提供的模型 ID')
                                    .copyWith(
                                      errorText:
                                          _key.isNotEmpty &&
                                              _model.text.contains(_key)
                                          ? '请勿将密钥填入模型名'
                                          : null,
                                    ),
                                onChanged: (_) => setState(() {
                                  _notice = null;
                                  _success = false;
                                }),
                              )
                            else
                              OutlinedButton(
                                onPressed:
                                    _models.isEmpty || _loading || _testing
                                    ? null
                                    : _choose,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _loading
                                            ? '正在获取模型…'
                                            : _model.text.isEmpty
                                            ? (_models.isEmpty
                                                  ? '等待供应商配置'
                                                  : '搜索并选择模型')
                                            : _model.text,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const Icon(Icons.expand_more),
                                  ],
                                ),
                              ),
                            if (canFetch && !_loading)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed:
                                      _testing || (_manual && _models.isEmpty)
                                      ? null
                                      : () => setState(() {
                                          _manual = !_manual;
                                          _notice = null;
                                          _success = false;
                                          if (!_manual &&
                                              !_models.contains(_model.text)) {
                                            _model.clear();
                                          }
                                        }),
                                  child: Text(
                                    _manual
                                        ? (_models.isEmpty
                                              ? '已切换到手动填写'
                                              : '返回列表')
                                        : '手动填写模型名',
                                  ),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: _ready && !_testing ? _test : null,
                              icon: const Icon(Icons.wifi_tethering_rounded),
                              label: Text(_testing ? '测试中…' : '测试连接'),
                            ),
                            if (_notice != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  _notice!,
                                  style: TextStyle(
                                    color: _success
                                        ? mint
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      child: Column(
                        children: [
                          SwitchListTile(
                            title: const Text('流式输出'),
                            subtitle: const Text('边生成边显示回答'),
                            value: _stream,
                            onChanged: (v) => setState(() => _stream = v),
                          ),
                          SwitchListTile(
                            title: const Text('发送本地健身数据'),
                            subtitle: Text(
                              _share ? '允许按需查询饮食和训练记录' : '仅通用问答，不读取个人记录',
                            ),
                            value: _share,
                            onChanged: _endpoint == null
                                ? null
                                : (v) async {
                                    if (v &&
                                        !await _confirm(
                                          '允许发送健身数据？',
                                          '对话及相关饮食、营养目标、训练和备注将发送至 ${_endpoint!.chat.host}。如模型不支持工具调用，会发送最近 7 天和所选日期的汇总。',
                                          '允许',
                                        )) {
                                      return;
                                    }
                                    if (mounted) setState(() => _share = v);
                                  },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _ready && !_testing ? () => _persist() : null,
                      child: const Text('保存配置'),
                    ),
                    const SizedBox(height: 6),
                    const Center(
                      child: Text(
                        '保存或清除配置将结束当前对话。',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _persist(clear: true),
                      child: const Text(
                        '清除配置和密钥',
                        style: TextStyle(color: Color(0xffb42e36)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
