import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkflow/app/inkflow_app.dart';
import 'package:inkflow/features/appearance/appearance_settings.dart';
import 'package:inkflow/features/appearance/theme_presets.dart';
import 'package:inkflow/features/editor/novel_editor.dart';
import 'package:inkflow/features/notes/ink_markdown_view.dart';
import 'package:inkflow/features/notes/ink_mermaid_diagram.dart';
import 'package:inkflow/features/notes/note_document_view.dart';
import 'package:inkflow/features/notes/note_models.dart';
import 'package:inkflow/features/workbench/workbench_controller.dart';
import 'package:inkflow/features/works/work_repository.dart';

void main() {
  late Directory root;
  late WorkbenchController c;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('inkflow-codex-');
    final work = await WorkRepository.create(
      Directory('${root.path}/work'),
      '山海纪',
    );
    await work.createChapter('第一章 雾起', text: '长夜将尽。');
    c = WorkbenchController(Directory('${root.path}/device'));
    await c.initialize();
    await c.openWork(work.root);
  });

  tearDown(() async => root.delete(recursive: true));

  testWidgets(
    'sidebar codex creates worldbuilding notes, previews Markdown in split/preview modes, and returns to chapter',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 960);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(InkFlowApp(controller: c));
      await tester.pumpAndSettle();

      // Switch left sidebar to 设定区.
      await tester.tap(find.byKey(const ValueKey('sidebar-tab-codex')));
      await tester.pumpAndSettle();
      expect(c.leftSection, LeftSidebarSection.codex);

      // Create a new 世界观 note directly from its group + button.
      await tester.tap(find.byTooltip('新建世界观'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        '九洲历法与境界',
      );
      await tester.tap(find.text('确定'));
      for (var i = 0; i < 100 && c.activeNote == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();

      expect(c.activeNote?.kind, NoteKind.world);
      expect(c.activeNote?.title, '九洲历法与境界');
      expect(find.byType(NoteDocumentView), findsOneWidget);
      expect(find.byType(NovelEditor), findsNothing);

      // Enter rich Markdown content in edit mode.
      const md = '''## 境界划分

- **炼气期**：引灵入体
- **筑基期**：凝气成液

| 境界 | 寿元 |
| --- | --- |
| 炼气 | 120年 |
| 筑基 | 300年 |''';
      await tester.enterText(find.byKey(const ValueKey('codex-body')), md);
      await tester.pump();

      // Switch to split mode: editor AND live Markdown preview coexist.
      await tester.tap(find.byKey(const ValueKey('note-mode-split')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('codex-body')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('codex-markdown-preview')),
        findsOneWidget,
      );
      expect(find.text('境界划分', findRichText: true), findsOneWidget);
      expect(find.byType(Table), findsOneWidget);

      // Switch to pure preview mode: raw editor hidden, formatted Markdown visible.
      await tester.tap(find.byKey(const ValueKey('note-mode-preview')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('codex-body')), findsNothing);
      expect(find.text('炼气期：引灵入体', findRichText: true), findsOneWidget);
      expect(find.textContaining('##'), findsNothing);
      expect(find.textContaining('**'), findsNothing);

      // Return to prose chapter; note edits flush cleanly.
      await tester.tap(find.byKey(const ValueKey('note-back-to-chapter')));
      for (var i = 0; i < 100 && c.activeNote != null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(c.activeNote, isNull);
      expect(find.byType(NovelEditor), findsOneWidget);
      expect(c.notes!.ofKind(NoteKind.world).single.body, md);

      // Open the same world note from right reference panel into main canvas.
      c.setPanel(NoteKind.world);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('在主区打开').first);
      for (var i = 0; i < 100 && c.activeNote == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(c.activeNote?.title, '九洲历法与境界');
      expect(find.byType(NoteDocumentView), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );

  testWidgets(
    'Markdown preview renders Mermaid flowchart, sequence, timeline, and mindmap diagrams offline',
    (tester) async {
      const sample = '''### 五层地图架构

```mermaid
flowchart LR
  M1["第一层：边陲尘域<br/>（0~35万字｜凡尘三境）"] -->|"持续撞击、侵蚀灵脉"| M2["第二层：九州四域<br/>（35~100万字｜借灵/融相）"]
  M2 --> M3["第三层：燃灯长城<br/>（100~145万字）"]
```

```mermaid
sequenceDiagram
  participant A as 林晚
  participant B as 陈伯
  A->>B: 询问残碑来历
  B-->>A: 留下旧信封
```

```mermaid
timeline
  title 纪元编年
  第一纪 : 灵气复苏 : 建城立宗
  第二纪 : 蚀渊降临
```

```mermaid
mindmap
  root((太初世界))
    境界体系
      凡尘三境
      太初境
    势力格局
```''';

      await tester.pumpWidget(
        MaterialApp(
          theme: inkTheme(const AppearanceSettings(presetId: 'forest')),
          home: const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: InkMarkdownView(data: sample),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InkMermaidDiagram), findsNWidgets(4));
      expect(find.byType(RawScrollbar), findsAtLeastNWidgets(3));
      expect(find.text('Mermaid · 流程图'), findsOneWidget);
      expect(find.text('Mermaid · 时序图'), findsOneWidget);
      expect(find.text('Mermaid · 时间线'), findsOneWidget);
      expect(find.text('Mermaid · 思维导图'), findsOneWidget);
      expect(find.text('纪元编年'), findsOneWidget);
      expect(find.text('太初世界'), findsOneWidget);

      // Toggling source view on the flowchart shows raw code cleanly.
      await tester.tap(find.byKey(const ValueKey('mermaid-toggle-source')).first);
      await tester.pumpAndSettle();
      expect(find.textContaining('flowchart LR'), findsOneWidget);
      expect(find.text('查看图表'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('main outline workspace creates a child outline with parent linked', (
    tester,
  ) async {
    final parent = await tester.runAsync(
      () => c.notes!.create(NoteKind.outline, title: '第一幕'),
    );
    await tester.runAsync(() => c.selectNote(parent!.id));

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 960);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(InkFlowApp(controller: c));
    await tester.pumpAndSettle();

    await tester.tap(find.text('新建子大纲'));
    for (var i = 0; i < 100 && c.activeNoteId == parent!.id; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();

    final child = c.notes!
        .ofKind(NoteKind.outline)
        .singleWhere((n) => n.id != parent!.id);
    expect(child.parentId, parent!.id);
    expect(c.activeNoteId, child.id);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
