import 'dart:async';
import 'package:flutter/material.dart';
import '../../app/ink_controls.dart';
import '../../app/ink_icons.dart';
import '../../app/ui_actions.dart';
import '../../core/typography.dart';
import '../appearance/theme_presets.dart';
import '../notes/note_models.dart';
import '../recovery/recovery_panel.dart';
import '../works/work_models.dart';
import 'workbench_controller.dart';

typedef _DirectoryEntry = ({
  WorkVolume volume,
  ChapterRecord? chapter,
  String? chapterId,
  bool isHeader,
});

class ChapterSidebar extends StatefulWidget {
  const ChapterSidebar({super.key, required this.controller, this.width = 224});
  final WorkbenchController controller;
  final double width;
  @override
  State<ChapterSidebar> createState() => _ChapterSidebarState();
}

class _ChapterSidebarState extends State<ChapterSidebar> {
  final _collapsed = <String>{};
  final _collapsedKinds = <NoteKind>{};
  final _codexSearch = TextEditingController();
  WorkbenchController get c => widget.controller;

  @override
  void dispose() {
    _codexSearch.dispose();
    super.dispose();
  }

  Future<void> _newChapter(String volumeId) async {
    final title = await askText(
      context,
      '新建章节',
      initial: '第${c.liveChapters.length + 1}章',
    );
    if (title != null && mounted) {
      await uiAction(context, () => c.createChapter(title, volumeId: volumeId));
      if (mounted) setState(() => _collapsed.remove(volumeId));
    }
  }

  Future<void> _newVolume() async {
    final title = await askText(
      context,
      '新建卷',
      initial: '第${c.work!.manifest.volumes.length + 1}卷',
    );
    if (title == null || !mounted) return;
    await uiAction(context, () async {
      final volume = await c.work!.createVolume(title);
      if (!mounted) return;
      setState(() {
        _collapsed.addAll(
          c.work!.manifest.volumes
              .where((v) => v.id != volume.id)
              .map((v) => v.id),
        );
        _collapsed.remove(volume.id);
      });
      c.selectVolume(volume.id);
    });
  }

  Future<void> _newNote(NoteKind kind, {String? parentId}) async {
    final title = await askText(
      context,
      '新建${kind.label}',
      initial: kind.defaultTitle,
    );
    if (title == null || !mounted) return;
    await uiAction(context, () async {
      await c.createAndOpenNote(kind, parentId: parentId, title: title);
      if (mounted) setState(() => _collapsedKinds.remove(kind));
    });
  }

  Future<void> _volumeAction(WorkVolume volume, String action) async {
    if (action == 'chapter') {
      await _newChapter(volume.id);
      return;
    }
    if (action == 'rename') {
      final title = await askText(context, '重命名卷', initial: volume.title);
      if (title == null || !mounted) return;
      await uiAction(context, () async {
        await c.work!.renameVolume(volume.id, title);
        c.refresh();
      });
      return;
    }
    if (action == 'delete') {
      final target = c.work!.manifest.volumes.firstWhere(
        (v) => v.id != volume.id,
      );
      final confirm = await confirmAction(
        context,
        '删除“${volume.title}”？',
        '卷内章节将移到“${target.title}”，正文和回收站内容都会保留。',
        action: '删除卷，保留章节',
      );
      if (!confirm || !mounted) return;
      await uiAction(context, () async {
        await c.work!.deleteVolume(volume.id);
        c.refresh();
      });
      return;
    }
    final ids = c.work!.manifest.volumes.map((v) => v.id).toList();
    final index = ids.indexOf(volume.id);
    final target = index + (action == 'up' ? -1 : 1);
    if (target < 0 || target >= ids.length) return;
    ids.insert(target, ids.removeAt(index));
    await uiAction(context, () async {
      await c.work!.reorderVolumes(ids);
      c.refresh();
    });
  }

