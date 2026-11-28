import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import '../../core/typography.dart';
import '../appearance/theme_presets.dart';
import 'ink_mermaid_diagram.dart';

/// Builds a unified, Apple-inspired Markdown style sheet adapted to the active
/// InkFlow theme palette.
MarkdownStyleSheet inkMarkdownStyleSheet(
  BuildContext context, {
  double baseFontSize = 14.5,
  double lineHeight = 1.75,
}) {
  final colors = InkPalette.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final base = TextStyle(
    fontFamily: inkUiFontFamily,
    fontFamilyFallback: inkUiFontFallback,
    fontSize: baseFontSize,
    fontWeight: FontWeight.w400,
    height: lineHeight,
    color: colors.ink,
  );
  final codeBg = isDark
      ? colors.selection.withValues(alpha: .55)
      : colors.background.withValues(alpha: .9);
  final quoteBg = colors.selection.withValues(alpha: isDark ? .26 : .32);

  return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
    p: base,
    pPadding: const EdgeInsets.only(bottom: 4),
    a: base.copyWith(
      color: colors.accent,
      decoration: TextDecoration.underline,
      decorationColor: colors.accent.withValues(alpha: .5),
    ),
    strong: base.copyWith(fontWeight: FontWeight.w500),
    em: base.copyWith(fontStyle: FontStyle.italic),
    del: base.copyWith(
      color: colors.muted,
      decoration: TextDecoration.lineThrough,
    ),
    h1: base.copyWith(
      fontSize: baseFontSize + 7.5,
      height: 1.38,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.25,
    ),
    h1Padding: const EdgeInsets.only(top: 12, bottom: 6),
    h2: base.copyWith(
      fontSize: baseFontSize + 4.5,
      height: 1.42,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.15,
    ),
    h2Padding: const EdgeInsets.only(top: 12, bottom: 4),
    h3: base.copyWith(
      fontSize: baseFontSize + 2,
      height: 1.45,
      fontWeight: FontWeight.w500,
    ),
    h3Padding: const EdgeInsets.only(top: 10, bottom: 2),
    h4: base.copyWith(
      fontSize: baseFontSize + 0.5,
      height: 1.5,
      fontWeight: FontWeight.w500,
    ),
    h5: base.copyWith(height: 1.5, fontWeight: FontWeight.w500),
    h6: base.copyWith(
      height: 1.5,
      fontWeight: FontWeight.w500,
      color: colors.muted,
    ),
    listBullet: base.copyWith(color: colors.accent, fontWeight: FontWeight.w500),
    listIndent: 22,
    checkbox: base.copyWith(color: colors.accent),
    blockquote: base.copyWith(color: colors.muted),
    blockquotePadding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
    blockquoteDecoration: BoxDecoration(
      color: quoteBg,
      borderRadius: const BorderRadius.only(
        topRight: Radius.circular(8),
        bottomRight: Radius.circular(8),
      ),
      border: Border(
        left: BorderSide(color: colors.accent.withValues(alpha: .75), width: 3),
      ),
    ),
    code: base.copyWith(
      fontFamily: inkMonoFontFamily,
      fontFamilyFallback: inkMonoFontFallback,
      fontSize: baseFontSize - 1.5,
      height: 1.5,
      backgroundColor: codeBg,
    ),
    codeblockPadding: const EdgeInsets.all(14),
    codeblockDecoration: BoxDecoration(
      color: codeBg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: colors.line.withValues(alpha: .7)),
    ),
    tableHead: base.copyWith(
      fontSize: baseFontSize - 0.5,
      fontWeight: FontWeight.w500,
    ),
    tableBody: base.copyWith(fontSize: baseFontSize - 0.5, height: 1.55),
    tableBorder: TableBorder.all(
      color: colors.line.withValues(alpha: .85),
      borderRadius: BorderRadius.circular(8),
    ),
    tableHeadAlign: TextAlign.left,
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    tableCellsDecoration: BoxDecoration(
      color: colors.paper.withValues(alpha: .6),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: colors.line.withValues(alpha: .85), width: 1),
      ),
    ),
    blockSpacing: 12,
  );
}

typedef _MarkdownPart = ({bool isMermaid, String content});

List<_MarkdownPart> _splitMermaidBlocks(String data) {
  final normalized = data.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final regex = RegExp(
    r'^[ \t]*```[ \t]*mermaid[ \t]*\n([\s\S]*?)^[ \t]*```[ \t]*$',
    multiLine: true,
    caseSensitive: false,
  );
  final matches = regex.allMatches(normalized).toList();
  if (matches.isEmpty) {
    return [(isMermaid: false, content: normalized)];
  }
  final parts = <_MarkdownPart>[];
  var cursor = 0;
  for (final match in matches) {
    final before = normalized.substring(cursor, match.start).trim();
    if (before.isNotEmpty) {
      parts.add((isMermaid: false, content: before));
    }
    final diagram = (match.group(1) ?? '').trim();
    if (diagram.isNotEmpty) {
      parts.add((isMermaid: true, content: diagram));
    }
    cursor = match.end;
  }
  final after = normalized.substring(cursor).trim();
  if (after.isNotEmpty) {
    parts.add((isMermaid: false, content: after));
  }
  return parts;
}

class InkMarkdownView extends StatelessWidget {
  const InkMarkdownView({
    super.key,
    required this.data,
    this.baseFontSize = 14.5,
    this.lineHeight = 1.75,
    this.selectable = true,
  });

  final String data;
  final double baseFontSize;
  final double lineHeight;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final style = inkMarkdownStyleSheet(
      context,
      baseFontSize: baseFontSize,
      lineHeight: lineHeight,
    );
    final parts = _splitMermaidBlocks(data);
    if (parts.length == 1 && !parts.first.isMermaid) {
      return _buildMarkdown(parts.first.content, style);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final part in parts)
          if (part.isMermaid)
            InkMermaidDiagram(source: part.content)
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: _buildMarkdown(part.content, style),
            ),
      ],
    );
  }

  Widget _buildMarkdown(String content, MarkdownStyleSheet style) =>
      MarkdownBody(
        data: content,
        selectable: selectable,
        fitContent: false,
        styleSheet: style,
        imageBuilder: (uri, title, alt) => SelectableText(
          '图片：${alt ?? title ?? uri.toString()}',
          style: style.p,
        ),
      );
}

/// Removes lightweight Markdown tokens to render clean preview snippets in lists.
String stripMarkdownSnippet(String source) {
  if (source.trim().isEmpty) return '';
  final withoutMermaid = source.replaceAll(
    RegExp(
      r'^[ \t]*```[ \t]*mermaid[\s\S]*?^[ \t]*```[ \t]*$',
      multiLine: true,
      caseSensitive: false,
    ),
    '[Mermaid 图表]',
  );
  final lines = withoutMermaid
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .map((line) {
        var text = line
            .replaceFirst(RegExp(r'^#{1,6}\s+'), '')
            .replaceFirst(RegExp(r'^>\s*'), '')
            .replaceFirst(RegExp(r'^[-*+]\s+\[[ xX]\]\s+'), '')
            .replaceFirst(RegExp(r'^[-*+]\s+'), '')
            .replaceFirst(RegExp(r'^\d+\.\s+'), '');
        text = text
            .replaceAll(RegExp(r'```[a-zA-Z0-9_-]*'), '')
            .replaceAll('**', '')
            .replaceAll('__', '')
            .replaceAll('~~', '')
            .replaceAll('`', '');
        return text.trim();
      })
      .where((line) => line.isNotEmpty);
  return lines.join(' · ');
}
