import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

class UpdateError implements Exception {
  final String message;
  const UpdateError(this.message);

  @override
  String toString() => message;
}

class UpdateCancelled implements Exception {
  const UpdateCancelled();
}

class UpdateInfo {
  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String sha256;
  final int sizeBytes;
  final String notes;
  final bool forceUpdate;

  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.sha256,
    required this.sizeBytes,
    required this.notes,
    this.forceUpdate = false,
  });

  static final _shaPattern = RegExp(r'^[0-9a-fA-F]{64}$');

  factory UpdateInfo.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('更新清单不是 JSON 对象');
    }
    final code = raw['versionCode'];
    if (code is! int || code <= 0) {
      throw const FormatException('versionCode 无效');
    }
    final name = raw['versionName'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException('versionName 无效');
    }
    final url = raw['apkUrl'];
    if (url is! String) {
      throw const FormatException('apkUrl 无效');
    }
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
      throw const FormatException('apkUrl 必须为 HTTPS 地址');
    }
    final sha = raw['sha256'];
    if (sha is! String || !_shaPattern.hasMatch(sha)) {
      throw const FormatException('sha256 格式无效');
    }
    final size = raw['sizeBytes'];
    if (size is! int || size <= 0) {
      throw const FormatException('sizeBytes 无效');
    }
    final notes = raw['notes'];
    if (notes is! String) {
      throw const FormatException('notes 无效');
    }
    final force = raw['forceUpdate'];
    if (force != null && force is! bool) {
      throw const FormatException('forceUpdate 无效');
    }
    return UpdateInfo(
      versionCode: code,
      versionName: name.trim(),
      apkUrl: url,
      sha256: sha.toLowerCase(),
      sizeBytes: size,
      notes: notes,
      forceUpdate: (force as bool?) ?? false,
    );
  }
}

class AppVersionInfo {
  final String versionName;
  final int versionCode;
  final String cacheDir;
  final String filesDir;

  const AppVersionInfo({
    required this.versionName,
    required this.versionCode,
    required this.cacheDir,
    required this.filesDir,
  });
}

class CancelToken {
  bool _cancelled = false;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _cancelled;

  void onCancel(void Function() listener) {
    if (_cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final copy = List<void Function()>.of(_listeners);
    _listeners.clear();
    for (final fn in copy) {
      fn();
    }
  }
}

class DailyCheckStore {
  final Directory filesDir;
  static const fileName = 'update_last_check.txt';

  const DailyCheckStore(this.filesDir);

  File get _file => File('${filesDir.path}${Platform.pathSeparator}$fileName');

  static String formatDay(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<bool> shouldCheckToday(DateTime now) async {
    try {
      if (!await _file.exists()) return true;
      final last = (await _file.readAsString()).trim();
      return last != formatDay(now);
    } catch (_) {
      return true;
    }
  }

  Future<void> markChecked(DateTime now) async {
    try {
      if (!await filesDir.exists()) {
        await filesDir.create(recursive: true);
      }
      await _file.writeAsString(formatDay(now));
    } catch (_) {
      // Ignore persistence failures so update checks never crash the app.
    }
  }
}

class Updater {
  final String manifestUrl;
  final HttpClient Function() _clientFactory;
  final Duration connectTimeout;
  final Duration checkTimeout;
  final Duration stallTimeout;