  Future<void> _moveChapter(ChapterRecord chapter) async {
    final current = c.work!.volumeForChapter(chapter.id);
    final target = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('移动章节到'),
        children: [
          for (final volume in c.work!.manifest.volumes.where(
            (v) => v.id != current,
          ))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, volume.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(InkIcons.folder, size: 16),
                    const SizedBox(width: 10),
                    Expanded(child: Text(volume.title)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (target == null || !mounted) return;
    await uiAction(context, () async {
      await c.work!.moveChapter(chapter.id, target);
      if (mounted) setState(() => _collapsed.remove(target));
      c.selectVolume(target);
    });
  }

  Future<void> _reorder(
    List<_DirectoryEntry> entries,
    int oldIndex,
    int newIndex,
  ) async {
    final chapter = entries[oldIndex].chapter;
    if (chapter == null) return;
    final remaining = [...entries]..removeAt(oldIndex);
    if (newIndex > oldIndex) newIndex--;
    newIndex = newIndex.clamp(1, remaining.length);
    var target = remaining.first.volume.id;
    for (var index = 0; index < newIndex; index++) {
      if (remaining[index].isHeader) target = remaining[index].volume.id;
    }
    final before =
        newIndex < remaining.length && remaining[newIndex].volume.id == target
        ? remaining[newIndex].chapter?.id
        : null;
    await uiAction(context, () async {
      await c.work!.moveChapter(chapter.id, target, beforeChapterId: before);
      if (mounted) setState(() => _collapsed.remove(target));
      c.selectVolume(target);
    });
  }

  Future<void> _handleChapterAction(
    ChapterRecord chapter,
    String action,
  ) async {
    if (action == 'rename') {
      final title = await askText(context, '重命名章节', initial: chapter.title);
      if (title != null && mounted) {
        await uiAction(context, () async {
          await c.work!.renameChapter(chapter.id, title);
          c.refresh();
        });
      }
    } else if (action == 'move') {
      await _moveChapter(chapter);
    } else if (action == 'history') {
      await showHistory(context, c, chapter.id);
    } else if (action == 'trash') {
      await uiAction(context, () => c.trashRecord(chapter.id));
    }
  }

  Future<void> _handleNoteAction(NoteRecord note, String action) async {
    if (action == 'rename') {
      final title = await askText(
        context,
        '重命名${note.kind.label}',
        initial: note.title,
      );
      if (title != null && mounted) {
        c.notes?.update(note.copyWith(title: title));
        await c.notes?.flush();
      }
    } else if (action == 'child') {
      await _newNote(NoteKind.outline, parentId: note.id);
    } else if (action == 'history') {
      await showHistory(context, c, note.id);
    } else if (action == 'trash') {
      await uiAction(context, () => c.trashRecord(note.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final isCodex = c.leftSection == LeftSidebarSection.codex;

    return Container(
      width: widget.width,
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: .94),
        border: Border(
          right: BorderSide(color: colors.line.withValues(alpha: .78)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: InkSegmentedControl<LeftSidebarSection>(
              height: 30,
              fontSize: 12.5,
              animationsEnabled: c.appearance.animationsEnabled,
              selected: c.leftSection,
              onChanged: c.setLeftSection,
              segments: const [
                InkSegment(
                  key: ValueKey('sidebar-tab-chapters'),
                  value: LeftSidebarSection.chapters,
                  label: '正文',
                  icon: InkIcons.book,
                ),
                InkSegment(
                  key: ValueKey('sidebar-tab-codex'),
                  value: LeftSidebarSection.codex,
                  label: '设定',
                  icon: InkIcons.codex,
                ),
              ],
            ),
          ),
          Expanded(
            child: isCodex
                ? _buildCodexBody(context, colors)
                : _buildChaptersBody(context, colors),
          ),
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: colors.line.withValues(alpha: .65)),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Center(
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: colors.muted,
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                onPressed: () => showTrash(context, c),
                icon: const Icon(InkIcons.trash, size: 15),
                label: Text(
                  '回收站',
                  style: TextStyle(color: colors.muted, fontSize: 12.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChaptersBody(BuildContext context, InkPalette colors) {
    final work = c.work!;
    final entries = <_DirectoryEntry>[];
    for (final volume in work.manifest.volumes) {
      entries.add((
        volume: volume,
        chapter: null,
        chapterId: null,
        isHeader: true,
      ));
      if (_collapsed.contains(volume.id)) continue;
      final chapters = c.directoryChapterIds
          .where((id) => work.volumeForChapter(id) == volume.id)
          .toList();
      if (chapters.isEmpty) {
        entries.add((
          volume: volume,
          chapter: null,
          chapterId: null,
          isHeader: false,
        ));
      }
      for (final chapter in chapters) {
        entries.add((
          volume: volume,
          chapter: work.chapters[chapter],
          chapterId: chapter,
          isHeader: false,
        ));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '目录',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
              ),
              IconButton(
                tooltip: '刷新目录',
                style: IconButton.styleFrom(
                  minimumSize: const Size(26, 26),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(InkIcons.sync, size: 14, color: colors.muted),
                onPressed: () => uiAction(context, c.refreshDirectory),
              ),
              PopupMenuButton<String>(
                tooltip: '新建卷或章节',
                onSelected: (action) => action == 'volume'
                    ? _newVolume()
                    : _newChapter(c.activeVolumeId!),
                itemBuilder: (_) => [
                  inkMenuItem(value: 'volume', child: const Text('新建卷')),
                  inkMenuItem(value: 'chapter', child: const Text('新建章节')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(InkIcons.add, size: 13, color: colors.accent),
                      const SizedBox(width: 8),
                      Text(
                        '新建',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w400,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            itemCount: entries.length,
            onReorder: (oldIndex, newIndex) =>
                _reorder(entries, oldIndex, newIndex),
            itemBuilder: (context, index) {
              final entry = entries[index];
              if (entry.isHeader) return _volumeRow(entry.volume);
              if (entry.chapterId != null && entry.chapter == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    unawaited(
                      c.loadVisibleChapters(
                        entries
                            .skip(index)
                            .take(32)
                            .map((e) => e.chapterId)
                            .whereType<String>(),
                      ),
                    );
                  }
                });
                return ListTile(
                  key: ValueKey('pending-${entry.chapterId}'),
                  dense: true,
                  title: const Text(
                    '章节信息待加载',
                    style: TextStyle(fontSize: 13),
                  ),
                  onTap: () => uiAction(
                    context,
                    () => c.selectChapter(entry.chapterId!),
                  ),
                );
              }
              if (entry.chapter == null) {
                return Padding(
                  key: ValueKey('empty-${entry.volume.id}'),
                  padding: const EdgeInsets.only(left: 22, bottom: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: colors.muted,
                        minimumSize: const Size(0, 28),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        textStyle: const TextStyle(fontSize: 12.5),
                      ),
                      onPressed: () => _newChapter(entry.volume.id),
                      icon: const Icon(InkIcons.add, size: 14),
                      label: const Text('新建章节'),
                    ),
                  ),
                );
              }
              return _chapterRow(entry.chapter!, index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCodexBody(BuildContext context, InkPalette colors) {
    final query = _codexSearch.text.trim().toLowerCase();
    final notesController = c.notes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: InkSearchField(
                  fieldKey: const ValueKey('codex-sidebar-search'),
                  controller: _codexSearch,
                  hintText: '搜索设定…',
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 6),
              PopupMenuButton<NoteKind>(
                tooltip: '新建设定',
                onSelected: _newNote,
                itemBuilder: (_) => [
                  for (final kind in noteKindDisplayOrder)
                    inkMenuItem(
                      value: kind,
                      child: Row(
                        children: [
                          Icon(kind.icon, size: 14, color: colors.muted),
                          const SizedBox(width: 8),
                          Text('新建${kind.label}'),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: colors.paper.withValues(alpha: .78),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: colors.line.withValues(alpha: .75),
                    ),
                  ),
                  child: Icon(InkIcons.add, size: 15, color: colors.accent),
                ),
              ),
            ],
          ),
        ),
        if (c.work != null && !c.work!.notesComplete && c.work!.isLazy)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '已载入 ${c.work!.notesChecked}/${c.work!.notesTotal ?? '…'}',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.muted,
                      fontFeatures: inkTabularFigures,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 24),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: const TextStyle(fontSize: 11.5),
                  ),
                  onPressed: c.notesLoading ? null : c.loadMoreNotes,
                  child: Text(c.notesLoading ? '读取中…' : '加载更多'),
                ),
              ],
            ),
          ),
        Expanded(
          child: notesController == null
              ? const SizedBox.shrink()
              : ListView(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  children: [
                    for (final kind in noteKindDisplayOrder)
                      ..._buildCodexGroup(context, colors, kind, query),
                  ],
                ),
        ),
      ],
    );
  }

  List<Widget> _buildCodexGroup(
    BuildContext context,
    InkPalette colors,
    NoteKind kind,
    String query,
  ) {
    final allOfKind = c.notes!.ofKind(kind);
    final filtered = query.isEmpty
        ? allOfKind
        : allOfKind
              .where(
                (n) =>
                    n.title.toLowerCase().contains(query) ||
                    n.summary.toLowerCase().contains(query) ||
                    n.body.toLowerCase().contains(query),
              )
              .toList();
    if (query.isNotEmpty && filtered.isEmpty) return const [];

    final collapsed = query.isEmpty && _collapsedKinds.contains(kind);
    final rows = <(NoteRecord, int)>[];
    if (kind == NoteKind.outline && query.isEmpty) {
      final visited = <String>{};
      void collect(String? parent, int depth) {
        for (final note in filtered.where((n) => n.parentId == parent)) {
          if (!visited.add(note.id)) continue;
          rows.add((note, depth));
          collect(note.id, depth + 1);
        }
      }

      collect(null, 0);
      for (final note in filtered.where((n) => !visited.contains(n.id))) {
        rows.add((note, 0));
      }
    } else {
      rows.addAll(filtered.map((n) => (n, 0)));
    }

    return [
      _CodexGroupHeader(
        kind: kind,
        count: filtered.length,
        collapsed: collapsed,
        animationsEnabled: c.appearance.animationsEnabled,
        onToggle: () => setState(() {
          if (!_collapsedKinds.add(kind)) _collapsedKinds.remove(kind);
        }),
        onAdd: () => _newNote(kind),
      ),
      if (!collapsed) ...[
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(34, 2, 8, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => _newNote(kind),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    '点击 + 添加${kind.label}',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.muted.withValues(alpha: .8),
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          for (final (note, depth) in rows) _codexRow(note, depth),
        const SizedBox(height: 6),
      ],
    ];
  }

  Widget _codexRow(NoteRecord note, int depth) {
    final selected = c.activeNoteId == note.id;
    return _HoverableSidebarRow(
      key: ValueKey('codex-${note.id}'),
      selected: selected,
      height: 33,
      indent: 34.0 + depth.clamp(0, 3) * 14.0,
      leading: Icon(
        note.kind.icon,
        size: 13.5,
        color: selected
            ? InkPalette.of(context).accent
            : InkPalette.of(context).muted.withValues(alpha: .85),
      ),
      title: note.title.trim().isEmpty ? note.kind.defaultTitle : note.title,
      onTap: () => uiAction(context, () => c.selectNote(note.id)),
      menuTooltip: '${note.kind.label}操作',
      menuItems: [
        inkMenuItem(value: 'rename', child: const Text('重命名')),
        if (note.kind == NoteKind.outline)
          inkMenuItem(value: 'child', child: const Text('新建子大纲')),
        inkMenuItem(value: 'history', child: const Text('历史版本')),
        inkMenuDivider,
        inkMenuItem(value: 'trash', child: const Text('移入回收站')),
      ],
      onMenuSelected: (action) => _handleNoteAction(note, action),
    );
  }

  Widget _volumeRow(WorkVolume volume) {
    final colors = InkPalette.of(context);
    final volumes = c.work!.manifest.volumes;
    final index = volumes.indexWhere((v) => v.id == volume.id);
    final count = c.liveChapters
        .where((chapter) => c.work!.volumeForChapter(chapter.id) == volume.id)
        .length;
    return _VolumeRowWidget(
      key: ValueKey('volume-${volume.id}'),
      volume: volume,
      count: count,
      collapsed: _collapsed.contains(volume.id),
      active: c.activeVolumeId == volume.id,
      animationsEnabled: c.appearance.animationsEnabled,
      canMoveUp: index > 0,
      canMoveDown: index < volumes.length - 1,
      canDelete: volumes.length > 1,
      onTap: () {
        setState(() {
          if (!_collapsed.add(volume.id)) _collapsed.remove(volume.id);
        });
        c.selectVolume(volume.id);
      },
      onAction: (action) => _volumeAction(volume, action),
      colors: colors,
    );
  }

  Widget _chapterRow(ChapterRecord chapter, int index) {
    final colors = InkPalette.of(context);
    final selected = chapter.id == c.activeChapterId && !c.editingNoteInMain;
    return _HoverableSidebarRow(
      key: ValueKey('chapter-${chapter.id}'),
      selected: selected,
      height: 34,
      indent: 20,
      leading: Tooltip(
        message: '拖动调整章节位置',
        child: ReorderableDragStartListener(
          index: index,
          child: Icon(
            InkIcons.chapter,
            size: 15,
            color: selected ? colors.accent : colors.muted,
          ),
        ),
      ),
      title: chapter.title,
      onTap: () => uiAction(context, () => c.selectChapter(chapter.id)),
      menuTooltip: '章节操作',
      menuItems: [
        inkMenuItem(value: 'rename', child: const Text('重命名')),
        inkMenuItem(
          value: 'move',
          enabled: c.work!.manifest.volumes.length > 1,
          child: const Text('移动到其他卷'),
        ),
        inkMenuItem(value: 'history', child: const Text('历史版本')),
        inkMenuDivider,
        inkMenuItem(value: 'trash', child: const Text('移入回收站')),
      ],
      onMenuSelected: (action) => _handleChapterAction(chapter, action),
    );
  }
}

class _CodexGroupHeader extends StatefulWidget {
  const _CodexGroupHeader({
    required this.kind,
    required this.count,
    required this.collapsed,
    required this.animationsEnabled,
    required this.onToggle,
    required this.onAdd,
  });

  final NoteKind kind;
  final int count;
  final bool collapsed;
  final bool animationsEnabled;
  final VoidCallback onToggle;
  final VoidCallback onAdd;

  @override
  State<_CodexGroupHeader> createState() => _CodexGroupHeaderState();
}

class _CodexGroupHeaderState extends State<_CodexGroupHeader> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          hoverColor: colors.selection.withValues(alpha: .35),
          onTap: widget.onToggle,
          child: SizedBox(
            height: 30,
            child: Row(
              children: [
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: widget.collapsed ? 0 : .25,
                  duration: widget.animationsEnabled
                      ? const Duration(milliseconds: 120)
                      : Duration.zero,
                  child: Icon(
                    InkIcons.chevronRight,
                    size: 11,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(widget.kind.icon, size: 13.5, color: colors.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.kind.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: colors.ink,
                    ),
                  ),
                ),
                Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.muted,
                    fontFeatures: inkTabularFigures,
                  ),
                ),
                const SizedBox(width: 2),
                AnimatedOpacity(
                  opacity: _hovered ? 1 : .55,
                  duration: const Duration(milliseconds: 120),
                  child: IconButton(
                    tooltip: '新建${widget.kind.label}',
                    onPressed: widget.onAdd,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(24, 24),
                      fixedSize: const Size(24, 24),
                      padding: EdgeInsets.zero,
                    ),
                    icon: Icon(InkIcons.add, size: 13, color: colors.muted),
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

class _VolumeRowWidget extends StatefulWidget {
  const _VolumeRowWidget({
    super.key,
    required this.volume,
    required this.count,
    required this.collapsed,
    required this.active,
    required this.animationsEnabled,
    required this.canMoveUp,
    required this.canMoveDown,
    required this.canDelete,
    required this.onTap,
    required this.onAction,
    required this.colors,
  });

  final WorkVolume volume;
  final int count;
  final bool collapsed;
  final bool active;
  final bool animationsEnabled;
  final bool canMoveUp;
  final bool canMoveDown;
  final bool canDelete;
  final VoidCallback onTap;
  final ValueChanged<String> onAction;
  final InkPalette colors;

  @override
  State<_VolumeRowWidget> createState() => _VolumeRowWidgetState();
}

class _VolumeRowWidgetState extends State<_VolumeRowWidget> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          hoverColor: colors.selection.withValues(alpha: .35),
          onTap: widget.onTap,
          child: SizedBox(
            height: 34,
            child: Row(
              children: [
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: widget.collapsed ? 0 : .25,
                  duration: widget.animationsEnabled
                      ? const Duration(milliseconds: 120)
                      : Duration.zero,
                  child: Icon(
                    InkIcons.chevronRight,
                    size: 11,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.volume.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: widget.active ? colors.accent : colors.ink,
                    ),
                  ),
                ),
                Text(
                  '${widget.count} 章',
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.muted,
                    fontFeatures: inkTabularFigures,
                  ),
                ),
                AnimatedOpacity(
                  opacity: _hovered || widget.active ? 1 : .35,
                  duration: const Duration(milliseconds: 120),
                  child: PopupMenuButton<String>(
                    tooltip: '卷操作',
                    icon: Icon(InkIcons.more, size: 15, color: colors.muted),
                    padding: EdgeInsets.zero,
                    iconSize: 15,
                    itemBuilder: (_) => [
                      inkMenuItem(value: 'chapter', child: const Text('新建章节')),
                      inkMenuItem(value: 'rename', child: const Text('重命名卷')),
                      inkMenuItem(
                        value: 'up',
                        enabled: widget.canMoveUp,
                        child: const Text('上移一卷'),
                      ),
                      inkMenuItem(
                        value: 'down',
                        enabled: widget.canMoveDown,
                        child: const Text('下移一卷'),
                      ),
                      inkMenuDivider,
                      inkMenuItem(
                        value: 'delete',
                        enabled: widget.canDelete,
                        child: const Text('删除卷，保留章节'),
                      ),
                    ],
                    onSelected: widget.onAction,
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

class _HoverableSidebarRow extends StatefulWidget {
  const _HoverableSidebarRow({
    super.key,
    required this.selected,
    required this.height,
    required this.indent,
    required this.leading,
    required this.title,
    required this.onTap,
    required this.menuTooltip,
    required this.menuItems,
    required this.onMenuSelected,
  });

  final bool selected;
  final double height;
  final double indent;
  final Widget leading;
  final String title;
  final VoidCallback onTap;
  final String menuTooltip;
  final List<PopupMenuEntry<String>> menuItems;
  final ValueChanged<String> onMenuSelected;

  @override
  State<_HoverableSidebarRow> createState() => _HoverableSidebarRowState();
}

class _HoverableSidebarRowState extends State<_HoverableSidebarRow> {
  bool _hovered = false;

  Future<void> _showContextMenu(Offset globalPosition) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        globalPosition & const Size(1, 1),
        Offset.zero & overlay.size,
      ),
      items: widget.menuItems,
    );
    if (action != null && mounted) widget.onMenuSelected(action);
  }

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onSecondaryTapDown: (details) =>
              _showContextMenu(details.globalPosition),
          child: Material(
            color: widget.selected ? colors.selection : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              hoverColor: colors.selection.withValues(alpha: .42),
              onTap: widget.onTap,
              child: SizedBox(
                height: widget.height,
                child: Row(
                  children: [
                    SizedBox(width: widget.indent),
                    widget.leading,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Tooltip(
                        message: widget.title,
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: widget.selected
                                ? FontWeight.w500
                                : FontWeight.w400,
                            color: colors.ink,
                          ),
                        ),
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: _hovered || widget.selected ? 1 : .28,
                      duration: const Duration(milliseconds: 120),
                      child: PopupMenuButton<String>(
                        tooltip: widget.menuTooltip,
                        iconSize: 15,
                        padding: EdgeInsets.zero,
                        icon: Icon(InkIcons.more, color: colors.muted),
                        itemBuilder: (_) => widget.menuItems,
                        onSelected: widget.onMenuSelected,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
