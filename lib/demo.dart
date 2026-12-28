import 'records.dart';
import 'atlas.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'catalog.dart';
import 'motion.dart';
import 'painter.dart';
import 'store.dart';

// A grid or a training list has a single 30 Hz timeline. TickerMode also
// silences routes hidden by the navigator and tabs kept in the stack.
class Timeline extends StatefulWidget {
  final Widget Function(ValueListenable<double>) builder;
  final bool active;
  const Timeline(this.builder, {super.key, this.active = true});
  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker ticker;
  final time = ValueNotifier(0.0);
  Duration? last;
  bool foreground = true, enabled = false, reduce = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = createTicker((elapsed) {
      if (last == null) {
        last = elapsed;
        return;
      }
      final micros = (elapsed - last!).inMicroseconds;
      if (micros < 33333) return;
      last = elapsed;
      time.value += micros.clamp(0, 100000) / 1000000;
    });
  }

  void sync() {
    if (foreground && widget.active && enabled && !reduce) {
      if (!ticker.isActive) ticker.start();
    } else {
      ticker.stop();
      last = null;
      if (reduce) time.value = 0;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    enabled = TickerMode.of(context);
    reduce = context.watch<LibraryStore>().reduce;
    sync();
  }

  @override
  void didUpdateWidget(Timeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ticker.dispose();
    time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(time);
}

class Demo extends StatelessWidget {
  final Move move;
  final ValueListenable<double> time;
  const Demo(this.move, this.time, {super.key});
  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: Figure(move, time, small: true));
}

class Star extends StatelessWidget {
  final Exercise ex;
  const Star(this.ex, {super.key});
  @override
  Widget build(BuildContext context) {
    final saved = context.select<LibraryStore, bool>(
      (s) => s.saved.contains(ex.id),
    );
    return IconButton(
      tooltip: saved ? '取消收藏' : '收藏',
      onPressed: () => context.read<LibraryStore>().toggle(ex.id),
      icon: Icon(
        saved ? Icons.star_rounded : Icons.star_border_rounded,
        color: saved ? const Color(0xffef9a12) : const Color(0xff8192ac),
        size: 22,
      ),
    );
  }
}

class Tags extends StatelessWidget {
  final Exercise ex;
  const Tags(this.ex, {super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    children: [
      for (final t in ex.tags.take(2))
        _tag(t, switch (t) {
          '谨慎' => const Color(0xffbb3c25),
          '单侧' => cobalt,
          '核心' => const Color(0xff7945b9),
          _ => mint,
        }),
    ],
  );
  Widget _tag(String t, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: color.withAlpha(24),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      t,
      style: TextStyle(
        fontSize: 11,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    ),
  );
}

void openDemo(BuildContext context, Exercise ex) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => Preview(ex)));
}

class Preview extends StatefulWidget {
  final Exercise ex;
  const Preview(this.ex, {super.key});
  @override
  State<Preview> createState() => _PreviewState();
}

