import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muscletrainer/main.dart';
import 'package:muscletrainer/store.dart';

void main() {
  for (final width in [360.0, 1280.0]) {
    testWidgets('$width dp 署名、网站、仓库、链接回退与许可', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 800);
      const channel = MethodChannel('com.hiroshi.muscletrainer/about');
      final urls = <String>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'version') return '0.3.3+9';
        expect(call.method, 'open');
        urls.add(call.arguments as String);
        if (urls.length > 3) throw PlatformException(code: 'OPEN_FAILED');
        return true;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        t.view.resetPhysicalSize();
        t.view.resetDevicePixelRatio();
      });
      await t.pumpWidget(Trainer(LibraryStore()));
      Future<void> tap(Finder f) async {
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('我的'));
      await tap(find.text('关于增肌助手'));
      expect(find.textContaining('开发者 TA   ·   v0.3.3'), findsOneWidget);
      expect(find.text('创建于 2026 年 12 月 28 日'), findsOneWidget);
      Finder icon(String file) => find.byWidgetPredicate(
        (w) => w is Image && w.image == AssetImage('assets/brand/$file.png'),
      );
      await tap(icon('techatlas'));
      await tap(find.text('个人网站'));
      // The row handles taps at the icon position, even before image decoding.
      await t.tapAt(t.getCenter(icon('github')));
      await t.pumpAndSettle();
      expect(urls, [
        'https://techatlas.top/',
        'https://techatlas.top/',
        'https://github.com/soldout-12/muscletrainer',
      ]);
      await tap(find.text('GitHub 项目'));
      expect(find.text('复制链接'), findsOneWidget);
      await tap(find.text('关闭'));
      await t.drag(find.byType(ListView).last, const Offset(0, -650));
      await t.pumpAndSettle();
      expect(find.text('© 2026 TA 版权所有'), findsOneWidget);
      await tap(find.text('开源许可'));
      expect(find.byType(LicensePage), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('我的收藏  ·  0'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
}