  Updater({
    required this.manifestUrl,
    HttpClient Function()? clientFactory,
    this.connectTimeout = const Duration(seconds: 15),
    this.checkTimeout = const Duration(seconds: 20),
    this.stallTimeout = const Duration(seconds: 30),
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  HttpClient _newClient() {
    final client = _clientFactory();
    client.connectionTimeout = connectTimeout;
    return client;
  }

  Future<UpdateInfo?> check(int currentCode) async {
    final uri = Uri.tryParse(manifestUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const UpdateError('更新信息格式错误，请联系开发者');
    }
    final client = _newClient();
    try {
      return await _fetchManifest(client, uri, currentCode)
          .timeout(checkTimeout);
    } on UpdateError {
      rethrow;
    } on FormatException {
      throw const UpdateError('更新信息格式错误，请联系开发者');
    } on SocketException {
      throw const UpdateError('网络连接失败，请检查网络后重试');
    } on HandshakeException {
      throw const UpdateError('网络连接失败，请检查网络后重试');
    } on TimeoutException {
      throw const UpdateError('网络连接失败，请检查网络后重试');
    } on HttpException {
      throw const UpdateError('网络连接失败，请检查网络后重试');
    } finally {
      client.close(force: true);
    }
  }

  Future<UpdateInfo?> _fetchManifest(
    HttpClient client,
    Uri uri,
    int currentCode,
  ) async {
    final req = await client.getUrl(uri);
    req.followRedirects = true;
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    req.headers.set(HttpHeaders.userAgentHeader, 'MuscleTrainer-Android');
    final res = await req.close();
    if (res.statusCode == 404) {
      await res.drain<void>();
      throw const UpdateError('未找到更新信息（404），请稍后再试');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      await res.drain<void>();
      throw UpdateError('服务器返回错误（HTTP ${res.statusCode}）');
    }
    final body = await res.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    final info = UpdateInfo.fromJson(decoded);
    return info.versionCode > currentCode ? info : null;
  }

  Future<String> download(
    UpdateInfo info,
    Directory dir, {
    void Function(int received, int total)? onProgress,
    void Function()? onVerifying,
    CancelToken? cancelToken,
  }) async {
    if (cancelToken?.isCancelled ?? false) {
      throw const UpdateCancelled();
    }
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    await _cleanupOldFiles(dir, info.versionCode);

    final sep = Platform.pathSeparator;
    final apkFile = File('${dir.path}${sep}muscletrainer-${info.versionCode}.apk');
    final partFile = File('${apkFile.path}.part');

    if (await apkFile.exists()) {
      onVerifying?.call();
      if (await _verifyFile(apkFile, info)) {
        onProgress?.call(info.sizeBytes, info.sizeBytes);
        return apkFile.path;
      }
      await _safeDelete(apkFile);
    }

    var existing = 0;
    if (await partFile.exists()) {
      existing = await partFile.length();
      if (existing > info.sizeBytes) {
        await _safeDelete(partFile);
        existing = 0;
      } else if (existing == info.sizeBytes) {
        onVerifying?.call();
        if (await _verifyFile(partFile, info)) {
          await _safeDelete(apkFile);
          await partFile.rename(apkFile.path);
          onProgress?.call(info.sizeBytes, info.sizeBytes);
          return apkFile.path;
        }
        await _safeDelete(partFile);
        throw const UpdateError('安装包校验失败，已删除损坏文件，请重试');
      }
    }

    final uri = Uri.parse(info.apkUrl);
    final client = _newClient();
    HttpClientRequest? req;
    IOSink? sink;
    var headersReceived = false;
    cancelToken?.onCancel(() {
      try {
        req?.abort();
      } catch (_) {}
      client.close(force: true);
    });

    try {
      req = await client.getUrl(uri).timeout(connectTimeout);
      req.followRedirects = true;
      req.headers.set(HttpHeaders.userAgentHeader, 'MuscleTrainer-Android');
      if (existing > 0) {
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$existing-');
      }
      final res = await req.close().timeout(connectTimeout);
      headersReceived = true;
      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateCancelled();
      }

      if (res.statusCode == 404) {
        await res.drain<void>();
        throw const UpdateError('未找到安装包（404），请稍后再试');
      }
      if (res.statusCode == 416) {
        await res.drain<void>();
        await _safeDelete(partFile);
        throw const UpdateError('下载中断，可点击重试继续下载');
      }

      final isPartial = res.statusCode == 206;
      if (!isPartial && res.statusCode != 200) {
        await res.drain<void>();
        throw UpdateError('服务器返回错误（HTTP ${res.statusCode}）');
      }

      var append = false;
      var received = 0;
      if (isPartial && existing > 0) {
        final contentRange = res.headers.value(HttpHeaders.contentRangeHeader);
        if (contentRange != null && !contentRange.startsWith('bytes $existing-')) {
          await res.drain<void>();
          await _safeDelete(partFile);
          throw const UpdateError('下载中断，可点击重试继续下载');
        }
        append = true;
        received = existing;
      }

      sink = partFile.openWrite(
        mode: append ? FileMode.append : FileMode.write,
      );
      onProgress?.call(received, info.sizeBytes);

      final iterator = StreamIterator<List<int>>(res);
      try {
        while (true) {
          if (cancelToken?.isCancelled ?? false) {
            throw const UpdateCancelled();
          }
          final hasNext = await iterator.moveNext().timeout(stallTimeout);
          if (!hasNext) break;
          if (cancelToken?.isCancelled ?? false) {
            throw const UpdateCancelled();
          }
          final chunk = iterator.current;
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, info.sizeBytes);
        }
      } finally {
        await iterator.cancel();
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (cancelToken?.isCancelled ?? false) {
        throw const UpdateCancelled();
      }

      onVerifying?.call();
      if (!await _verifyFile(partFile, info)) {
        await _safeDelete(partFile);
        throw const UpdateError('安装包校验失败，已删除损坏文件，请重试');
      }

      await _safeDelete(apkFile);
      await partFile.rename(apkFile.path);
      return apkFile.path;
    } on UpdateCancelled {
      rethrow;
    } on UpdateError {
      rethrow;
    } on SocketException {
      if (cancelToken?.isCancelled ?? false) throw const UpdateCancelled();
      throw UpdateError(
        headersReceived ? '下载中断，可点击重试继续下载' : '网络连接失败，请检查网络后重试',
      );
    } on HandshakeException {
      if (cancelToken?.isCancelled ?? false) throw const UpdateCancelled();
      throw const UpdateError('网络连接失败，请检查网络后重试');
    } on TimeoutException {
      if (cancelToken?.isCancelled ?? false) throw const UpdateCancelled();
      throw UpdateError(
        headersReceived ? '下载中断，可点击重试继续下载' : '网络连接失败，请检查网络后重试',
      );
    } on HttpException {
      if (cancelToken?.isCancelled ?? false) throw const UpdateCancelled();
      throw UpdateError(
        headersReceived ? '下载中断，可点击重试继续下载' : '网络连接失败，请检查网络后重试',
      );
    } finally {
      if (sink != null) {
        try {
          await sink.flush();
          await sink.close();
        } catch (_) {}
      }
      client.close(force: true);
    }
  }

  Future<bool> _verifyFile(File file, UpdateInfo info) async {
    try {
      final length = await file.length();
      if (length != info.sizeBytes) return false;
      final digest = await sha256.bind(file.openRead()).first;
      return digest.toString().toLowerCase() == info.sha256.toLowerCase();
    } catch (_) {
      return false;
    }
  }

  Future<void> _cleanupOldFiles(Directory dir, int keepVersionCode) async {
    final pattern = RegExp(r'^muscletrainer-(\d+)\.apk(\.part)?$');
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        final match = pattern.firstMatch(name);
        if (match == null) continue;
        final code = int.tryParse(match.group(1)!);
        if (code != keepVersionCode) {
          await _safeDelete(entity);
        }
      }
    } catch (_) {
      // Ignore cleanup errors.
    }
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}

class UpdatePlatform {
  static const _channel = MethodChannel('com.hiroshi.muscletrainer/update');

  Future<AppVersionInfo> getInfo() async {
    final res = await _channel.invokeMapMethod<String, dynamic>('info');
    if (res == null) {
      throw const UpdateError('无法读取当前版本信息');
    }
    final name = res['versionName'];
    final code = res['versionCode'];
    final cacheDir = res['cacheDir'];
    final filesDir = res['filesDir'];
    if (name is! String ||
        code is! int ||
        cacheDir is! String ||
        filesDir is! String) {
      throw const UpdateError('无法读取当前版本信息');
    }
    return AppVersionInfo(
      versionName: name,
      versionCode: code,
      cacheDir: cacheDir,
      filesDir: filesDir,
    );
  }

  Future<bool> canInstall() async {
    final res = await _channel.invokeMethod<bool>('canInstall');
    return res ?? false;
  }

  Future<void> openInstallSettings() async {
    await _channel.invokeMethod<bool>('openInstallSettings');
  }

  Future<void> install(String path) async {
    await _channel.invokeMethod<bool>('install', {'path': path});
  }
}
