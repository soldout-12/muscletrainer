import 'dart:convert';

import 'package:flutter/services.dart';

class AiError implements Exception {
  final String message;
  const AiError(this.message);
  @override
  String toString() => message;
}

class AiEndpoint {
  final String base;
  Uri get models => Uri.parse('$base/models');
  Uri get chat => Uri.parse('$base/chat/completions');
  AiEndpoint._(this.base);

  factory AiEndpoint(String input) {
    final raw = input.trim();
    final uri = Uri.tryParse(raw);
    if (uri?.scheme == 'http') throw const AiError('请使用 https 地址，不支持明文 HTTP。');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.port < 1 ||
        uri.port > 65535 ||
        RegExp(r'[\s\\]').hasMatch(raw) ||
        uri.host.contains('%')) {
      throw const AiError('请输入完整的 HTTPS 地址，不含账号、查询参数或片段。');
    }
    var path = uri.path.replaceFirst(RegExp(r'/+$'), '');
    if (path.endsWith('/chat/completions')) {
      path = path.substring(0, path.length - '/chat/completions'.length);
    } else if (path.isEmpty) {
      path = '/v1';
    }
    return AiEndpoint._(uri.origin + path);
  }
}

class AiConfig {
  final String baseUrl, key, model;
  final bool share, stream;
  final List<String> models;
  const AiConfig({
    required this.baseUrl,
    required this.key,
    required this.model,
    this.share = false,
    this.stream = true,
    this.models = const [],
  });
  AiEndpoint get endpoint => AiEndpoint(baseUrl);
  Map<String, dynamic> toJson() => {
    'baseUrl': baseUrl,
    'key': key,
    'model': model,
    'share': share,
    'stream': stream,
    'models': models,
  };
}

class AiVault {
  const AiVault();
  static const _channel = MethodChannel('com.hiroshi.muscletrainer/aiVault');
  Future<AiConfig?> read() async {
    try {
      final raw = await _channel.invokeMethod<String>('read');
      if (raw == null) return null;
      final obj = jsonDecode(raw) as Map;
      final config = AiConfig(
        baseUrl: obj['baseUrl'],
        key: obj['key'],
        model: obj['model'],
        share: obj['share'] == true,
        stream: obj['stream'] != false,
        models: List<String>.from(obj['models'] ?? []),
      );
      config.endpoint;
      if (config.model.isEmpty || config.key.isEmpty) {
        throw const FormatException();
      }
      return config;
    } catch (_) {
      throw const AiError('无法读取安全配置，请重新配置或清除。');
    }
  }

  Future<void> save(AiConfig config) async {
    try {
      await _channel.invokeMethod<void>('write', jsonEncode(config.toJson()));
    } catch (_) {
      throw const AiError('无法安全保存，请检查系统存储后重试。');
    }
  }

  Future<void> clear() async {
    try {
      await _channel.invokeMethod<void>('clear');
    } catch (_) {
      throw const AiError('清除失败，请重试。');
    }
  }
}
