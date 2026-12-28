import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/store.dart';
import 'package:muscletrainer/update_ui.dart';
import 'package:muscletrainer/updater.dart';

class _NoopStore extends LibraryStore {}

String _sha256(List<int> bytes) => sha256.convert(bytes).toString();

void main() {
  late HttpServer server;
  late String baseUrl;
  late Directory tempDir;
  HttpOverrides? prevOverrides;

  setUp(() async {
    prevOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    tempDir = await Directory.systemTemp.createTemp('mt_updater_test_');
  });

  tearDown(() async {
    await server.close(force: true);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
    HttpOverrides.global = prevOverrides;
  });

  test('清单正常：有新版返回 UpdateInfo，无新版返回 null', () async {
    final manifest = {
      'versionCode': 7,
      'versionName': '0.3.1',
      'apkUrl': 'https://example.com/app-release.apk',
      'sha256': 'A' * 64,
      'sizeBytes': 1024,
      'notes': '测试版本',
      'forceUpdate': true,
    };
    server.listen((req) {
      req.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(manifest))
        ..close();
    });

    final updater = Updater(manifestUrl: '$baseUrl/latest.json');
    final info = await updater.check(6);
    expect(info, isNotNull);
    expect(info!.versionCode, 7);
    expect(info.versionName, '0.3.1');
    expect(info.sha256, 'a' * 64);
    expect(info.forceUpdate, isTrue);

    expect(await updater.check(7), isNull);
    expect(await updater.check(8), isNull);
  });

  test('清单 404 返回中文错误', () async {
    server.listen((req) {
      req.response
        ..statusCode = 404
        ..close();
    });
    final updater = Updater(manifestUrl: '$baseUrl/missing.json');
    await expectLater(
      updater.check(6),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '未找到更新信息（404），请稍后再试',
        ),
      ),
    );
  });

  test('清单非 2xx 返回 HTTP 状态码中文错误', () async {
    server.listen((req) {
      req.response
        ..statusCode = 502
        ..close();
    });
    final updater = Updater(manifestUrl: '$baseUrl/err.json');
    await expectLater(
      updater.check(6),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '服务器返回错误（HTTP 502）',
        ),
      ),
    );
  });

  test('JSON 格式错误与字段校验失败', () async {
    server.listen((req) {
      if (req.uri.path == '/bad-json') {
        req.response
          ..statusCode = 200
          ..write('{not valid json')
          ..close();
      } else {
        req.response
          ..statusCode = 200
          ..write(
            jsonEncode({
              'versionCode': 7,
              'versionName': '0.3.1',
              'apkUrl': 'http://insecure.example.com/app.apk',
              'sha256': '1234',
              'sizeBytes': 10,
              'notes': 'bad',
            }),
          )
          ..close();
      }
    });
    final u1 = Updater(manifestUrl: '$baseUrl/bad-json');
    await expectLater(
      u1.check(6),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '更新信息格式错误，请联系开发者',
        ),
      ),
    );
    final u2 = Updater(manifestUrl: '$baseUrl/bad-fields');
    await expectLater(
      u2.check(6),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '更新信息格式错误，请联系开发者',
        ),
      ),
    );
    expect(() => UpdateInfo.fromJson({'versionCode': 7}), throwsFormatException);
    expect(
      () => UpdateInfo.fromJson({
        'versionCode': 0,
        'versionName': '0.3.1',
        'apkUrl': 'https://example.com/a.apk',
        'sha256': '0' * 64,
        'sizeBytes': 1,
        'notes': '',
      }),
      throwsFormatException,
    );
  });

  test('连接被拒返回中文网络错误（A3）', () async {
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final closedPort = probe.port;
    await probe.close();

    final updater = Updater(
      manifestUrl: 'http://127.0.0.1:$closedPort/latest.json',
      connectTimeout: const Duration(seconds: 2),
      checkTimeout: const Duration(seconds: 3),
    );
    await expectLater(
      updater.check(6),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '网络连接失败，请检查网络后重试',
        ),
      ),
    );
  });

  test('下载成功并通过 SHA-256 校验，同时清理旧版本文件', () async {
    final payload = List<int>.generate(4096, (i) => i % 251);
    final oldFile = File('${tempDir.path}/muscletrainer-5.apk');
    final oldPart = File('${tempDir.path}/muscletrainer-5.apk.part');
    await oldFile.writeAsBytes([1, 2, 3]);
    await oldPart.writeAsBytes([4, 5, 6]);

    server.listen((req) {
      req.response
        ..statusCode = 200
        ..contentLength = payload.length
        ..add(payload)
        ..close();
    });

    final info = UpdateInfo(
      versionCode: 7,
      versionName: '0.3.1',
      apkUrl: '$baseUrl/app-release.apk',
      sha256: _sha256(payload),
      sizeBytes: payload.length,
      notes: 'ok',
    );
    final progress = <int>[];
    final updater = Updater(manifestUrl: '$baseUrl/latest.json');
    final path = await updater.download(
      info,
      tempDir,
      onProgress: (r, _) => progress.add(r),
    );
    expect(File(path).existsSync(), isTrue);
    expect(await File(path).readAsBytes(), payload);
    expect(oldFile.existsSync(), isFalse);
    expect(oldPart.existsSync(), isFalse);
    expect(progress.last, payload.length);
  });

  test('SHA-256 不一致时删除文件并报错（A4）', () async {
    final payload = utf8.encode('corrupted-apk-bytes');
    server.listen((req) {
      req.response
        ..statusCode = 200
        ..contentLength = payload.length
        ..add(payload)
        ..close();
    });

    final info = UpdateInfo(
      versionCode: 7,
      versionName: '0.3.1',
      apkUrl: '$baseUrl/app-release.apk',
      sha256: 'f' * 64,
      sizeBytes: payload.length,
      notes: 'tampered',
    );
    final updater = Updater(manifestUrl: '$baseUrl/latest.json');
    await expectLater(
      updater.download(info, tempDir),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '安装包校验失败，已删除损坏文件，请重试',
        ),
      ),
    );
    expect(File('${tempDir.path}/muscletrainer-7.apk').existsSync(), isFalse);
    expect(
      File('${tempDir.path}/muscletrainer-7.apk.part').existsSync(),
      isFalse,
    );
  });

  test('下载中途断开后保留 .part，重试时使用 Range 续传成功（A3）', () async {
    final payload = List<int>.generate(2048, (i) => (i * 13) % 256);
    var attempt = 0;
    String? receivedRange;

    server.listen((req) async {
      attempt++;
      receivedRange = req.headers.value(HttpHeaders.rangeHeader);
      if (attempt == 1) {
        final socket = await req.response.detachSocket(writeHeaders: false);
        const half = 1024;
        final headers =
            'HTTP/1.1 200 OK\r\n'
            'Content-Length: ${payload.length}\r\n'
            'Connection: close\r\n\r\n';
        socket.add(ascii.encode(headers));
        socket.add(payload.sublist(0, half));
        await socket.flush();
        await socket.close();
      } else {
        final match = RegExp(r'bytes=(\d+)-').firstMatch(receivedRange ?? '');
        final start = int.parse(match!.group(1)!);
        final rest = payload.sublist(start);
        req.response
          ..statusCode = 206
          ..headers.set(
            HttpHeaders.contentRangeHeader,
            'bytes $start-${payload.length - 1}/${payload.length}',
          )
          ..contentLength = rest.length
          ..add(rest)
          ..close();
      }
    });

    final info = UpdateInfo(
      versionCode: 7,
      versionName: '0.3.1',
      apkUrl: '$baseUrl/app-release.apk',
      sha256: _sha256(payload),
      sizeBytes: payload.length,
      notes: 'resume',
    );
    final updater = Updater(
      manifestUrl: '$baseUrl/latest.json',
      stallTimeout: const Duration(seconds: 5),
    );
    await expectLater(
      updater.download(info, tempDir),
      throwsA(
        isA<UpdateError>().having(
          (e) => e.message,
          'message',
          '下载中断，可点击重试继续下载',
        ),
      ),
    );
    final part = File('${tempDir.path}/muscletrainer-7.apk.part');
    expect(part.existsSync(), isTrue);
    expect(await part.length(), 1024);

    final path = await updater.download(info, tempDir);
    expect(receivedRange, 'bytes=1024-');
    expect(await File(path).readAsBytes(), payload);
  });

  test('每日最多静默检查一次', () async {
    final store = DailyCheckStore(tempDir);
    final day1 = DateTime(2026, 12, 28, 9, 0);
    final day1Later = DateTime(2026, 12, 28, 22, 30);
    final day2 = DateTime(2026, 12, 29, 8, 0);

    expect(await store.shouldCheckToday(day1), isTrue);
    await store.markChecked(day1);
    expect(await store.shouldCheckToday(day1Later), isFalse);
    expect(await store.shouldCheckToday(day2), isTrue);
  });

  testWidgets('非 Android 平台隐藏检查更新卡片且正常渲染', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 812);
    expect(supportsInAppUpdate, isFalse);
    await t.pumpWidget(Trainer(_NoopStore()));
    await t.tap(find.text('我的'));
    await t.pump();
    expect(find.text('检查更新'), findsNothing);
    expect(find.text('增肌助手'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
