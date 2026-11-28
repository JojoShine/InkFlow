import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/ink_controls.dart';
import '../../app/ink_icons.dart';
import '../../app/ui_actions.dart';
import '../../core/typography.dart';
import '../appearance/theme_presets.dart';
import '../editor/word_count.dart';
import '../recovery/recovery_panel.dart';
import '../workbench/workbench_controller.dart';
import 'ink_markdown_view.dart';
import 'note_models.dart';

class NoteDocumentView extends StatefulWidget {
  const NoteDocumentView({
    super.key,
    required this.controller,
    required this.note,
  });

  final WorkbenchController controller;
  final NoteRecord note;

  @override
  State<NoteDocumentView> createState() => _NoteDocumentViewState();
}

class _NoteDocumentViewState extends State<NoteDocumentView> {
  late final TextEditingController _title;
  late final TextEditingController _summary;
  late final TextEditingController _body;
  final FocusNode _bodyFocus = FocusNode();

  WorkbenchController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.note.title);
    _summary = TextEditingController(text: widget.note.summary);
    _body = TextEditingController(text: widget.note.body);
  }

  @override
  void didUpdateWidget(NoteDocumentView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final note = c.notes?.find(widget.note.id) ?? widget.note;
    if (oldWidget.note.id != widget.note.id) {
      _title.text = note.title;
      _summary.text = note.summary;
      _body.text = note.body;
      return;
    }
    for (final (ctrl, latest) in [
      (_title, note.title),
      (_summary, note.summary),
      (_body, note.body),
    ]) {
      if (ctrl.text != latest) {
        ctrl.value = TextEditingValue(
          text: latest,
          selection: TextSelection.collapsed(
            offset: ctrl.selection.extentOffset.clamp(0, latest.length),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _body.dispose();
    _bodyFocus.dispose();
    super.dispose();
  }

  void _updateNote(NoteRecord updated) {
    c.notes?.update(updated);
  }

  void _applyMarkdownWrap(
    NoteRecord note,
    String prefix,
    String suffix,
    String placeholder,
  ) {
    final text = _body.text;
    final sel = _body.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(0, text.length) : text.length;
    final selected = text.substring(start, end);
    final inner = selected.isEmpty ? placeholder : selected;
    final inserted = '$prefix$inner$suffix';
    final nextText = text.replaceRange(start, end, inserted);
    final nextSelection = selected.isEmpty
        ? TextSelection(
            baseOffset: start + prefix.length,
            extentOffset: start + prefix.length + placeholder.length,
          )
        : TextSelection.collapsed(offset: start + inserted.length);
    _body.value = TextEditingValue(text: nextText, selection: nextSelection);
    _updateNote(note.copyWith(body: nextText));
    _bodyFocus.requestFocus();
  }

  void _applyLinePrefix(NoteRecord note, String prefix) {
    final text = _body.text;
    final sel = _body.selection;
    final cursor = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final lineStart = cursor == 0 ? 0 : text.lastIndexOf('\n', cursor - 1) + 1;
    final nextText = text.replaceRange(lineStart, lineStart, prefix);
    _body.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: cursor + prefix.length),
    );
    _updateNote(note.copyWith(body: nextText));
    _bodyFocus.requestFocus();
  }

  void _insertBlock(NoteRecord note, String block) {
    final text = _body.text;
    final sel = _body.selection;
    final start = sel.isValid ? sel.start.clamp(0, text.length) : text.length;
    final end = sel.isValid ? sel.end.clamp(0, text.length) : text.length;
    final leading = start > 0 && text[start - 1] != '\n' ? '\n\n' : '';
    final inserted = '$leading$block';
    final nextText = text.replaceRange(start, end, inserted);
    _body.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: start + inserted.length),
    );
    _updateNote(note.copyWith(body: nextText));
    _bodyFocus.requestFocus();
  }

  String _fullMarkdown(NoteRecord note) {
    final sections = <String>[];
    if (note.kind == NoteKind.character && note.summary.trim().isNotEmpty) {
      sections.add('> ${note.summary.trim().replaceAll('\n', '\n> ')}');
    }
    if (note.body.trim().isNotEmpty) {
      sections.add(note.body);
    }
    return sections.join('\n\n');
  }

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final note = c.notes?.find(widget.note.id) ?? widget.note;
    final animations = c.appearance.animationsEnabled;

    return LayoutBuilder(
      builder: (context, constraints) {
        final canSplit = constraints.maxWidth >= 720;
        final mode = !canSplit && c.noteViewMode == NoteViewMode.split
            ? NoteViewMode.preview
            : c.noteViewMode;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildTopBar(context, colors, note, mode, canSplit, animations),
            Expanded(
              child: switch (mode) {
                NoteViewMode.edit => _buildSinglePane(
                  context,
                  colors,
                  note,
                  isPreview: false,
                ),
                NoteViewMode.preview => _buildSinglePane(
                  context,
                  colors,
                  note,
                  isPreview: true,
                ),
                NoteViewMode.split => _buildSplitPane(context, colors, note),
              },
            ),
            _buildFooter(context, colors, note),
          ],
        );
      },
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    InkPalette colors,
    NoteRecord note,
    NoteViewMode mode,
    bool canSplit,
    bool animations,
  ) {
    final segments = [
      const InkSegment(
        key: ValueKey('note-mode-edit'),
        value: NoteViewMode.edit,
        label: '编辑',
        icon: InkIcons.edit,
      ),
      if (canSplit)
        const InkSegment(
          key: ValueKey('note-mode-split'),
          value: NoteViewMode.split,
          label: '分屏',
          icon: InkIcons.split,
        ),
      const InkSegment(
        key: ValueKey('note-mode-preview'),
        value: NoteViewMode.preview,
        label: '预览',
        icon: InkIcons.preview,
      ),
    ];

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.line.withValues(alpha: .72)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: colors.selection.withValues(alpha: .65),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(note.kind.icon, size: 13, color: colors.accent),
                const SizedBox(width: 5),
                Text(
                  note.kind.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          ),
          if (c.activeChapter != null) ...[
            const SizedBox(width: 10),
            TextButton.icon(
              key: const ValueKey('note-back-to-chapter'),
              style: TextButton.styleFrom(
                foregroundColor: colors.muted,
                minimumSize: const Size(0, 28),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                textStyle: const TextStyle(fontSize: 12.5),
              ),
              onPressed: () => uiAction(context, c.closeActiveNote),
              icon: const Icon(InkIcons.back, size: 13),
              label: Text(
                '返回正文',
                style: TextStyle(fontSize: 12.5, color: colors.muted),
              ),
            ),
          ],
          const Spacer(),
          SizedBox(
            width: canSplit ? 228 : 156,
            child: InkSegmentedControl<NoteViewMode>(
              segments: segments,
              selected: mode,
              height: 28,
              fontSize: 12,
              animationsEnabled: animations,
              onChanged: c.setNoteViewMode,
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: '设定文档操作',
            icon: Icon(InkIcons.more, size: 16, color: colors.muted),
            onSelected: (action) async {
              if (action == 'copy') {
                final md = '# ${note.title}\n\n${_fullMarkdown(note)}';
                await Clipboard.setData(ClipboardData(text: md));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已复制 Markdown 内容')),
                  );
                }
              } else if (action == 'history') {
                await showHistory(context, c, note.id);
              } else if (action == 'trash') {
                await uiAction(context, () => c.trashRecord(note.id));
              }
            },
            itemBuilder: (_) => [
              inkMenuItem(value: 'copy', child: const Text('复制 Markdown')),
              inkMenuItem(value: 'history', child: const Text('查看历史版本')),
              inkMenuDivider,
              inkMenuItem(value: 'trash', child: const Text('移入回收站')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSinglePane(
    BuildContext context,
    InkPalette colors,
    NoteRecord note, {
    required bool isPreview,
  }) {
    final maxWidth = math.min(c.preferences.layout.maxWidth + 80, 820.0);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(36, 28, 36, 0),
              child: _buildDocumentHeader(
                context,
                colors,
                note,
                readOnly: isPreview,
              ),
            ),
            if (!isPreview)
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 12, 36, 6),
                child: _buildMarkdownToolbar(colors, note),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 14, 36, 0),
                child: Divider(height: 1, color: colors.line.withValues(alpha: .7)),
              ),
            Expanded(
              child: isPreview
                  ? _buildPreviewContent(
                      context,
                      colors,
                      note,
                      padding: const EdgeInsets.fromLTRB(36, 18, 36, 36),
                    )
                  : _buildEditorField(
                      colors,
                      note,
                      padding: const EdgeInsets.fromLTRB(36, 10, 36, 36),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitPane(
    BuildContext context,
    InkPalette colors,
    NoteRecord note,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
          child: _buildDocumentHeader(context, colors, note, readOnly: false),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
          child: _buildMarkdownToolbar(colors, note),
        ),
        Divider(height: 1, color: colors.line.withValues(alpha: .7)),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _buildEditorField(
                  colors,
                  note,
                  padding: const EdgeInsets.fromLTRB(28, 16, 20, 28),
                ),
              ),
              VerticalDivider(
                width: 1,
                thickness: 1,
                color: colors.line.withValues(alpha: .72),
              ),
              Expanded(
                child: ColoredBox(
                  color: colors.background.withValues(alpha: .28),
                  child: _buildPreviewContent(
                    context,
                    colors,
                    note,
                    padding: const EdgeInsets.fromLTRB(24, 16, 28, 28),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentHeader(
    BuildContext context,
    InkPalette colors,
    NoteRecord note, {
    required bool readOnly,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (readOnly)
          SelectableText(
            note.title.trim().isEmpty ? note.kind.defaultTitle : note.title,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w500,
              color: colors.ink,
              height: 1.35,
              letterSpacing: -0.2,
            ),
          )
        else
          TextField(
            key: const ValueKey('codex-title'),
            controller: _title,
            onChanged: (value) => _updateNote(note.copyWith(title: value)),
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w500,
              color: colors.ink,
              height: 1.35,
              letterSpacing: -0.2,
            ),
            decoration: InputDecoration(
              hintText: note.kind.titleHint,
              hintStyle: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w400,
                color: colors.muted.withValues(alpha: .55),
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
            ),
          ),
        if (note.kind == NoteKind.character && !readOnly) ...[
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('codex-summary'),
            controller: _summary,
            minLines: 1,
            maxLines: 3,
            onChanged: (value) => _updateNote(note.copyWith(summary: value)),
            style: TextStyle(fontSize: 13.5, color: colors.ink, height: 1.5),
            decoration: InputDecoration(
              hintText: '一句话简介或身份定位（如：小镇邮递员、男主师姐）…',
              hintStyle: TextStyle(fontSize: 13, color: colors.muted),
              prefixIcon: Icon(InkIcons.person, size: 15, color: colors.muted),
              prefixIconConstraints: const BoxConstraints.tightFor(
                width: 34,
                height: 34,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 9,
              ),
            ),
          ),
        ],
        if (note.kind == NoteKind.outline) ...[
          const SizedBox(height: 10),
          _buildOutlineMeta(context, colors, note),
        ],
        if (note.kind == NoteKind.inspiration) ...[
          const SizedBox(height: 10),
          _buildInspirationMeta(context, colors, note),
        ],
      ],
    );
  }

  Widget _buildOutlineMeta(
    BuildContext context,
    InkPalette colors,
    NoteRecord note,
  ) {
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
    final currentParent = parentOptions.any((n) => n.id == note.parentId)
        ? note.parentId
        : null;

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '上级大纲',
          style: TextStyle(fontSize: 12.5, color: colors.muted),
        ),
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String>(
            key: ValueKey('codex-parent-${note.parentId}'),
            initialValue: currentParent,
            isExpanded: true,
            icon: const Icon(InkIcons.chevronDown, size: 11),
            style: TextStyle(fontSize: 12.5, color: colors.ink),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('无（一级大纲）')),
              for (final parent in parentOptions)
                DropdownMenuItem(
                  value: parent.id,
                  child: Text(parent.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => uiAction(
              context,
              () => c.notes!.moveOutline(note.id, value, note.order),
            ),
          ),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 30),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(fontSize: 12.5),
          ),
          onPressed: () => uiAction(
            context,
            () => c.createAndOpenNote(NoteKind.outline, parentId: note.id),
          ),
          icon: const Icon(InkIcons.add, size: 14),
          label: const Text('新建子大纲'),
        ),
      ],
    );
  }

  Widget _buildInspirationMeta(
    BuildContext context,
    InkPalette colors,
    NoteRecord note,
  ) {
    final linkedChapter = note.chapterId == null
        ? null
        : c.work?.chapters[note.chapterId!];
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '关联章节',
          style: TextStyle(fontSize: 12.5, color: colors.muted),
        ),
        SizedBox(
          width: 240,
          child: DropdownButtonFormField<String>(
            key: ValueKey('codex-chapter-${note.chapterId}'),
            initialValue: note.chapterId,
            isExpanded: true,
            icon: const Icon(InkIcons.chevronDown, size: 11),
            style: TextStyle(fontSize: 12.5, color: colors.ink),
            decoration: const InputDecoration(
              contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('不关联章节')),
              for (final chapter in c.work!.chapters.values.where(
                (ch) => !ch.isDeleted || ch.id == note.chapterId,
              ))
                DropdownMenuItem(
                  value: chapter.id,
                  child: Text(
                    '${chapter.title}${chapter.isDeleted ? '（回收站）' : ''}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => c.notes!.linkInspiration(note.id, value),
          ),
        ),
        if (linkedChapter != null && !linkedChapter.isDeleted)
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: colors.accent,
              minimumSize: const Size(0, 30),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              textStyle: const TextStyle(fontSize: 12.5),
            ),
            onPressed: () =>
                uiAction(context, () => c.selectChapter(linkedChapter.id)),
            icon: const Icon(InkIcons.chapter, size: 14),
            label: const Text('前往该章'),
          ),
      ],
    );
  }

  Widget _buildMarkdownToolbar(InkPalette colors, NoteRecord note) {
    Widget tool(String tooltip, IconData icon, VoidCallback onTap) => Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        hoverColor: colors.selection.withValues(alpha: .5),
        onTap: onTap,
        child: SizedBox(
          width: 28,
          height: 26,
          child: Icon(icon, size: 14, color: colors.muted),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.line.withValues(alpha: .6)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            tool('二级标题', InkIcons.heading, () => _applyLinePrefix(note, '## ')),
            tool(
              '加粗',
              InkIcons.bold,
              () => _applyMarkdownWrap(note, '**', '**', '加粗文字'),
            ),
            tool(
              '斜体',
              InkIcons.italic,
              () => _applyMarkdownWrap(note, '*', '*', '斜体文字'),
            ),
            _toolDivider(colors),
            tool('无序列表', InkIcons.listBullet, () => _applyLinePrefix(note, '- ')),
            tool('有序列表', InkIcons.listNumber, () => _applyLinePrefix(note, '1. ')),
            tool('待办事项', InkIcons.checkbox, () => _applyLinePrefix(note, '- [ ] ')),
            _toolDivider(colors),
            tool('引用', InkIcons.quote, () => _applyLinePrefix(note, '> ')),
            tool(
              '代码块',
              InkIcons.code,
              () => _insertBlock(note, '```\n在这里输入内容\n```\n'),
            ),
            tool(
              '插入表格',
              InkIcons.table,
              () => _insertBlock(
                note,
                '| 项目 | 说明 | 备注 |\n| --- | --- | --- |\n|  |  |  |\n',
              ),
            ),
            tool(
              '插入 Mermaid 图',
              InkIcons.codex,
              () => _insertBlock(
                note,
                '```mermaid\nflowchart LR\n  A["起点"] --> B["发展"] --> C["高潮"]\n```\n',
              ),
            ),
            tool('分割线', InkIcons.minus, () => _insertBlock(note, '---\n')),
          ],
        ),
      ),
    );
  }

  Widget _toolDivider(InkPalette colors) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: SizedBox(
      height: 14,
      child: VerticalDivider(
        width: 1,
        thickness: 1,
        color: colors.line.withValues(alpha: .75),
      ),
    ),
  );

  Widget _buildEditorField(
    InkPalette colors,
    NoteRecord note, {
    required EdgeInsets padding,
  }) {
    return Padding(
      padding: padding,
      child: TextField(
        key: const ValueKey('codex-body'),
        controller: _body,
        focusNode: _bodyFocus,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        onChanged: (value) => _updateNote(note.copyWith(body: value)),
        style: TextStyle(
          fontFamily: inkUiFontFamily,
          fontFamilyFallback: inkUiFontFallback,
          fontSize: 14.5,
          height: 1.75,
          color: colors.ink,
        ),
        decoration: InputDecoration(
          hintText: note.kind.bodyHint,
          hintStyle: TextStyle(
            fontSize: 14,
            height: 1.75,
            color: colors.muted.withValues(alpha: .75),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }

  Widget _buildPreviewContent(
    BuildContext context,
    InkPalette colors,
    NoteRecord note, {
    required EdgeInsets padding,
  }) {
    final markdown = _fullMarkdown(note);
    if (markdown.trim().isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                note.kind.icon,
                size: 26,
                color: colors.muted.withValues(alpha: .6),
              ),
              const SizedBox(height: 12),
              Text(
                '还没有填写${note.kind.label}内容',
                style: TextStyle(fontSize: 14, color: colors.muted),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => c.setNoteViewMode(NoteViewMode.edit),
                icon: const Icon(InkIcons.edit, size: 14),
                label: const Text('开始编写 Markdown'),
              ),
            ],
          ),
        ),
      );
    }
    return SingleChildScrollView(
      key: const ValueKey('codex-markdown-preview'),
      padding: padding,
      child: InkMarkdownView(data: markdown),
    );
  }

  Widget _buildFooter(
    BuildContext context,
    InkPalette colors,
    NoteRecord note,
  ) {
    final words = countWords('${note.summary}\n${note.body}');
    final status = c.notes!.failure != null
        ? '保存失败：${c.notes!.failure}'
        : c.notes!.isDirty
        ? '正在保存…'
        : '已保存到本机';
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          top: BorderSide(color: colors.line.withValues(alpha: .72)),
        ),
      ),
      child: Row(
        children: [
          Text(
            '${formatNumber(words)} 字 · Markdown',
            style: TextStyle(
              color: colors.muted,
              fontSize: 12,
              fontFeatures: inkTabularFigures,
            ),
          ),
          const Spacer(),
          Icon(
            c.notes!.failure == null ? InkIcons.check : InkIcons.info,
            size: 13,
            color: c.notes!.failure == null
                ? colors.muted
                : Theme.of(context).colorScheme.error,
          ),
          const SizedBox(width: 6),
          Text(
            status,
            style: TextStyle(
              color: c.notes!.failure == null
                  ? colors.muted
                  : Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
