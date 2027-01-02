import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'catalog.dart';
import 'motion.dart';
import 'store.dart';
import 'painter.dart';
import 'demo.dart';
import 'records.dart';
import 'daily_number.dart';

class DailyTraining extends StatelessWidget {
  final String id;
  const DailyTraining(this.id, {super.key});
  Future<void> pick(BuildContext context, LibraryStore store) async {
    final result = await Navigator.push<Set<Move>>(
      context,
      MaterialPageRoute(builder: (_) => _Picker(store.movesOn(id))),
    );
    if (result != null && result.isNotEmpty) await store.addMoves(id, result);
  }

  Future<void> remove(
    BuildContext context,
    LibraryStore store,
    Exercise e,
    bool hasSets,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('移除${e.name}？'),
        content: Text(
          hasSets ? '将清除当天这项备注，并从日历和统计中隐藏已有组数。重新添加动作可恢复组数。' : '将同时删除这项动作的当天备注。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('确认移除'),
          ),
        ],
      ),
    );
    if (ok == true) await store.removeMove(id, e.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<LibraryStore>();
    final trained = store.training(id);
    final log = store.day(id);
    final moves = store.movesOn(id).toList();
    final sets = store.activeLogs.where((l) => l.date == id);
    return ListView(
      padding: const EdgeInsets.all(14),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        SegmentedButton<bool>(
          expandedInsets: EdgeInsets.zero,
          segments: const [
            ButtonSegment(
              value: false,
              label: Text('未训练', key: ValueKey('rest-day')),
            ),
            ButtonSegment(
              value: true,
              label: Text('训练', key: ValueKey('active-day')),
            ),
          ],
          selected: {trained},
          onSelectionChanged: (v) {
            FocusScope.of(context).unfocus();
            store.setTraining(id, v.single);
          },
        ),
        if (!trained) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.edit_note_rounded, color: cobalt),
                    SizedBox(width: 6),
                    Text(
                      '未训练备注',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: ValueKey('rest-note-$id'),
                  initialValue: log.restNote,
                  minLines: 3,
                  maxLines: null,
                  onChanged: (value) => store.setRestNote(id, value),
                  decoration: InputDecoration(
                    hintText: '选填，如休息、加班、出差',
                    filled: true,
                    fillColor: wash,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '自动保存，月历最多显示两行',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
              ],
            ),
          ),
          if (log.notes.isNotEmpty || store.history.any((l) => l.date == id))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                '已保留当天记录，切回训练即可恢复',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ),
        ] else ...[
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${moves.length} 个动作',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => pick(context, store),
                icon: const Icon(Icons.add),
                label: const Text('从动作库添加'),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              '动作与备注自动保存',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
          const SizedBox(height: 12),
          DailyNumber(id, 'minutes', '训练总时长', '分钟'),
          for (final m in moves)
            Builder(
              key: ValueKey(m),
              builder: (ctx) {
                final e = byId(m);
                final rows = sets.where((l) => l.move == m);
                return Container(
                  margin: const EdgeInsets.only(top: 10),
                  padding: const EdgeInsets.fromLTRB(15, 9, 12, 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              e.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '查看演示',
                            onPressed: () => openDemo(context, e),
                            icon: const Icon(
                              Icons.play_circle_outline,
                              color: cobalt,
                            ),
                          ),
                          IconButton(
                            tooltip: '移除${e.name}',
                            onPressed: () =>
                                remove(context, store, e, rows.isNotEmpty),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Text(
                            '简称 · ${e.shortName}',
                            style: const TextStyle(color: muted, fontSize: 13),
                          ),
                          for (final r in e.regions) RegionTag(r),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.add_chart_rounded, size: 18),
                          label: Text(m.timed ? '记录组数与秒数' : '记录重量与次数'),
                          onPressed: () => openRecord(context, e, date: id),
                        ),
                      ),
                      for (final row in rows)
                        Padding(
                          padding: const EdgeInsets.only(top: 9),
                          child: Text(
                            row.sets
                                .map(
                                  (s) =>
                                      s.describe(m) +
                                      (s.rir == null ? '' : ' · 余力 ${s.rir}'),
                                )
                                .join('，'),
                          ),
                        ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: ValueKey('note-${m.name}'),
                        initialValue: log.notes[m] ?? '',
                        maxLines: null,
                        minLines: 2,
                        onChanged: (s) => store.note(id, m, s),
                        decoration: InputDecoration(
                          labelText: '备注',
                          alignLabelWithHint: true,
                          hintText: '组数、次数、重量或训练感受',
                          filled: true,
                          fillColor: wash,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ],
    );
  }
}

class _Picker extends StatefulWidget {
  final Set<Move> existing;
  const _Picker(this.existing);
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final filters = Filters();
  final picked = <Move>{};
  @override
  Widget build(BuildContext context) {
    final items = filters.apply({}).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('选择动作')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                  child: TextField(
                    key: const ValueKey('pick-search'),
                    onChanged: (q) => setState(() => filters.term = q.trim()),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      prefixIcon: const Icon(Icons.search),
                      hintText: '搜索动作、简称或拼音',
                      border: OutlineInputBorder(
                        borderSide: BorderSide.none,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final r in parts)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            selected: filters.region == r,
                            showCheckmark: false,
                            label: Text(r),
                            selectedColor:
                                regionColors[r]?.$2 ?? const Color(0xffdbe7ff),
                            onSelected: (v) =>
                                setState(() => filters.region = v ? r : '全部'),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? const Center(child: Text('没有匹配的动作'))
                      : Timeline(
                          (time) => ListView.builder(
                            cacheExtent: 0,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            itemCount: items.length,
                            itemBuilder: (ctx, i) {
                              final e = items[i], m = e.id;
                              final disabled = widget.existing.contains(m);
                              final selected = picked.contains(m);
                              return Material(
                                color: selected
                                    ? const Color(0xffeff4ff)
                                    : Colors.white,
                                child: ListTile(
                                  key: ValueKey('pick-${m.name}'),
                                  enabled: !disabled,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  leading: SizedBox(
                                    width: 58,
                                    height: 52,
                                    child: Demo(m, time),
                                  ),
                                  title: Text(
                                    e.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  subtitle: Wrap(
                                    spacing: 5,
                                    runSpacing: 3,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '简称 ${e.shortName}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                      for (final r in e.regions) RegionTag(r),
                                      if (e.warning.isNotEmpty)
                                        const Text(
                                          '谨慎',
                                          style: TextStyle(
                                            color: Color(0xffb43b20),
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                  trailing: disabled
                                      ? const Text('已添加')
                                      : Icon(
                                          selected
                                              ? Icons.check_circle
                                              : Icons.circle_outlined,
                                          color: selected ? cobalt : muted,
                                        ),
                                  onTap: disabled
                                      ? null
                                      : () => setState(() {
                                          if (!picked.remove(m)) picked.add(m);
                                        }),
                                ),
                              );
                            },
                          ),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () => Navigator.pop(context, picked),
                      child: Text('添加所选动作（${picked.length}）'),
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
