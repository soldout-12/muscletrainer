import 'dart:io';

import 'package:flutter/material.dart';

import 'painter.dart';
import 'update_config.dart';
import 'updater.dart';

bool get supportsInAppUpdate => Platform.isAndroid;

class UpdateController extends ChangeNotifier {
  final Updater updater;
  final UpdatePlatform platform;

  AppVersionInfo? info;
  bool checking = false;
  String? _pendingInstallPath;
  bool _dialogOpen = false;
  bool _initialized = false;

  UpdateController({Updater? updater, UpdatePlatform? platform})
    : updater = updater ?? Updater(manifestUrl: updateManifestUrl),
      platform = platform ?? UpdatePlatform();

  Future<void> initAndMaybeSilentCheck(BuildContext context) async {
    if (!supportsInAppUpdate || _initialized) return;
    _initialized = true;
    try {
      info = await platform.getInfo();
      notifyListeners();
    } catch (_) {
      return;
    }
    final current = info!;
    final checkStore = DailyCheckStore(Directory(current.filesDir));
    final now = DateTime.now();
    if (!await checkStore.shouldCheckToday(now)) return;
    await checkStore.markChecked(now);
    try {
      final update = await updater.check(current.versionCode);
      if (update != null && context.mounted) {
        await _showUpdateDialog(context, update);
      }
    } catch (_) {
      // Silent check never interrupts or shows errors on failure.
    }
  }

