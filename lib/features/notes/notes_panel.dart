import 'package:flutter/material.dart';
import '../../app/ink_controls.dart';
import '../../app/ink_icons.dart';
import '../../app/labeled_field.dart';
import '../../app/ui_actions.dart';
import '../../core/typography.dart';
import '../appearance/theme_presets.dart';
import '../recovery/recovery_panel.dart';
import '../workbench/workbench_controller.dart';
import '../workbench/workbench_panel.dart';
import 'ink_markdown_view.dart';
import 'note_models.dart';

class NotesPanel extends StatefulWidget {
  const NotesPanel({
    super.key,
    required this.controller,
    required this.kind,
    this.width = 320,
  });

  final WorkbenchController controller;
  final double width;
  final NoteKind kind;

  @override
  State<NotesPanel> createState() => _NotesPanelState();
}

class _NotesPanelState extends State<NotesPanel> {
  final TextEditingController _search = TextEditingController();
  String? selectedId;
  bool _editingSelected = false;

  WorkbenchController get c => widget.controller;

  @override
  void didUpdateWidget(NotesPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind ||
        oldWidget.controller.work != widget.controller.work) {
      selectedId = null;
      _editingSelected = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openNote(NoteRecord note, {bool? edit}) {
    final isEmpty = note.body.trim().isEmpty && note.summary.trim().isEmpty;
    setState(() {
      selectedId = note.id;
      _editingSelected = edit ?? isEmpty;
    });
  }

  void _goToLeftCodex() {
    if (!c.leftVisible) c.toggleLeft();
    c.setLeftSection(LeftSidebarSection.codex);
  }

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final selected = selectedId == null ? null : c.notes!.find(selectedId!);
    final allKinds = c.rightNotesAllKinds;

    return Container(
      width: widget.width,
      decoration: BoxDecoration(
        color: colors.paper.withValues(alpha: 0.96),
        border: Border(
          left: BorderSide(color: colors.line.withValues(alpha: .78)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CreativePanelTabs(controller: c),
          if (!c.work!.notesComplete && c.work!.isLazy)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '已检查 ${c.work!.notesChecked} / ${c.work!.notesTotal ?? '…'} 份资料',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colors.muted,
                        fontFeatures: inkTabularFigures,
                      ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 26),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontSize: 12),
                    ),
                    onPressed: c.notesLoading ? null : c.loadMoreNotes,
                    child: Text(c.notesLoading ? '正在读取资料…' : '继续加载资料'),
                  ),
                ],
              ),
            ),
          if (c.notesLoadingSlow)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Text(
                '文件读取较慢，云盘可能需要下载，请保持联网或稍后重试',
                style: TextStyle(fontSize: 11.5, color: colors.muted),
              ),
            ),
          if (selected != null && !selected.isDeleted)
            Expanded(
              child: _editingSelected
                  ? _NoteQuickForm(
                      key: ValueKey('edit-${selected.id}'),
                      note: selected,
                      controller: c,
                      onBack: () => setState(() => selectedId = null),
                      onTogglePreview: () =>
                          setState(() => _editingSelected = false),
                      onOpenInMain: () =>
                          uiAction(context, () => c.selectNote(selected.id)),
                    )
                  : _NoteReferencePreview(
                      key: ValueKey('preview-${selected.id}'),
                      note: selected,
                      controller: c,
                      onBack: () => setState(() => selectedId = null),
                      onEdit: () => setState(() => _editingSelected = true),
                      onOpenInMain: () =>
                          uiAction(context, () => c.selectNote(selected.id)),
                    ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: InkSearchField(
                fieldKey: const ValueKey('notes-panel-search'),
                controller: _search,
                hintText: '搜索设定、角色、大纲…',
                onChanged: (_) => setState(() {}),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    InkFilterPill(
                      label: '全部',
                      selected: allKinds,
                      onTap: () => c.setPanel(widget.kind, allKinds: true),
                    ),
                    const SizedBox(width: 6),
                    for (final kind in noteKindDisplayOrder) ...[
                      InkFilterPill(
                        label: kind.label,
                        selected: !allKinds && widget.kind == kind,
                        onTap: () => c.setPanel(kind, allKinds: false),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: colors.line.withValues(alpha: .65)),
            Expanded(child: _noteList(context, colors, allKinds)),
          ],
        ],
      ),
    );
  }

  Widget _noteList(BuildContext context, InkPalette colors, bool allKinds) {
    final query = _search.text.trim().toLowerCase();
    final baseNotes = allKinds ? c.notes!.liveAll : c.notes!.ofKind(widget.kind);
    final notes = query.isEmpty
        ? baseNotes
        : baseNotes
              .where(
                (n) =>
                    n.title.toLowerCase().contains(query) ||
                    n.summary.toLowerCase().contains(query) ||
                    n.body.toLowerCase().contains(query),
              )
              .toList();

    if (notes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              query.isNotEmpty
                  ? '没有找到匹配的设定。'
                  : c.work!.isLazy && !c.work!.notesComplete
                  ? '当前批次没有${allKinds ? '设定' : widget.kind.label}，可继续加载资料。'
                  : '还没有${allKinds ? '设定记录' : widget.kind.label}。\n请在左侧「设定」区新建并编写。',
              style: TextStyle(color: colors.muted, fontSize: 13, height: 1.75),
            ),
            if (query.isEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const ValueKey('right-go-left-codex'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                onPressed: _goToLeftCodex,
                icon: const Icon(InkIcons.codex, size: 13.5),
                label: const Text('前往左侧设定'),
              ),
            ],
          ],
        ),
      );
    }

    final flattened = <(NoteRecord, int)>[];
    if (!allKinds && widget.kind == NoteKind.outline && query.isEmpty) {
      final visited = <String>{};
      void collect(String? parent, int depth) {
        for (final note in notes.where((note) => note.parentId == parent)) {
          if (!visited.add(note.id)) continue;
          flattened.add((note, depth));
          collect(note.id, depth + 1);
        }
      }

      collect(null, 0);
      for (final note in notes.where((note) => !visited.contains(note.id))) {
        flattened.add((note, 0));
      }
    } else {
      flattened.addAll(notes.map((note) => (note, 0)));
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
      itemCount: flattened.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final (note, depth) = flattened[index];
        final isLinkedToCurrent =
            note.chapterId != null && note.chapterId == c.activeChapterId;
        final snippetSource = note.summary.trim().isNotEmpty
            ? note.summary
            : note.body;
        final snippet = stripMarkdownSnippet(snippetSource);
        final isMainActive = c.activeNoteId == note.id;

        return Padding(
          padding: EdgeInsets.only(left: depth.clamp(0, 3) * 12.0),
          child: Material(
            color: isMainActive
                ? colors.selection.withValues(alpha: .55)
                : colors.background.withValues(alpha: .5),
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              hoverColor: colors.selection.withValues(alpha: .42),
              onTap: () => _openNote(note),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isMainActive
                        ? colors.accent.withValues(alpha: .45)
                        : colors.line.withValues(alpha: .65),
                    width: .8,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          note.kind.icon,
                          size: 14,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            note.title.trim().isEmpty
                                ? note.kind.defaultTitle
                                : note.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                              color: colors.ink,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (allKinds)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Text(
                              note.kind.label,
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.muted,
                              ),
                            ),
                          ),
                        Tooltip(
                          message: '在主区打开',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => uiAction(
                              context,
                              () => c.selectNote(note.id),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                InkIcons.expand,
                                size: 13,
                                color: colors.muted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isLinkedToCurrent)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '关联当前章节',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: colors.accent,
                            ),
                          ),
                        ),
                      ),
                    if (snippet.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          snippet,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.muted,
                            height: 1.55,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NoteReferencePreview extends StatelessWidget {
  const _NoteReferencePreview({
    super.key,
    required this.note,
    required this.controller,
    required this.onBack,
    required this.onEdit,
    required this.onOpenInMain,
  });

  final NoteRecord note;
  final WorkbenchController controller;
  final VoidCallback onBack;
  final VoidCallback onEdit;
  final VoidCallback onOpenInMain;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = InkPalette.of(context);
    final current = c.notes!.find(note.id) ?? note;
    final linkedChapter = current.chapterId == null
        ? null
        : c.work?.chapters[current.chapterId!];
    final parentNote = current.parentId == null
        ? null
        : c.notes!.find(current.parentId!);

    final sections = <String>[];
    if (current.kind == NoteKind.character &&
        current.summary.trim().isNotEmpty) {
      sections.add('> ${current.summary.trim().replaceAll('\n', '\n> ')}');
    }
    if (current.body.trim().isNotEmpty) {
      sections.add(current.body);
    }
    final markdown = sections.join('\n\n');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.muted,
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontSize: 12.5),
                    ),
                    onPressed: onBack,
                    icon: const Icon(InkIcons.back, size: 14),
                    label: Text(
                      '返回${current.kind.label}列表',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('right-note-toggle-edit'),
                tooltip: '快速编辑',
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                onPressed: onEdit,
                icon: const Icon(InkIcons.edit, size: 15),
              ),
              IconButton(
                key: const ValueKey('right-note-open-main'),
                tooltip: '在主区打开',
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                onPressed: onOpenInMain,
                icon: const Icon(InkIcons.expand, size: 15),
              ),
              PopupMenuButton<String>(
                tooltip: '更多操作',
                padding: EdgeInsets.zero,
                iconSize: 15,
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(InkIcons.more, size: 15, color: colors.muted),
                onSelected: (action) async {
                  if (action == 'history') {
                    await showHistory(context, c, current.id);
                  } else if (action == 'trash') {
                    await uiAction(context, () async {
                      await c.trashRecord(current.id);
                      onBack();
                    });
                  }
                },
                itemBuilder: (_) => [
                  inkMenuItem(value: 'history', child: const Text('查看历史版本')),
                  inkMenuDivider,
                  inkMenuItem(value: 'trash', child: const Text('移入回收站')),
                ],
              ),
            ],
          ),
        ),
        Divider(height: 1, color: colors.line.withValues(alpha: .7)),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('right-note-preview'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(current.kind.icon, size: 14, color: colors.accent),
                    const SizedBox(width: 6),
                    Text(
                      current.kind.label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colors.accent,
                      ),
                    ),
                    if (parentNote != null) ...[
                      Text(
                        ' · 上级：${parentNote.title}',
                        style: TextStyle(fontSize: 12, color: colors.muted),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  current.title.trim().isEmpty
                      ? current.kind.defaultTitle
                      : current.title,
                  style: TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w500,
                    color: colors.ink,
                    height: 1.35,
                  ),
                ),
                if (linkedChapter != null && !linkedChapter.isDeleted) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(7),
                    onTap: () => uiAction(
                      context,
                      () => c.selectChapter(linkedChapter.id),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.selection.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            InkIcons.chapter,
                            size: 12,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '关联章节：${linkedChapter.title}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                if (markdown.isEmpty)
                  Text(
                    '暂无正文内容，点击上方编辑图标开始填写。',
                    style: TextStyle(fontSize: 13, color: colors.muted),
                  )
                else
                  InkMarkdownView(
                    data: markdown,
                    baseFontSize: 13.5,
                    lineHeight: 1.72,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NoteQuickForm extends StatefulWidget {
  const _NoteQuickForm({
    super.key,
    required this.note,
    required this.controller,
    required this.onBack,
    required this.onTogglePreview,
    required this.onOpenInMain,
  });

  final NoteRecord note;
  final WorkbenchController controller;
  final VoidCallback onBack;
  final VoidCallback onTogglePreview;
  final VoidCallback onOpenInMain;

  @override
  State<_NoteQuickForm> createState() => _NoteQuickFormState();
}

class _NoteQuickFormState extends State<_NoteQuickForm> {
  late final title = TextEditingController(text: widget.note.title);
  late final summary = TextEditingController(text: widget.note.summary);
  late final body = TextEditingController(text: widget.note.body);

  @override
  void didUpdateWidget(_NoteQuickForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final pair in [
      (title, widget.note.title),
      (summary, widget.note.summary),
      (body, widget.note.body),
    ]) {
      if (pair.$1.text != pair.$2) {
        pair.$1.value = TextEditingValue(
          text: pair.$2,
          selection: TextSelection.collapsed(
            offset: pair.$1.selection.extentOffset.clamp(0, pair.$2.length),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    title.dispose();
    summary.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final note = c.notes!.find(widget.note.id)!;
    final colors = InkPalette.of(context);
    final label = note.kind.label;
    final outlines = c.notes!.ofKind(NoteKind.outline);

    bool canBeParent(NoteRecord candidate) {
      String? id = candidate.id;
      final visited = <String>{};
      while (id != null && visited.add(id)) {
        if (id == note.id) return false;
        id = c.notes!.find(id)?.parentId;
      }
      return true;
    }

    final parentOptions = outlines.where(canBeParent).toList();
    final status = c.notes!.failure != null
        ? '保存失败：${c.notes!.failure}'
        : c.notes!.isDirty
        ? '正在保存…'
        : '支持 Markdown · 修改自动保存';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colors.muted,
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(fontSize: 12.5),
                    ),
                    onPressed: widget.onBack,
                    icon: const Icon(InkIcons.back, size: 14),
                    label: Text(
                      '返回$label列表',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('right-note-toggle-preview'),
                tooltip: '预览 Markdown',
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                onPressed: widget.onTogglePreview,
                icon: const Icon(InkIcons.preview, size: 15),
              ),
              IconButton(
                key: const ValueKey('right-note-open-main'),
                tooltip: '在主区打开',
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                onPressed: widget.onOpenInMain,
                icon: const Icon(InkIcons.expand, size: 15),
              ),
              PopupMenuButton<String>(
                tooltip: '更多操作',
                padding: EdgeInsets.zero,
                iconSize: 15,
                style: IconButton.styleFrom(
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(InkIcons.more, size: 15, color: colors.muted),
                onSelected: (action) async {
                  if (action == 'history') {
                    await showHistory(context, c, note.id);
                  } else {
                    await uiAction(context, () async {
                      await c.trashRecord(note.id);
                      if (mounted) widget.onBack();
                    });
                  }
                },
                itemBuilder: (_) => [
                  inkMenuItem(value: 'history', child: const Text('查看历史版本')),
                  inkMenuDivider,
                  inkMenuItem(value: 'trash', child: const Text('移入回收站')),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          child: Text(
            status,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: c.notes!.failure == null
                  ? colors.muted
                  : Theme.of(context).colorScheme.error,
            ),
          ),
        ),
        Divider(height: 1, color: colors.line.withValues(alpha: .7)),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              _field(
                label: note.kind.titleLabel,
                controller: title,
                fieldKey: 'note-title',
                hint: note.kind.titleHint,
                onChanged: (value) =>
                    c.notes!.update(note.copyWith(title: value)),
              ),
              if (note.kind == NoteKind.character)
                _field(
                  label: '角色简介',
                  controller: summary,
                  fieldKey: 'note-summary',
                  hint: '这个人是谁？在故事中是什么身份？',
                  minLines: 2,
                  maxLines: 5,
                  onChanged: (value) =>
                      c.notes!.update(note.copyWith(summary: value)),
                ),
              _field(
                label: note.kind.bodyLabel,
                controller: body,
                fieldKey: 'note-body',
                hint: note.kind.bodyHint,
                minLines: 6,
                maxLines: 14,
                onChanged: (value) =>
                    c.notes!.update(note.copyWith(body: value)),
              ),
              if (note.kind == NoteKind.inspiration) ...[
                LabeledField(
                  label: '关联章节',
                  child: DropdownButtonFormField<String>(
                    icon: const Icon(InkIcons.chevronDown, size: 11),
                    key: ValueKey('chapter-${note.chapterId}'),
                    initialValue: note.chapterId,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(value: null, child: Text('不关联章节')),
                      for (final chapter in c.work!.chapters.values.where(
                        (chapter) =>
                            !chapter.isDeleted || chapter.id == note.chapterId,
                      ))
                        DropdownMenuItem(
                          value: chapter.id,
                          child: Text(
                            '${chapter.title}${chapter.isDeleted ? '（回收站）' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        c.notes!.linkInspiration(note.id, value),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '可将这条灵感关联到某一章，也可以单独保留。',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.muted,
                    height: 1.5,
                  ),
                ),
              ],
              if (note.kind == NoteKind.outline) ...[
                LabeledField(
                  label: '上一级大纲',
                  child: DropdownButtonFormField<String>(
                    icon: const Icon(InkIcons.chevronDown, size: 11),
                    key: ValueKey('parent-${note.parentId}'),
                    initialValue: parentOptions.any((n) => n.id == note.parentId)
                        ? note.parentId
                        : null,
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('无（一级大纲）'),
                      ),
                      for (final parent in parentOptions)
                        DropdownMenuItem(
                          value: parent.id,
                          child: Text(
                            parent.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => uiAction(
                      context,
                      () => c.notes!.moveOutline(note.id, value, note.order),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required String fieldKey,
    required String hint,
    required ValueChanged<String> onChanged,
    int minLines = 1,
    int maxLines = 1,
  }) {
    final colors = InkPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LabeledField(
        label: label,
        child: TextField(
          key: ValueKey(fieldKey),
          controller: controller,
          minLines: minLines,
          maxLines: maxLines,
          style: TextStyle(fontSize: 13.5, height: 1.65, color: colors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              fontSize: 12.5,
              color: colors.muted,
              height: 1.6,
            ),
          ),
          onChanged: onChanged,
        ),
      ),
    );
  }
}
