import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'painter.dart';
import 'updater.dart';

const _site = 'https://techatlas.top/';
const _repo = 'https://github.com/soldout-12/muscletrainer';
const _channel = MethodChannel('com.hiroshi.muscletrainer/about');
const _credit = '© 2026 TA 版权所有';

Future<void> _open(BuildContext context, String url) async {
  try {
    if (await _channel.invokeMethod<bool>('open', url) == true) return;
  } on PlatformException {
    // Offer a copyable URL if the device cannot open a web link.
  } on MissingPluginException {
    // The same fallback works on unsupported platforms.
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('无法打开链接'),
      content: SelectableText(url),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('关闭'),
        ),
        FilledButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: const Text('复制链接'),
        ),
      ],
    ),
  );
}

class AboutEntry extends StatelessWidget {
  const AboutEntry({super.key});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: const Icon(Icons.info_outline_rounded, color: cobalt),
      title: const Text('关于增肌助手'),
      subtitle: const Text('开发者 TA · 版权与许可'),
      trailing: const Icon(Icons.chevron_right_rounded, color: muted),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const AboutTrainer()),
      ),
    ),
  );
}

class AboutTrainer extends StatefulWidget {
  const AboutTrainer({super.key});
  @override
  State<AboutTrainer> createState() => _AboutTrainerState();
}

class _AboutTrainerState extends State<AboutTrainer> {
  late final _version = readVersion();

  Future<String?> readVersion() async {
    if (Platform.isAndroid) {
      return (await UpdatePlatform().getInfo()).versionName;
    }
    return (await _channel.invokeMethod<String>('version'))?.split('+').first;
  }

  Widget _link(Widget icon, String title, String subtitle, String url) =>
      ListTile(
        leading: SizedBox.square(dimension: 34, child: Center(child: icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        trailing: const Icon(Icons.open_in_new_rounded, size: 19, color: muted),
        onTap: () => _open(context, url),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('关于增肌助手')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: FutureBuilder<String?>(
            future: _version,
            builder: (context, snapshot) {
              final version = snapshot.data;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Tooltip(
                          message: '访问 TechAtlas 个人网站',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _open(context, _site),
                            child: Image.asset(
                              'assets/brand/techatlas.png',
                              semanticLabel: 'TechAtlas',
                              width: 152,
                              height: 152,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          version == null ? '开发者 TA' : '开发者 TA   ·   v$version',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '创建于 2026 年 12 月 28 日',
                          style: TextStyle(color: muted),
                        ),
                        const SizedBox(height: 20),
                        const Divider(
                          height: 1,
                          indent: 18,
                          endIndent: 18,
                          color: wash,
                        ),
                        _link(
                          const Icon(
                            Icons.language_rounded,
                            color: cobalt,
                            size: 25,
                          ),
                          '个人网站',
                          'techatlas.top',
                          _site,
                        ),
                        _link(
                          Image.asset('assets/brand/github.png', width: 34),
                          'GitHub 项目',
                          'soldout-12/muscletrainer',
                          _repo,
                        ),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 18, 18, 10),
                          child: Text(
                            '版权声明',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.fromLTRB(18, 0, 18, 16),
                          child: Text(
                            '增肌助手由 TA 设计与开发。TA 保留对本软件原创代码、界面设计及文档的权利。除法律允许或另有授权外，未经许可，请勿复制、修改、分发或用于商业用途。\n\n第三方组件、素材及商标的权利归各自权利人所有，适用各自的许可条款。',
                            style: TextStyle(
                              height: 1.6,
                              color: Color(0xff465874),
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          indent: 18,
                          endIndent: 18,
                          color: wash,
                        ),
                        ListTile(
                          title: const Text('开源许可'),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: muted,
                          ),
                          onTap: () => showLicensePage(
                            context: context,
                            applicationName: '增肌助手',
                            applicationVersion: version ?? '',
                            applicationLegalese: _credit,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Center(
                    child: Text(
                      _credit,
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
