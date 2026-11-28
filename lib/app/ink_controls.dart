import 'package:flutter/material.dart';
import '../features/appearance/theme_presets.dart';
import 'ink_icons.dart';

/// Compact macOS-style popup menu item (32px row height instead of 48px mobile default).
PopupMenuItem<T> inkMenuItem<T>({
  required T value,
  required Widget child,
  bool enabled = true,
  Key? key,
}) => PopupMenuItem<T>(
  key: key,
  value: value,
  enabled: enabled,
  height: 32,
  padding: const EdgeInsets.symmetric(horizontal: 12),
  child: child,
);

/// Compact macOS-style popup menu divider.
const inkMenuDivider = PopupMenuDivider(height: 8);

class InkSegment<T> {
  const InkSegment({
    required this.value,
    required this.label,
    this.icon,
    this.key,
  });
  final T value;
  final String label;
  final IconData? icon;
  final Key? key;
}

/// Apple-style rounded capsule segmented control with a smooth sliding thumb
/// and zero Material ink-splash or transparent-black lerp flicker.
class InkSegmentedControl<T> extends StatelessWidget {
  const InkSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.height = 30,
    this.fontSize = 12.5,
    this.animationsEnabled = true,
    this.trackColor,
  });

  final List<InkSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final double fontSize;
  final bool animationsEnabled;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Light mode: subtle tinted well with crisp paper thumb.
    // Dark mode (macOS NSSegmentedControl): recessed darker well with elevated
    // lighter thumb and delicate specular hairline border.
    final track =
        trackColor ??
        (isDark
            ? Color.lerp(colors.background, Colors.black, .34)!
            : Color.lerp(colors.background, colors.line, .40)!);
    final thumbColor = isDark
        ? Color.lerp(colors.selection, Colors.white, .08)!
        : colors.paper;
    final thumbBorder = isDark
        ? Colors.white.withValues(alpha: .14)
        : colors.line.withValues(alpha: .6);
    final trackBorder = isDark
        ? Colors.white.withValues(alpha: .08)
        : colors.line.withValues(alpha: .52);
    final selectedIndex = segments
        .indexWhere((s) => s.value == selected)
        .clamp(0, segments.length - 1);

    return Container(
      height: height,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: track,
        borderRadius: BorderRadius.circular(8.5),
        border: Border.all(color: trackBorder, width: .7),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = segments.length;
          final segmentWidth = count == 0 ? 0.0 : constraints.maxWidth / count;
          return Stack(
            children: [
              if (count > 0)
                AnimatedPositioned(
                  duration: animationsEnabled
                      ? const Duration(milliseconds: 160)
                      : Duration.zero,
                  curve: Curves.easeOutCubic,
                  left: selectedIndex * segmentWidth,
                  top: 0,
                  bottom: 0,
                  width: segmentWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: thumbColor,
                      borderRadius: BorderRadius.circular(6.5),
                      border: Border.all(color: thumbBorder, width: .7),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? .32 : .06,
                          ),
                          blurRadius: isDark ? 4 : 2.5,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final segment in segments)
                    Expanded(
                      child: _SegmentItem<T>(
                        segment: segment,
                        selected: segment.value == selected,
                        fontSize: fontSize,
                        onTap: () {
                          if (segment.value != selected) {
                            onChanged(segment.value);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SegmentItem<T> extends StatefulWidget {
  const _SegmentItem({
    required this.segment,
    required this.selected,
    required this.fontSize,
    required this.onTap,
  });

  final InkSegment<T> segment;
  final bool selected;
  final double fontSize;
  final VoidCallback onTap;

  @override
  State<_SegmentItem<T>> createState() => _SegmentItemState<T>();
}

class _SegmentItemState<T> extends State<_SegmentItem<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedLabel = isDark
        ? Color.lerp(colors.ink, Colors.white, .22)!
        : colors.ink;
    final labelColor = widget.selected
        ? selectedLabel
        : _hovered
        ? colors.ink.withValues(alpha: .88)
        : colors.muted;
    final iconColor = widget.selected
        ? (isDark ? selectedLabel : colors.accent)
        : _hovered
        ? colors.ink.withValues(alpha: .78)
        : colors.muted;

    return Semantics(
      key: widget.segment.key,
      button: true,
      selected: widget.selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.segment.icon != null) ...[
                    Icon(
                      widget.segment.icon,
                      size: widget.fontSize + 0.5,
                      color: iconColor,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      widget.segment.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: widget.fontSize,
                        fontWeight: widget.selected
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: labelColor,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact Apple-style rounded search field for sidebars and panels.
class InkSearchField extends StatelessWidget {
  const InkSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    return SizedBox(
      height: 32,
      child: TextField(
        key: fieldKey,
        controller: controller,
        onChanged: onChanged,
        style: TextStyle(fontSize: 12.5, color: colors.ink, height: 1.3),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(fontSize: 12.5, color: colors.muted),
          prefixIcon: Icon(InkIcons.search, size: 14, color: colors.muted),
          prefixIconConstraints: const BoxConstraints.tightFor(
            width: 30,
            height: 32,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: '清空搜索',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 26,
                    height: 26,
                  ),
                  icon: Icon(InkIcons.close, size: 12, color: colors.muted),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
          suffixIconConstraints: const BoxConstraints.tightFor(
            width: 28,
            height: 32,
          ),
          isDense: true,
          filled: true,
          fillColor: colors.background.withValues(alpha: .72),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 7,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.line.withValues(alpha: .7)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.line.withValues(alpha: .7)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: colors.accent, width: 1.2),
          ),
        ),
      ),
    );
  }
}

/// Compact capsule filter pill used in codex/reference filters.
class InkFilterPill extends StatelessWidget {
  const InkFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.selection : Colors.transparent,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: colors.selection.withValues(alpha: .42),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: selected
                    ? colors.accent.withValues(alpha: .45)
                    : colors.line.withValues(alpha: .7),
                width: .8,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 12,
                    color: selected ? colors.accent : colors.muted,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  count == null ? label : '$label $count',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                    color: selected ? colors.accent : colors.muted,
                    height: 1.2,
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
