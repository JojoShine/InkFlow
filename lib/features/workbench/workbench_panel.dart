import 'package:flutter/material.dart';
import '../../app/ink_controls.dart';
import '../../app/ink_icons.dart';
import '../notes/note_models.dart';
import 'workbench_controller.dart';

class CreativePanelTabs extends StatelessWidget {
  const CreativePanelTabs({super.key, required this.controller});
  final WorkbenchController controller;

  @override
  Widget build(BuildContext context) {
    final isAi = controller.aiPanelVisible;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      child: InkSegmentedControl<bool>(
        height: 30,
        fontSize: 12.5,
        animationsEnabled: controller.appearance.animationsEnabled,
        selected: isAi,
        onChanged: (selectAi) {
          if (selectAi) {
            controller.showAiPanel();
          } else {
            controller.setPanel(
              controller.panel ?? NoteKind.outline,
              allKinds: controller.rightNotesAllKinds,
            );
          }
        },
        segments: const [
          InkSegment(
            key: ValueKey('right-tab-reference'),
            value: false,
            label: '设定参考',
            icon: InkIcons.codex,
          ),
          InkSegment(
            key: ValueKey('right-tab-ai'),
            value: true,
            label: 'AI',
            icon: InkIcons.ai,
          ),
        ],
      ),
    );
  }
}
