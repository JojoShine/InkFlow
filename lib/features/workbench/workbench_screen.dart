import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import '../../app/ink_brand_mark.dart';
import '../../app/ui_actions.dart';
import '../../app/desktop_actions.dart';
import '../appearance/appearance_panel.dart';
import '../appearance/appearance_settings.dart';
import '../appearance/theme_presets.dart';
import '../appearance/wallpaper_layer.dart';
import '../appearance/study_surface.dart';
import '../editor/novel_editor.dart';
import '../editor/writing_tools_panel.dart';
import '../editor/formatting_dialog.dart';
import '../sharing/share_dialog.dart';
import '../typing_sound/typing_sound_settings.dart';
import '../library/library_screen.dart';
import '../../core/typography.dart';
import '../notes/note_document_view.dart';
import '../notes/note_models.dart';
import '../notes/notes_panel.dart';
import '../recovery/recovery_panel.dart';
import '../../core/storage/record_store.dart';
import 'chapter_sidebar.dart';
import 'workbench_controller.dart';
import 'work_actions_menu.dart';
import '../../app/ink_icons.dart';
import '../ai/ai_panel.dart';

class WorkbenchScreen extends StatelessWidget {
  const WorkbenchScreen({super.key, required this.controller});
  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = InkPalette.of(context);
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          WallpaperLayer(
            settings: c.appearance,
            child: Column(
              children: [
                IgnorePointer(
                  ignoring: c.busy,
                  child: _Toolbar(controller: c),
                ),
                if (c.loadProgress case final progress?)
                  Material(
                    color: colors.paper,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          if (progress.error == null)
                            const Icon(InkIcons.sync, size: 14),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              progress.error ??
                                  '${progress.label}${progress.slow ? ' · 文件读取较慢，云盘可能需要下载，请保持联网或稍后重试' : ''}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (progress.error != null)
                            TextButton(
                              onPressed: () => uiAction(context, c.retryLoad),
                              child: const Text('重试'),
                            ),
                          TextButton(
                            onPressed: () {
                              c.cancelLoad();
                              if (c.work == null) c.showLibrary();
                            },
                            child: const Text('取消加载'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (c.notice != null)
                  Container(
                    color: colors.selection,
                    padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                    child: Row(
                      children: [
                        Icon(InkIcons.info, size: 18, color: colors.accent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            c.notice!,
                            maxLines: 2,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        if (c.work != null &&
                            (c.session.lastOutcome.state ==
                                    SaveState.conflict ||
                                c.hasConflicts))
                          TextButton(
                            onPressed: () => showConflicts(context, c),
                            child: const Text('比较版本'),
                          ),
                        IconButton(
                          tooltip: '收起提示',
                          onPressed: c.dismissNotice,
                          icon: const Icon(InkIcons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                if (c.recoveredDraft != null && !c.libraryVisible)
                  Container(
                    color: colors.selection,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '发现一份未保存的本机草稿',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final restored = await showDialog<bool>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: const Text('本机恢复草稿'),
                                content: SizedBox(
                                  width: 680,
                                  height: 400,
                                  child: SingleChildScrollView(
                                    child: SelectableText(
                                      c.recoveredDraft!.text,
                                      style: const TextStyle(height: 1.8),
                                    ),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, false),
                                    child: const Text('稍后处理'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext, true),
                                    child: const Text('恢复为当前稿'),
                                  ),
                                ],
                              ),
                            );
                            if (restored == true && context.mounted) {
                              await uiAction(context, c.acceptRecoveredDraft);
                            }
                          },
                          child: const Text('查看与恢复'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: c.libraryVisible || c.work == null
                      ? Stack(
                          children: [
                            Positioned.fill(
                              child: AbsorbPointer(
                                absorbing: c.busy,
                                child: LibraryScreen(controller: c),
                              ),
                            ),
                            if (c.busy)
                              const Center(child: CircularProgressIndicator()),
                          ],
                        )
                      : LayoutBuilder(
                          builder: (context, size) {
                            final leftWidth = c.preferences.chapterPanelWidth
                                .clamp(
                                  180.0,
                                  (size.maxWidth - 546).clamp(180.0, 480.0),
                                );
                            final rightSpace =
                                size.maxWidth -
                                (c.leftVisible ? leftWidth + 6 : 0) -
                                546;
                            final showRight =
                                c.rightPanelVisible && rightSpace >= 260;
                            final rightWidth = c.preferences.notesPanelWidth
                                .clamp(260.0, rightSpace.clamp(260.0, 520.0));
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (c.leftVisible)
                                  ChapterSidebar(
                                    key: ValueKey(
                                      'directory-${c.work!.manifest.workId}',
                                    ),
                                    controller: c,
                                    width: leftWidth,
                                  ),
                                if (c.leftVisible)
                                  _PanelResizeHandle(
                                    key: const ValueKey('resize-chapters'),
                                    label: '调整章节栏宽度',
                                    onResize: (delta) => c.updatePanelWidths(
                                      chapters: leftWidth + delta,
                                    ),
                                    onReset: () =>
                                        c.updatePanelWidths(chapters: 224),
                                  ),
                                Expanded(
                                  key: const ValueKey('editor-pane'),
                                  child: StudySurface(
                                    settings: c.appearance,
                                    color: colors.paper.withValues(
                                      alpha: Platform.isWindows
                                          ? 1
                                          : c.appearance.current.editorOpacity,
                                    ),
                                    // Match RichEdit's solid paper across the
                                    // title, manuscript gutter and status bar.
                                    texture: Platform.isWindows
                                        ? StudyTexture.none
                                        : null,
                                    child: c.activeNote != null
                                        ? NoteDocumentView(
                                            key: ValueKey(
                                              'note-doc-${c.activeNote!.id}',
                                            ),
                                            controller: c,
                                            note: c.activeNote!,
                                          )
                                        : c.activeChapter == null
                                        ? _EmptyChapter(controller: c)
                                        : Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      48,
                                                      42,
                                                      48,
                                                      24,
                                                    ),
                                                child: Align(
                                                  alignment:
                                                      Alignment.topCenter,
                                                  child: ConstrainedBox(
                                                    constraints: BoxConstraints(
                                                      maxWidth: c
                                                          .preferences
                                                          .layout
                                                          .maxWidth,
                                                    ),
                                                    child: SizedBox(
                                                      width: double.infinity,
                                                      child: Text(
                                                        c.activeChapter!.title,
                                                        style: TextStyle(
                                                          fontFamily: c
                                                              .preferences
                                                              .layout
                                                              .fontFamily,
                                                          fontFamilyFallback:
                                                              inkFontFallback,
                                                          fontSize: 28,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: colors.ink,
                                                          height: 1.4,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: NovelEditor(
                                                  session: c.session,
                                                  overlayOpen:
                                                      c.workMenuOpen || c.busy,
                                                  focusMode: c.focusMode,
                                                  onFileAction: (action) =>
                                                      dispatchDesktopAction(
                                                        c,
                                                        action,
                                                      ),
                                                  onSave: () async {
                                                    if (!c.busy) {
                                                      await c.flushAll();
                                                    }
                                                  },
                                                  onExitFocus: () {
                                                    if (c.focusMode) {
                                                      c.toggleFocus();
                                                    }
                                                  },
                                                  layout: c.preferences.layout,
                                                  typingSound:
                                                      c.preferences.typingSound,
                                                  textColor: colors.ink,
                                                  selectionColor:
                                                      colors.selection,
                                                  backgroundColor:
                                                      Platform.isWindows
                                                      ? colors.paper
                                                      : Colors.transparent,
                                                ),
                                              ),
                                              _StatusBar(controller: c),
                                            ],
                                          ),
                                  ),
                                ),
                                if (showRight)
                                  _PanelResizeHandle(
                                    key: const ValueKey('resize-notes'),
                                    label: '调整资料栏宽度',
                                    onResize: (delta) => c.updatePanelWidths(
                                      notes: rightWidth - delta,
                                    ),
                                    onReset: () =>
                                        c.updatePanelWidths(notes: 320),
                                  ),
                                if (showRight)
                                  if (c.aiPanelVisible)
                                    AiPanel(
                                      workbench: c,
                                      controller: c.ai,
                                      width: rightWidth,
                                    )
                                  else
                                    NotesPanel(
                                      key: ValueKey(
                                        '${c.work!.manifest.workId}-${c.panel}',
                                      ),
                                      controller: c,
                                      kind: c.panel!,
                                      width: rightWidth,
                                    ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          if (c.busy && c.work != null && !c.libraryVisible)
            const Positioned.fill(
              child: AbsorbPointer(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller});
  final WorkbenchController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = InkPalette.of(context);
    ButtonStyle toggleStyle(bool active) => IconButton.styleFrom(
      foregroundColor: active ? colors.accent : colors.muted,
      backgroundColor: active
          ? colors.selection.withValues(alpha: .72)
          : Colors.transparent,
      minimumSize: const Size(30, 28),
      fixedSize: const Size(30, 28),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
    );
    final actionTextStyle = TextButton.styleFrom(
      foregroundColor: colors.ink,
      iconColor: colors.muted,
      minimumSize: const Size(0, 28),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
    );
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: 0.96),
        border: Border(
          bottom: BorderSide(color: colors.line.withValues(alpha: .78)),
        ),
      ),
      child: Row(
        children: [
          DragToMoveArea(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: Platform.isMacOS ? 78 : 16),
                const InkBrandMark(),
                if (!c.libraryVisible && c.work != null) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 16,
                    child: VerticalDivider(
                      color: colors.line.withValues(alpha: .75),
                      width: 1,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!c.libraryVisible && c.work != null) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: '返回书架',
              style: toggleStyle(false),
              onPressed: c.showLibrary,
              icon: const Icon(InkIcons.back, size: 15),
            ),
            const SizedBox(width: 8),
          ] else
            const SizedBox(width: 12),
          Expanded(
            child: DragToMoveArea(
              child: Align(
                alignment: Alignment.centerLeft,
                child: c.libraryVisible
                    ? const SizedBox.shrink()
                    : Text(
                        c.work?.manifest.title ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: inkFontFamily,
                          fontFamilyFallback: inkFontFallback,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: colors.ink,
                        ),
                      ),
              ),
            ),
          ),
          if (!c.libraryVisible && c.work != null) ...[
            IconButton(
              tooltip: c.leftVisible ? '收起章节' : '展开章节',
              style: toggleStyle(c.leftVisible),
              onPressed: c.toggleLeft,
              icon: const Icon(InkIcons.sidebar, size: 16),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: !c.rightPanelVisible ? '展开创作资料' : '收起创作资料',
              style: toggleStyle(c.rightPanelVisible),
              onPressed: () {
                if (MediaQuery.sizeOf(context).width < 1100 && c.leftVisible) {
                  c.toggleLeft();
                }
                c.setPanel(
                  !c.rightPanelVisible ? NoteKind.outline : null,
                  allKinds: true,
                );
              },
              icon: const Icon(InkIcons.sidebarRight, size: 16),
            ),
            const SizedBox(width: 6),
            TextButton.icon(
              style: actionTextStyle.copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  c.focusMode
                      ? colors.selection.withValues(alpha: .72)
                      : Colors.transparent,
                ),
                foregroundColor: WidgetStatePropertyAll(
                  c.focusMode ? colors.accent : colors.ink,
                ),
              ),
              onPressed: c.toggleFocus,
              icon: Icon(
                c.focusMode ? InkIcons.exitFocus : InkIcons.focus,
                size: 15,
              ),
              label: Text(c.focusMode ? '退出专注' : '专注'),
            ),
            const SizedBox(width: 4),
          ],
          TextButton.icon(
            style: actionTextStyle,
            onPressed: () => showAppearance(context, c),
            icon: const Icon(InkIcons.appearance, size: 15),
            label: const Text('外观'),
          ),
          const SizedBox(width: 2),
          if (!c.libraryVisible && c.work != null)
            WorkActionsMenu(controller: c),
          if (c.libraryVisible) LibraryActionsMenu(controller: c),
          const SizedBox(width: 10),
          if (Platform.isWindows) ...[
            _WindowButton(
              tooltip: '最小化',
              onPressed: windowManager.minimize,
              icon: InkIcons.minus,
            ),
            _WindowButton(
              tooltip: '最大化或还原',
              onPressed: () async {
                if (await windowManager.isMaximized()) {
                  await windowManager.unmaximize();
                } else {
                  await windowManager.maximize();
                }
              },
              icon: InkIcons.window,
            ),
            _WindowButton(
              tooltip: '关闭',
              onPressed: windowManager.close,
              icon: InkIcons.close,
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.controller});
  final WorkbenchController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final colors = InkPalette.of(context);
    final status = c.session.isSaving
        ? '正在保存'
        : c.session.lastOutcome.state == SaveState.conflict
        ? '发现冲突'
        : c.session.lastOutcome.state == SaveState.failed
        ? '保存失败'
        : c.session.isDirty || c.notes?.isDirty == true
        ? '待保存'
        : '已保存到本机';
    final toolStyle = TextButton.styleFrom(
      foregroundColor: colors.muted,
      minimumSize: const Size(0, 26),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
    );
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          top: BorderSide(color: colors.line.withValues(alpha: .72)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final savedLabel = constraints.maxWidth < 620 && status == '已保存到本机'
              ? '已保存'
              : status;
          return Row(
            children: [
              Tooltip(
                message: c.totalWordsComplete
                    ? '全书 ${formatNumber(c.totalWords)} 字'
                    : '已加载章节 ${formatNumber(c.totalWords)} 字 · 全书未统计',
                child: Text(
                  '${formatNumber(c.chapterWords)} 字',
                  style: TextStyle(
                    color: colors.muted,
                    fontSize: 12,
                    fontFeatures: inkTabularFigures,
                  ),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: toolStyle,
                onPressed: () => showWritingStatistics(context, c),
                icon: const Icon(InkIcons.statistics, size: 14),
                label: const Text('码字统计'),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                style: toolStyle,
                onPressed: c.busy || c.activeChapterId == null
                    ? null
                    : () => showFormatting(context, c),
                icon: const Icon(InkIcons.format, size: 14),
                label: const Text('排版'),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                style: toolStyle,
                onPressed: c.busy || c.activeChapterId == null
                    ? null
                    : () => showShareCard(context, c),
                icon: const Icon(InkIcons.share, size: 14),
                label: const Text('分享'),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                style: toolStyle,
                onPressed: () => showTypingSound(context, c),
                icon: Icon(
                  c.preferences.typingSound.preset == TypingSoundPreset.off
                      ? InkIcons.volumeOff
                      : InkIcons.volumeOn,
                  size: 14,
                ),
                label: const Text('键音'),
              ),
              const SizedBox(width: 18),
              Icon(
                c.session.lastOutcome.isSaved ? InkIcons.check : InkIcons.info,
                size: 13,
                color: colors.muted,
              ),
              const SizedBox(width: 6),
              Text(
                savedLabel,
                style: TextStyle(color: colors.muted, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EmptyChapter extends StatelessWidget {
  const _EmptyChapter({required this.controller});
  final WorkbenchController controller;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('从第一句开始。', style: TextStyle(fontSize: 24)),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () async {
            final name = await askText(context, '新建章节', initial: '第一章');
            if (name != null && context.mounted) {
              await uiAction(context, () => controller.createChapter(name));
            }
          },
          icon: const Icon(InkIcons.add),
          label: const Text('新建章节'),
        ),
      ],
    ),
  );
}

class _WindowButton extends StatelessWidget {
  const _WindowButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });
  final String tooltip;
  final VoidCallback onPressed;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 14),
      style: IconButton.styleFrom(
        fixedSize: const Size(32, 28),
        minimumSize: const Size(32, 28),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
    ),
  );
}

class _PanelResizeHandle extends StatelessWidget {
  const _PanelResizeHandle({
    super.key,
    required this.label,
    required this.onResize,
    required this.onReset,
  });
  final String label;
  final ValueChanged<double> onResize;
  final VoidCallback onReset;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    onIncrease: () => onResize(16),
    onDecrease: () => onResize(-16),
    child: MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onResize(details.delta.dx),
        onDoubleTap: onReset,
        child: SizedBox(
          width: 6,
          child: Center(
            child: Container(width: 1, color: InkPalette.of(context).line),
          ),
        ),
      ),
    ),
  );
}
