import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inkflow/features/appearance/theme_presets.dart';
import 'package:inkflow/features/notes/note_models.dart';
import 'package:inkflow/features/notes/notes_panel.dart';
import 'package:inkflow/features/workbench/workbench_controller.dart';
import 'package:inkflow/features/works/work_repository.dart';

void main() {
  late Directory root;
  late WorkbenchController c;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('inkflow-notes-ui-');
    final work = await WorkRepository.create(
      Directory('${root.path}/work'),
      '测试作品',
    );
    await work.createChapter('第一章');
    c = WorkbenchController(Directory('${root.path}/device'));
    await c.initialize();
    await c.openWork(work.root);
  });
  tearDown(() async => root.delete(recursive: true));

  test(
    'external refresh finishes safely when the workbench is disposed',
    () async {
      final refresh = c.checkExternal();
      c.dispose();
      await refresh;
    },
  );

  Future<void> showPanel(
    WidgetTester tester,
    NoteKind kind, {
    double width = 320,
  }) async {
    c.setPanel(kind);
    await tester.pumpWidget(
      AnimatedBuilder(
        animation: c,
        builder: (context, _) => MaterialApp(
          theme: inkTheme(c.appearance),
          home: Scaffold(
            body: NotesPanel(controller: c, kind: kind, width: width),
          ),
        ),
      ),
    );
  }

  for (final kind in NoteKind.values) {
    testWidgets(
      '${kind.name} list stays compact and opens full Markdown preview on tap',
      (tester) async {
        final note = await tester.runAsync(() => c.notes!.create(kind));
        const title = '这是一个包含设定详情的条目';
        const body = '## 核心规则\n\n- **第一条**：保持设定一致。\n- 第二条：支持 Markdown 预览。';
        final summary = kind == NoteKind.character ? '小镇邮递员 · 关键见证人' : '';
        c.notes!.update(
          note!.copyWith(title: title, summary: summary, body: body),
        );
        expect(await tester.runAsync(c.notes!.flush), isTrue);
        final following = await tester.runAsync(() => c.notes!.create(kind));
        c.notes!.update(following!.copyWith(title: '下一条记录'));
        expect(await tester.runAsync(c.notes!.flush), isTrue);

        await showPanel(tester, kind, width: 280);
        await tester.pumpAndSettle();

        expect(find.text(title), findsOneWidget);
        expect(find.text('下一条记录'), findsOneWidget);
        // Raw Markdown markers are stripped in list snippets.
        expect(find.textContaining('##'), findsNothing);
        expect(find.textContaining('**'), findsNothing);

        await tester.tap(find.text(title));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('right-note-preview')), findsOneWidget);
        expect(find.text('核心规则', findRichText: true), findsOneWidget);
        expect(
          find.text('第一条：保持设定一致。', findRichText: true),
          findsOneWidget,
        );
        expect(find.textContaining('##'), findsNothing);
        expect(find.textContaining('**'), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        c.dispose();
      },
    );
  }

  testWidgets(
    'role fields are explicit and edits survive returning to list and preview',
    (tester) async {
      await tester.runAsync(() => c.notes!.create(NoteKind.character));
      await showPanel(tester, NoteKind.character);
      await tester.tap(find.text('新角色'));
      await tester.pump();
      expect(find.text('返回角色列表'), findsOneWidget);
      expect(find.text('角色名称'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('note-title')), '林晚');
      await tester.enterText(
        find.byKey(const ValueKey('note-summary')),
        '小镇邮递员',
      );
      await tester.enterText(
        find.byKey(const ValueKey('note-body')),
        '习惯收集**旧信封**。',
      );
      await tester.tap(find.text('返回角色列表'));
      await tester.pump();
      await tester.tap(find.text('林晚'));
      await tester.pumpAndSettle();
      // Non-empty notes open in Markdown preview first.
      expect(find.text('小镇邮递员', findRichText: true), findsOneWidget);
      expect(find.text('习惯收集旧信封。', findRichText: true), findsOneWidget);
      // Switching to quick edit preserves all fields.
      await tester.tap(find.byKey(const ValueKey('right-note-toggle-edit')));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('note-summary')))
            .controller!
            .text,
        '小镇邮递员',
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('note-body')))
            .controller!
            .text,
        '习惯收集**旧信封**。',
      );
      expect(await tester.runAsync(c.notes!.flush), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );

  testWidgets(
    'right reference panel omits inline creation and links empty state to left codex tab',
    (tester) async {
      await showPanel(tester, NoteKind.outline);
      await tester.pumpAndSettle();
      expect(find.byTooltip('新建大纲'), findsNothing);
      expect(find.byTooltip('新建设定'), findsNothing);
      expect(find.byKey(const ValueKey('right-go-left-codex')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('right-go-left-codex')));
      await tester.pump();
      expect(c.leftSection, LeftSidebarSection.codex);
      await tester.pumpWidget(const SizedBox.shrink());
      c.dispose();
    },
  );
}
