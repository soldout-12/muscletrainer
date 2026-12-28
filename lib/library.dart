import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'catalog.dart';
import 'demo.dart';
import 'painter.dart';
import 'store.dart';

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  var f = Filters();
  final search = TextEditingController(),
      grid = ScrollController(),
      rail = ScrollController(),
      tools = ScrollController();
  @override
  void dispose() {
    search.dispose();
    grid.dispose();
    rail.dispose();
    tools.dispose();
    super.dispose();
  }

  void change(VoidCallback edit) {
    if (grid.hasClients) grid.jumpTo(0);
    setState(edit);
  }

  void clear() {
    search.clear();
    if (rail.hasClients) rail.jumpTo(0);
    if (tools.hasClients) tools.jumpTo(0);
    change(() => f = Filters());
  }

  Widget choices(
    List<String> items,
    String selected,
    ValueChanged<String> onSelect, {
    ScrollController? controller,
  }) => SizedBox(
    height: 46,
    child: ListView.separated(
      controller: controller,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      itemCount: items.length,
      separatorBuilder: (_, i) => const SizedBox(width: 7),
      itemBuilder: (_, i) {
        final on = selected == items[i];
        return Semantics(
          selected: on,
          button: true,
          child: Material(
            color: on ? cobalt : wash,
            borderRadius: BorderRadius.circular(11),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onSelect(items[i]),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  items[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                    color: on ? Colors.white : ink,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
  Future<void> filter() async {
    FocusScope.of(context).unfocus();
    var level = f.level, stars = f.favorites, fit = f.suitable, safe = f.safe;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      '筛选动作',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => update(() {
                        level = '全部';
                        stars = fit = safe = false;
                      }),
                      child: const Text('重置'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('难度', style: TextStyle(fontWeight: FontWeight.bold)),
                choices(
                  ['全部', '入门', '进阶'],
                  level,
                  (v) => update(() => level = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('只看收藏'),
                  value: stars,
                  onChanged: (v) => update(() => stars = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('只看「适合你」'),
                  value: fit,
                  onChanged: (v) => update(() => fit = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('隐藏「谨慎」动作'),
                  value: safe,
                  onChanged: (v) => update(() => safe = v),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('应用筛选'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && ok == true) {
      change(() {
        f.level = level;
        f.favorites = stars;
        f.suitable = fit;
        f.safe = safe;
      });
    }
  }

  Widget get side => SizedBox(
    width: 74,
    child: ListView.builder(
      controller: rail,
      itemCount: parts.length,
      itemBuilder: (ctx, i) {
        final selected = parts[i] == f.region;
        return Semantics(
          selected: selected,
          button: true,
          child: Material(
            color: selected ? const Color(0xffe4edff) : Colors.transparent,
            child: InkWell(
              onTap: () => change(() {
                f.region = parts[i];
                f.arm = '全部';
              }),
              child: SizedBox(
                height: 75,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (selected)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          height: 32,
                          width: 4,
                          decoration: BoxDecoration(
                            color: cobalt,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CustomPaint(
                          size: const Size.square(34),
                          painter: RegionIcon(parts[i], selected),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          parts[i],
                          style: TextStyle(
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w500,
                            fontSize: 13,
                            color: selected ? cobalt : muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
  @override
  Widget build(BuildContext context) {
    final saved = context.watch<LibraryStore>().saved;
    final results = f.apply(saved).toList();
    final larger = (MediaQuery.textScalerOf(context).scale(14) - 14).clamp(
      0,
      20,
    );
    return Column(
      children: [
        ColoredBox(
          color: Colors.white,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 3),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: search,
                        onChanged: (s) => change(() => f.term = s),
                        textInputAction: TextInputAction.search,
                        style: const TextStyle(fontSize: 14),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: wash,
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: muted,
                            size: 21,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 38,
                          ),
                          suffixIcon: f.term.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: '清空搜索',
                                  icon: const Icon(
                                    Icons.cancel_outlined,
                                    size: 19,
                                  ),
                                  onPressed: () {
                                    search.clear();
                                    change(() => f.term = '');
                                  },
                                ),
                          hintText: '搜索动作，如：卧推 / huachuan / row',
                          hintStyle: TextStyle(
                            color: muted,
                            fontSize: MediaQuery.sizeOf(context).width < 380
                                ? 12
                                : 13,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderSide: BorderSide.none,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      tooltip: '筛选',
                      onPressed: filter,
                      style: IconButton.styleFrom(
                        backgroundColor: f.advanced ? cobalt : wash,
                        foregroundColor: f.advanced ? Colors.white : ink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded),
                    ),
                  ],
                ),
              ),
              choices(
                gear,
                f.equipment,
                (s) => change(() => f.equipment = s),
                controller: tools,
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xffe2e8f4)),
        Expanded(
          child: Row(
            children: [
              side,
              Expanded(
                child: Column(
                  children: [
                    if (f.region == '手臂')
                      choices(
                        ['全部', '二头', '三头', '前臂'],
                        f.arm,
                        (s) => change(() => f.arm = s),
                      ),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.search_off_rounded,
                                      size: 46,
                                      color: muted,
                                    ),
                                    const SizedBox(height: 12),
                                    const Text('没有符合条件的动作'),
                                    TextButton(
                                      onPressed: clear,
                                      child: const Text('清除筛选'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : Timeline(
                              (time) => GridView.builder(
                                controller: grid,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                // With no cache area or keep-alives, the sliver detaches listeners
                                // immediately when a row leaves the viewport.
                                cacheExtent: 0,
                                addAutomaticKeepAlives: false,
                                padding: const EdgeInsets.fromLTRB(
                                  5,
                                  10,
                                  10,
                                  14,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount:
                                          ((MediaQuery.sizeOf(context).width -
                                                      80) /
                                                  185)
                                              .floor()
                                              .clamp(2, 6),
                                      mainAxisSpacing: 9,
                                      crossAxisSpacing: 9,
                                      mainAxisExtent:
                                          (MediaQuery.sizeOf(context).width *
                                                      .28 +
                                                  91)
                                              .clamp(187, 218) +
                                          larger * 4,
                                    ),
                                itemCount: results.length,
                                itemBuilder: (ctx, i) {
                                  final ex = results[i];
                                  return Material(
                                    key: ValueKey(ex.id),
                                    clipBehavior: Clip.antiAlias,
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      onTap: () => openDemo(context, ex),
                                      child: Stack(
                                        children: [
                                          Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              10,
                                              9,
                                              8,
                                              10,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                          top: 6,
                                                          bottom: 3,
                                                        ),
                                                    child: Demo(ex.id, time),
                                                  ),
                                                ),
                                                Text(
                                                  ex.name,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 14.5,
                                                    fontWeight: FontWeight.w700,
                                                    height: 1.35,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${ex.primary} · ${ex.tool}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: muted,
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                SizedBox(
                                                  height: 19 + larger * 1.2,
                                                  child: Tags(ex),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Positioned(
                                            top: -3,
                                            right: -3,
                                            child: SizedBox.square(
                                              dimension: 42,
                                              child: Star(ex),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
