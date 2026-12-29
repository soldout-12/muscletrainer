import 'about.dart';
import 'ai_chat.dart';
import 'activity.dart';
import 'calendar.dart';
import 'records.dart';
import 'update_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'store.dart';
import 'demo.dart';
import 'library.dart';
import 'catalog.dart';
import 'painter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LibraryStore();
  await store.load();
  runApp(Trainer(store));
}

class Trainer extends StatelessWidget {
  final LibraryStore store;
  final String? font;
  const Trainer(this.store, {super.key, this.font});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: store,
    child: MaterialApp(
      title: '增肌助手',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN')],
      theme: ThemeData(
        fontFamily: font,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: cobalt,
          primary: cobalt,
          surface: Colors.white,
          onSurface: ink,
        ),
        scaffoldBackgroundColor: wash,
        appBarTheme: AppBarTheme(
          backgroundColor: wash,
          foregroundColor: ink,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontFamily: font,
            color: ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(40, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      builder: (ctx, child) {
        final err = ctx.watch<LibraryStore>().error;
        return Column(
          children: [
            if (err != null)
              Material(
                color: const Color(0xffffdfd4),
                child: SafeArea(
                  bottom: false,
                  child: ListTile(
                    title: Text(err),
                    trailing: TextButton(
                      onPressed: store.retry,
                      child: const Text('重试'),
                    ),
                  ),
                ),
              ),
            Expanded(child: child!),
          ],
        );
      },
      home: const Home(),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int index = 0;
  final _updater = UpdateController();
  static const labels = ['训练', '动作', '日历', '统计', '我的'];
  static const icons = [
    Icons.fitness_center_rounded,
    Icons.directions_run_rounded,
    Icons.calendar_month_outlined,
    Icons.bar_chart_rounded,
    Icons.person_outline_rounded,
  ];

  @override
  void initState() {
    super.initState();
    if (supportsInAppUpdate) {
      WidgetsBinding.instance.addObserver(this);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _updater.initAndMaybeSilentCheck(context);
      });
    }
  }

  @override
  void dispose() {
    if (supportsInAppUpdate) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _updater.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _updater.onResumed(context);
    }
  }

  void jump(int i) {
    FocusScope.of(context).unfocus();
    setState(() => index = i);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final pages = <Widget>[
      Training(() => jump(1)),
      const Library(),
      const ActivityCalendar(),
      ActivityStats(active: index == 3),
      ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            '我的',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 26),
          ),
          const SizedBox(height: 22),
          const AiChatEntry(),
          const SizedBox(height: 12),
          SwitchListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            tileColor: Colors.white,
            title: const Text('减少动态效果'),
            subtitle: const Text('卡片保持起始姿势，演示默认暂停'),
            value: store.reduce,
            onChanged: store.setReduce,
          ),
          if (supportsInAppUpdate) ...[
            const SizedBox(height: 12),
            UpdateCard(controller: _updater),
          ],
          const SizedBox(height: 12),
          const AboutEntry(),
          const SizedBox(height: 16),
          Text(
            '我的收藏  ·  ${store.saved.length}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (store.saved.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                '轻点动作卡片上的星标，即可在这里查看。',
                style: TextStyle(color: muted),
              ),
            ),
          for (final e in catalog.where((e) => store.saved.contains(e.id)))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(e.name),
              trailing: Star(e),
              onTap: () => openDemo(context, e),
            ),
          const SizedBox(height: 28),
          Center(
            child: ListenableBuilder(
              listenable: _updater,
              builder: (_, _) {
                final v = _updater.info?.versionName;
                return Text(
                  v == null ? '增肌助手' : '增肌助手  $v',
                  style: const TextStyle(color: muted),
                );
              },
            ),
          ),
        ],
      ),
    ];
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(
          index: index,
          children: [
            for (final (i, page) in pages.indexed)
              TickerMode(enabled: i == index, child: page),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xffe2e8f4))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Semantics(
                      selected: index == i,
                      button: true,
                      child: InkWell(
                        onTap: () => jump(i),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 29,
                              decoration: BoxDecoration(
                                color: i == index
                                    ? const Color(0xffe5edff)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                icons[i],
                                color: i == index ? cobalt : muted,
                                size: 24,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              labels[i],
                              style: TextStyle(
                                fontSize: 12,
                                color: i == index ? cobalt : muted,
                                fontWeight: i == index
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Training extends StatelessWidget {
  final VoidCallback browse;
  const Training(this.browse, {super.key});
  @override
  Widget build(BuildContext context) {
    final now = shanghaiNow();
    final store = context.watch<LibraryStore>();
    const plan = {2: '胸 + 肩 + 三头', 4: '背 + 二头 + 轻量腿', 7: '胸肩手臂补强 + 腹'};
    final next = [2, 4, 7, 9].firstWhere((day) => day > now.weekday);
    final upcoming = next > 7 ? 2 : next;
    return Timeline(
      (time) => ListView(
        cacheExtent: 0,
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 24),
        children: [
          Text(
            '${now.month} 月 ${now.day} 日    ·    星期${"一二三四五六日"[now.weekday - 1]}',
            style: const TextStyle(color: muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 7),
          Text(
            plan[now.weekday] ?? (store.today.isEmpty ? '今天休息' : '自主训练'),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            '下次训练    周${"一二三四五六日"[upcoming - 1]}   ${plan[upcoming]}',
            style: const TextStyle(color: muted),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: browse,
            icon: const Icon(Icons.directions_run),
            label: const Text('浏览动作库'),
          ),
          const SizedBox(height: 27),
          if (store.today.isNotEmpty) ...[
            Text(
              '今日训练 · ${store.today.length} 个动作',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            for (final m in store.today)
              Builder(
                builder: (c) {
                  final e = byId(m);
                  final done = store
                      .records(m)
                      .where((r) => r.date == dayKey())
                      .fold(0, (a, b) => a + b.sets.length);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        leading: SizedBox(
                          width: 56,
                          height: 56,
                          child: Demo(m, time),
                        ),
                        title: Text(
                          e.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          done > 0 ? '已记录 $done 组' : e.prescription,
                          style: TextStyle(color: done > 0 ? mint : muted),
                        ),
                        onTap: () => openDemo(c, e),
                        trailing: TextButton(
                          onPressed: () => openRecord(c, e),
                          child: Text(done > 0 ? '继续' : '记录'),
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 15),
          ],
          const Text(
            '动作示范',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          for (final e in [catalog[0], catalog[3], catalog[5]])
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openDemo(context, e),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 98,
                          height: 88,
                          child: Demo(e.id, time),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${e.primary} · ${e.tool}',
                                style: const TextStyle(color: muted),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: muted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