  Future<void> checkManually(BuildContext context) async {
    if (!supportsInAppUpdate || checking) return;
    checking = true;
    notifyListeners();
    try {
      info ??= await platform.getInfo();
      final current = info!;
      final checkStore = DailyCheckStore(Directory(current.filesDir));
      await checkStore.markChecked(DateTime.now());
      final update = await updater.check(current.versionCode);
      if (!context.mounted) return;
      if (update == null) {
        _showSnack(context, '已是最新版本（${current.versionName}）');
      } else {
        await _showUpdateDialog(context, update);
      }
    } on UpdateError catch (e) {
      if (context.mounted) _showSnack(context, e.message);
    } catch (_) {
      if (context.mounted) _showSnack(context, '检查更新失败，请稍后重试');
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> onResumed(BuildContext context) async {
    final path = _pendingInstallPath;
    if (!supportsInAppUpdate || path == null) return;
    try {
      if (await platform.canInstall()) {
        _pendingInstallPath = null;
        await platform.install(path);
      }
    } catch (_) {
      if (context.mounted) {
        _showSnack(context, '拉起系统安装界面失败，请重试');
      }
    }
  }

  void _showSnack(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showUpdateDialog(BuildContext context, UpdateInfo update) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    try {
      final sizeMb = (update.sizeBytes / 1048576).toStringAsFixed(1);
      final accept = await showDialog<bool>(
        context: context,
        barrierDismissible: !update.forceUpdate,
        builder: (ctx) => PopScope(
          canPop: !update.forceUpdate,
          child: AlertDialog(
            title: Text('发现新版本 v${update.versionName}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '安装包大小：约 $sizeMb MB（版本号 ${update.versionCode}）',
                    style: const TextStyle(color: muted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    update.notes.trim().isEmpty
                        ? '优化体验与稳定性修复。'
                        : update.notes.trim(),
                  ),
                  if (update.forceUpdate) ...[
                    const SizedBox(height: 12),
                    const Text(
                      '此版本包含重要变更，需要更新后继续使用。',
                      style: TextStyle(
                        color: Color(0xffb42318),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (!update.forceUpdate)
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('稍后再说'),
                ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('立即更新'),
              ),
            ],
          ),
        ),
      );
      if (accept == true && context.mounted) {
        final path = await _showDownloadDialog(context, update);
        if (path != null && context.mounted) {
          await _tryInstall(context, path, forceUpdate: update.forceUpdate);
        } else if (update.forceUpdate && context.mounted) {
          // User cancelled during force update: reopen prompt so it stays mandatory.
          _dialogOpen = false;
          await _showUpdateDialog(context, update);
        }
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<String?> _showDownloadDialog(
    BuildContext context,
    UpdateInfo update,
  ) async {
    final current = info ?? await platform.getInfo();
    info = current;
    if (!context.mounted) return null;
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _DownloadDialog(
        updater: updater,
        update: update,
        targetDir: Directory(current.cacheDir),
      ),
    );
  }

  Future<void> _tryInstall(
    BuildContext context,
    String path, {
    required bool forceUpdate,
  }) async {
    bool allowed = false;
    try {
      allowed = await platform.canInstall();
    } catch (_) {
      allowed = false;
    }
    if (allowed) {
      try {
        await platform.install(path);
      } catch (_) {
        if (context.mounted) _showSnack(context, '拉起系统安装界面失败，请重试');
      }
      return;
    }
    if (!context.mounted) return;
    _pendingInstallPath = path;
    final go = await showDialog<bool>(
      context: context,
      barrierDismissible: !forceUpdate,
      builder: (ctx) => PopScope(
        canPop: !forceUpdate,
        child: AlertDialog(
          title: const Text('需要允许安装未知应用'),
          content: const Text(
            '需要允许本应用安装更新。请在接下来的页面打开『允许来自此来源的应用』后返回。'
            '小米手机也可在 设置 → 应用设置 → 应用管理 → 增肌助手 → 安装未知应用 中打开。',
          ),
          actions: [
            if (!forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('去设置'),
            ),
          ],
        ),
      ),
    );
    if (go == true) {
      try {
        await platform.openInstallSettings();
      } catch (_) {
        if (context.mounted) {
          _showSnack(context, '无法打开系统设置，请手动前往设置允许安装未知应用');
        }
      }
    } else if (!forceUpdate) {
      _pendingInstallPath = null;
    }
  }
}

class _DownloadDialog extends StatefulWidget {
  final Updater updater;
  final UpdateInfo update;
  final Directory targetDir;

  const _DownloadDialog({
    required this.updater,
    required this.update,
    required this.targetDir,
  });

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  CancelToken? _token;
  int _received = 0;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startDownload();
  }

  @override
  void dispose() {
    _token?.cancel();
    super.dispose();
  }

  Future<void> _startDownload() async {
    final token = CancelToken();
    setState(() {
      _token = token;
      _error = null;
      _verifying = false;
    });
    try {
      final path = await widget.updater.download(
        widget.update,
        widget.targetDir,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() => _received = received);
        },
        onVerifying: () {
          if (!mounted) return;
          setState(() => _verifying = true);
        },
      );
      if (mounted) {
        Navigator.of(context).pop(path);
      }
    } on UpdateCancelled {
      if (mounted) {
        Navigator.of(context).pop(null);
      }
    } on UpdateError catch (e) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _verifying = false;
          _error = '下载中断，可点击重试继续下载';
        });
      }
    }
  }

  void _cancel() {
    _token?.cancel();
    Navigator.of(context).pop(null);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.update.sizeBytes;
    final ratio = total > 0 ? (_received / total).clamp(0.0, 1.0) : 0.0;
    final pct = (ratio * 100).round();
    final recMb = (_received / 1048576).toStringAsFixed(1);
    final totMb = (total / 1048576).toStringAsFixed(1);

    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text('正在下载 v${widget.update.versionName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              Text(
                _error!,
                style: const TextStyle(color: Color(0xffb42318)),
              ),
            ] else ...[
              LinearProgressIndicator(
                value: _verifying || _received == 0 ? null : ratio,
              ),
              const SizedBox(height: 10),
              Text(
                _verifying
                    ? '正在校验安装包完整性…'
                    : '$pct%  ·  $recMb / $totMb MB',
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _cancel,
            child: const Text('取消'),
          ),
          if (_error != null)
            FilledButton(
              onPressed: _startDownload,
              child: const Text('重试'),
            ),
        ],
      ),
    );
  }
}

class UpdateCard extends StatelessWidget {
  final UpdateController controller;

  const UpdateCard({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final version = controller.info;
        final label = version == null
            ? '当前版本读取中…'
            : '当前版本 ${version.versionName}（${version.versionCode}）';
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(label),
            subtitle: const Text('通过 GitHub Releases 检查新版安装包'),
            trailing: FilledButton(
              onPressed: controller.checking
                  ? null
                  : () => controller.checkManually(ctx),
              child: controller.checking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('检查更新'),
            ),
          ),
        );
      },
    );
  }
}