class _PreviewState extends State<Preview>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController player;
  Move get data => widget.ex.id;
  bool alt = false;
  double speed = 1;
  bool playing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    player = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: data.durationMs),
    );
    playing = !context.read<LibraryStore>().reduce;
    if (playing) player.repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      player.stop();
    } else if (playing) {
      player.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    player.dispose();
    super.dispose();
  }

  void toggle() {
    setState(() {
      playing = !playing;
      if (playing) {
        player.repeat();
      } else {
        player.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.ex;
    final store = context.watch<LibraryStore>();
    final queued = store.today.contains(ex.id);
    Widget section(String title, List<Widget> body) => Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          ...body,
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(ex.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [Star(ex)],
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(40, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () async {
                      if (queued) {
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: const Text('从今日训练移除？'),
                            content: const Text('已保存的训练记录会保留。'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: const Text('取消'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('移除'),
                              ),
                            ],
                          ),
                        );
                        if (yes != true) return;
                      }
                      final ok = await store.schedule(ex.id, remove: queued);
                      if (ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(queued ? '已从今日训练移除' : '已加入今日训练'),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      }
                    },
                    child: Text(queued ? '已加入 · 移除' : '加入今日训练'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => openRecord(context, ex),
                    child: const Text('开始记录'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 30),
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * .31,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (TickerMode.of(context))
                          RepaintBoundary(
                            child: Figure(ex.id, player, alt: alt),
                          ),
                        if (ex.id.twoViews)
                          Positioned(
                            right: 5,
                            top: 5,
                            child: IconButton.filledTonal(
                              style: IconButton.styleFrom(
                                backgroundColor: wash.withAlpha(232),
                                foregroundColor: cobalt,
                              ),
                              tooltip: '切换视角',
                              onPressed: () => setState(() => alt = !alt),
                              icon: Icon(
                                alt
                                    ? Icons.view_in_ar_rounded
                                    : Icons.threesixty_rounded,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  AnimatedBuilder(
                    animation: player,
                    builder: (_, child) => Text(
                      data.phase(player.value),
                      style: const TextStyle(
                        color: cobalt,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: playing ? '暂停' : '播放',
                        onPressed: toggle,
                        icon: Icon(
                          playing
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_fill,
                          size: 32,
                          color: cobalt,
                        ),
                      ),
                      Expanded(
                        child: AnimatedBuilder(
                          animation: player,
                          builder: (_, child) => Slider(
                            value: player.value,
                            onChanged: (v) {
                              if (playing) toggle();
                              player.value = v;
                            },
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            speed = speed == 1
                                ? 1.5
                                : speed == 1.5
                                ? 0.5
                                : 1;
                            player.duration = Duration(
                              milliseconds: (data.durationMs / speed).round(),
                            );
                            if (playing) player.repeat();
                          });
                        },
                        child: Text('${speed == 1 ? "1" : speed}×'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            section(ex.name, [
              Text(ex.english, style: const TextStyle(color: muted)),
              const SizedBox(height: 8),
              Tags(ex),
              const SizedBox(height: 10),
              Text(
                '主练  ${ex.primary}     ·     ${ex.tool}     ·     ${ex.level}\n辅助  ${ex.secondary}',
                style: const TextStyle(height: 1.8),
              ),
              if (ex.warning.isNotEmpty)
                Text(
                  ex.warning,
                  style: const TextStyle(
                    color: Color(0xffb14230),
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ]),
            if (ex.tip.isNotEmpty) section('脊柱侧弯提示', [Text(ex.tip)]),
            section('增肌建议', [
              Text(
                '${ex.prescription}  ·  组间休息 ${ex.rest} 秒',
                style: const TextStyle(
                  color: cobalt,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                ex.id.timed
                    ? '在稳定支撑范围内完成，动作变形时结束。'
                    : '每组结束时，保留还能标准完成 1–3 次的余力。',
              ),
            ]),
            section('动作要点', [
              for (final (i, s) in ex.steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '0${i + 1}   ',
                        style: const TextStyle(
                          color: cobalt,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(child: Text(s)),
                    ],
                  ),
                ),
            ]),
            section('常见错误', [
              for (final s in ex.errors)
                Text('·  $s', style: const TextStyle(height: 1.9)),
            ]),
            section('替代动作', [
              Timeline(
                (time) => SizedBox(
                  height: 148,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    cacheExtent: 0,
                    itemCount: ex.alternatives.length,
                    separatorBuilder: (_, i) => const SizedBox(width: 8),
                    itemBuilder: (c, i) {
                      final id = ex.alternatives[i];
                      return SizedBox(
                        width: 135,
                        child: Material(
                          color: wash,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => openDemo(context, byId(id)),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                children: [
                                  Expanded(child: Demo(id, time)),
                                  const SizedBox(height: 5),
                                  Text(
                                    byId(id).name,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ]),
            section('我的记录', [Records(ex)]),
          ],
        ),
      ),
    );
  }
}
