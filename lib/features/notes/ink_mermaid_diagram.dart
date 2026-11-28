import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/ink_icons.dart';
import '../../core/typography.dart';
import '../appearance/theme_presets.dart';

/// Offline, theme-aware Apple-style Mermaid diagram renderer.
/// Supports flowchart/graph, stateDiagram, sequenceDiagram, timeline, and mindmap.
class InkMermaidDiagram extends StatefulWidget {
  const InkMermaidDiagram({super.key, required this.source});

  final String source;

  @override
  State<InkMermaidDiagram> createState() => _InkMermaidDiagramState();
}

class _InkMermaidDiagramState extends State<InkMermaidDiagram> {
  bool _showSource = false;

  @override
  Widget build(BuildContext context) {
    final colors = InkPalette.of(context);
    final parsed = _parseMermaid(widget.source);
    final canRender = parsed != null;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: .52),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.line.withValues(alpha: .78)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: colors.background.withValues(alpha: .75),
              border: Border(
                bottom: BorderSide(color: colors.line.withValues(alpha: .65)),
              ),
            ),
            child: Row(
              children: [
                Icon(InkIcons.codex, size: 12.5, color: colors.accent),
                const SizedBox(width: 6),
                Text(
                  parsed == null ? 'Mermaid' : 'Mermaid · ${parsed.typeLabel}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colors.muted,
                  ),
                ),
                const Spacer(),
                if (canRender)
                  TextButton(
                    key: const ValueKey('mermaid-toggle-source'),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.muted,
                      minimumSize: const Size(0, 24),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: () => setState(() => _showSource = !_showSource),
                    child: Text(_showSource ? '查看图表' : '查看源码'),
                  ),
                IconButton(
                  tooltip: '复制 Mermaid 代码',
                  style: IconButton.styleFrom(
                    minimumSize: const Size(24, 24),
                    fixedSize: const Size(24, 24),
                    padding: EdgeInsets.zero,
                  ),
                  icon: Icon(InkIcons.copy, size: 12.5, color: colors.muted),
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: widget.source)),
                ),
              ],
            ),
          ),
          if (!canRender || _showSource)
            Padding(
              padding: const EdgeInsets.all(14),
              child: SelectableText(
                widget.source.trim(),
                style: TextStyle(
                  fontFamily: inkMonoFontFamily,
                  fontFamilyFallback: inkMonoFontFallback,
                  fontSize: 12.5,
                  height: 1.55,
                  color: colors.ink,
                ),
              ),
            )
          else
            _buildDiagram(context, colors, parsed),
        ],
      ),
    );
  }

  Widget _buildDiagram(
    BuildContext context,
    InkPalette colors,
    _MermaidModel model,
  ) {
    return switch (model) {
      _FlowchartModel flow => _FlowchartCanvas(model: flow, colors: colors),
      _SequenceModel seq => _SequenceCanvas(model: seq, colors: colors),
      _TimelineModel tl => _TimelineCanvas(model: tl, colors: colors),
      _MindmapModel mm => _MindmapCanvas(model: mm, colors: colors),
    };
  }
}

// =============================================================================
// Models & Parser
// =============================================================================

sealed class _MermaidModel {
  String get typeLabel;
}

enum _FlowDirection { lr, rl, td, bt }

enum _NodeShape { rect, round, stadium, diamond, circle, cylinder }

enum _EdgeStyle { solid, dashed, thick, line }

class _FlowNode {
  _FlowNode({
    required this.id,
    required this.label,
    this.shape = _NodeShape.rect,
    this.subgraphId,
  });
  final String id;
  String label;
  _NodeShape shape;
  String? subgraphId;
}

class _FlowEdge {
  const _FlowEdge({
    required this.from,
    required this.to,
    this.label = '',
    this.style = _EdgeStyle.solid,
  });
  final String from;
  final String to;
  final String label;
  final _EdgeStyle style;
}

class _FlowSubgraph {
  const _FlowSubgraph({required this.id, required this.title});
  final String id;
  final String title;
}

class _FlowchartModel extends _MermaidModel {
  _FlowchartModel({
    required this.direction,
    required this.nodes,
    required this.edges,
    required this.subgraphs,
    this.typeLabel = '流程图',
  });
  final _FlowDirection direction;
  final List<_FlowNode> nodes;
  final List<_FlowEdge> edges;
  final List<_FlowSubgraph> subgraphs;
  @override
  final String typeLabel;
}

class _SequenceMessage {
  const _SequenceMessage({
    required this.from,
    required this.to,
    required this.text,
    this.dashed = false,
  });
  final String from;
  final String to;
  final String text;
  final bool dashed;
}

class _SequenceModel extends _MermaidModel {
  _SequenceModel({required this.participants, required this.messages});
  final List<(String id, String label)> participants;
  final List<_SequenceMessage> messages;
  @override
  String get typeLabel => '时序图';
}

class _TimelineEntry {
  const _TimelineEntry({
    required this.period,
    required this.events,
    this.section,
  });
  final String period;
  final List<String> events;
  final String? section;
}

class _TimelineModel extends _MermaidModel {
  _TimelineModel({required this.title, required this.entries});
  final String title;
  final List<_TimelineEntry> entries;
  @override
  String get typeLabel => '时间线';
}

class _MindmapNode {
  _MindmapNode({required this.label, required this.level});
  final String label;
  final int level;
  final List<_MindmapNode> children = [];
}

class _MindmapModel extends _MermaidModel {
  _MindmapModel({required this.root});
  final _MindmapNode root;
  @override
  String get typeLabel => '思维导图';
}

String _cleanLabel(String raw) {
  var text = raw.trim();
  if (text.length >= 2 &&
      ((text.startsWith('"') && text.endsWith('"')) ||
          (text.startsWith("'") && text.endsWith("'")))) {
    text = text.substring(1, text.length - 1);
  }
  text = text
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(r'\n', '\n')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
  return text.trim();
}

_MermaidModel? _parseMermaid(String rawSource) {
  final lines = rawSource
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      .split('\n')
      .map((l) => l.replaceFirst(RegExp(r'%%.*$'), ''))
      .where((l) => l.trim().isNotEmpty)
      .toList();
  if (lines.isEmpty) return null;

  final header = lines.first.trim();
  final lower = header.toLowerCase();
  if (lower.startsWith('flowchart') || lower.startsWith('graph')) {
    return _parseFlowchart(lines);
  }
  if (lower.startsWith('statediagram')) {
    return _parseStateDiagram(lines);
  }
  if (lower.startsWith('sequencediagram')) {
    return _parseSequenceDiagram(lines);
  }
  if (lower.startsWith('timeline')) {
    return _parseTimeline(lines);
  }
  if (lower.startsWith('mindmap')) {
    return _parseMindmap(lines);
  }
  return null;
}

_FlowchartModel? _parseFlowchart(List<String> lines) {
  final headerParts = lines.first.trim().split(RegExp(r'\s+'));
  final dirToken = headerParts.length > 1
      ? headerParts[1].toUpperCase()
      : 'TD';
  final direction = switch (dirToken) {
    'LR' => _FlowDirection.lr,
    'RL' => _FlowDirection.rl,
    'BT' => _FlowDirection.bt,
    _ => _FlowDirection.td,
  };

  final nodeMap = <String, _FlowNode>{};
  final nodeOrder = <String>[];
  final edges = <_FlowEdge>[];
  final subgraphs = <_FlowSubgraph>[];
  final subgraphStack = <String>[];

  _FlowNode upsertNode(
    String id, {
    String? label,
    _NodeShape? shape,
  }) {
    final existing = nodeMap[id];
    if (existing != null) {
      if (label != null && label.isNotEmpty) existing.label = label;
      if (shape != null) existing.shape = shape;
      if (existing.subgraphId == null && subgraphStack.isNotEmpty) {
        existing.subgraphId = subgraphStack.last;
      }
      return existing;
    }
    final node = _FlowNode(
      id: id,
      label: (label != null && label.isNotEmpty) ? label : id,
      shape: shape ?? _NodeShape.rect,
      subgraphId: subgraphStack.isNotEmpty ? subgraphStack.last : null,
    );
    nodeMap[id] = node;
    nodeOrder.add(id);
    return node;
  }

  // Matches an edge operator between two node tokens, optionally with |label|,
  // |"quoted label"|, or `-- label -->` syntax.
  final edgePattern = RegExp(
    r'(?:<)?(?:==+>|-\.-+>|-->|---|==+|-\.-)(?:\|((?:"[^"]*"|[^|])*)\|)?|--\s+([^-\n]+?)\s+-->|-\.\s+([^.\n]+?)\s+\.->',
  );

  for (var i = 1; i < lines.length; i++) {
    final line = lines[i].trim().replaceFirst(RegExp(r';$'), '').trim();
    if (line.isEmpty) continue;
    final lower = line.toLowerCase();
    if (lower.startsWith('style ') ||
        lower.startsWith('classdef ') ||
        lower.startsWith('class ') ||
        lower.startsWith('click ') ||
        lower.startsWith('linkstyle ') ||
        lower.startsWith('direction ')) {
      continue;
    }
    if (lower.startsWith('subgraph ')) {
      final rest = line.substring(9).trim();
      final bracketMatch = RegExp(r'^([A-Za-z0-9_]+)\s*\[(.+)\]$')
          .firstMatch(rest);
      final id = bracketMatch != null
          ? bracketMatch.group(1)!
          : 'sg_${subgraphs.length}';
      final title = bracketMatch != null
          ? _cleanLabel(bracketMatch.group(2)!)
          : _cleanLabel(rest);
      subgraphs.add(_FlowSubgraph(id: id, title: title));
      subgraphStack.add(id);
      continue;
    }
    if (lower == 'end') {
      if (subgraphStack.isNotEmpty) subgraphStack.removeLast();
      continue;
    }

    // Split statement by edge operators outside quotes/brackets.
    final segments = _splitFlowStatement(line, edgePattern);
    if (segments.nodes.isEmpty) continue;

    final parsedIds = <String>[];
    for (final rawNode in segments.nodes) {
      final parsed = _parseNodeToken(rawNode);
      if (parsed == null) continue;
      upsertNode(parsed.$1, label: parsed.$2, shape: parsed.$3);
      parsedIds.add(parsed.$1);
    }

    for (var e = 0; e < segments.edges.length && e + 1 < parsedIds.length; e++) {
      final (label, style) = segments.edges[e];
      edges.add(
        _FlowEdge(
          from: parsedIds[e],
          to: parsedIds[e + 1],
          label: label,
          style: style,
        ),
      );
    }
  }

  if (nodeOrder.isEmpty) return null;
  return _FlowchartModel(
    direction: direction,
    nodes: [for (final id in nodeOrder) nodeMap[id]!],
    edges: edges,
    subgraphs: subgraphs,
  );
}

({List<String> nodes, List<(String, _EdgeStyle)> edges}) _splitFlowStatement(
  String line,
  RegExp edgePattern,
) {
  final nodes = <String>[];
  final edges = <(String, _EdgeStyle)>[];

  // Track quote/bracket depth so arrows inside `"..."` or `[...]` aren't split.
  bool inQuotes = false;
  int bracketDepth = 0;
  final safeMask = List<bool>.filled(line.length, true);
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"' && (i == 0 || line[i - 1] != r'\')) {
      inQuotes = !inQuotes;
      safeMask[i] = false;
      continue;
    }
    if (!inQuotes) {
      if (ch == '[' || ch == '(' || ch == '{') {
        bracketDepth++;
        safeMask[i] = false;
        continue;
      }
      if (ch == ']' || ch == ')' || ch == '}') {
        bracketDepth = math.max(0, bracketDepth - 1);
        safeMask[i] = false;
        continue;
      }
    }
    safeMask[i] = !inQuotes && bracketDepth == 0;
  }

  var cursor = 0;
  for (final match in edgePattern.allMatches(line)) {
    if (match.start < cursor) continue;
    // Check that the arrow operator itself begins outside quotes and node
    // brackets (edge labels inside `|"..."|` may legitimately contain quotes).
    if (!safeMask[match.start]) continue;

    final left = line.substring(cursor, match.start).trim();
    if (left.isNotEmpty) nodes.add(left);

    final token = match.group(0)!;
    final label = _cleanLabel(
      match.group(1) ?? match.group(2) ?? match.group(3) ?? '',
    );
    final style = token.contains('-.')
        ? _EdgeStyle.dashed
        : token.contains('==')
        ? _EdgeStyle.thick
        : token.contains('>')
        ? _EdgeStyle.solid
        : _EdgeStyle.line;
    edges.add((label, style));
    cursor = match.end;
  }

  final tail = line.substring(cursor).trim();
  if (tail.isNotEmpty) nodes.add(tail);
  return (nodes: nodes, edges: edges);
}

(String, String?, _NodeShape?)? _parseNodeToken(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;

  final patterns = <(RegExp, _NodeShape)>[
    (RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\(\((.+)\)\)$'), _NodeShape.circle),
    (
      RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\(\[(.+)\]\)$'),
      _NodeShape.stadium,
    ),
    (
      RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\[\((.+)\)\]$'),
      _NodeShape.cylinder,
    ),
    (RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\{(.+)\}$'), _NodeShape.diamond),
    (RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\[(.+)\]$'), _NodeShape.rect),
    (RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)\((.+)\)$'), _NodeShape.round),
  ];

  for (final (regex, shape) in patterns) {
    final m = regex.firstMatch(text);
    if (m != null) {
      return (m.group(1)!, _cleanLabel(m.group(2)!), shape);
    }
  }

  final bare = RegExp(r'^([A-Za-z0-9_\u4e00-\u9fff-]+)$').firstMatch(text);
  if (bare != null) {
    return (bare.group(1)!, null, null);
  }
  return null;
}

_FlowchartModel? _parseStateDiagram(List<String> lines) {
  final nodeMap = <String, _FlowNode>{};
  final order = <String>[];
  final edges = <_FlowEdge>[];
  var direction = _FlowDirection.td;

  _FlowNode ensure(String rawId) {
    final id = rawId == '[*]' ? '__start_end__' : rawId;
    return nodeMap.putIfAbsent(id, () {
      order.add(id);
      return _FlowNode(
        id: id,
        label: rawId == '[*]' ? '●' : rawId,
        shape: rawId == '[*]' ? _NodeShape.circle : _NodeShape.round,
      );
    });
  }

  for (var i = 1; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.toLowerCase().startsWith('direction lr')) {
      direction = _FlowDirection.lr;
      continue;
    }
    final trans = RegExp(r'^(\[\*\]|[^\s:]+)\s*-->\s*(\[\*\]|[^\s:]+)(?:\s*:\s*(.*))?$')
        .firstMatch(line);
    if (trans != null) {
      final from = ensure(trans.group(1)!);
      final to = ensure(trans.group(2)!);
      edges.add(
        _FlowEdge(
          from: from.id,
          to: to.id,
          label: _cleanLabel(trans.group(3) ?? ''),
        ),
      );
    }
  }
  if (order.isEmpty) return null;
  return _FlowchartModel(
    direction: direction,
    nodes: [for (final id in order) nodeMap[id]!],
    edges: edges,
    subgraphs: const [],
    typeLabel: '状态图',
  );
}

_SequenceModel? _parseSequenceDiagram(List<String> lines) {
  final participants = <String, String>{};
  final order = <String>[];
  final messages = <_SequenceMessage>[];

  void addParticipant(String id, [String? alias]) {
    if (!participants.containsKey(id)) {
      order.add(id);
      participants[id] = alias ?? id;
    } else if (alias != null) {
      participants[id] = alias;
    }
  }

  for (var i = 1; i < lines.length; i++) {
    final line = lines[i].trim();
    final decl = RegExp(
      r'^(?:participant|actor)\s+([^\s]+)(?:\s+as\s+(.+))?$',
      caseSensitive: false,
    ).firstMatch(line);
    if (decl != null) {
      addParticipant(
        decl.group(1)!,
        decl.group(2) != null ? _cleanLabel(decl.group(2)!) : null,
      );
      continue;
    }
    final msg = RegExp(
      r'^([^-\s]+)\s*(--?>>?)\s*([^:\s]+)\s*:\s*(.*)$',
    ).firstMatch(line);
    if (msg != null) {
      final from = msg.group(1)!;
      final arrow = msg.group(2)!;
      final to = msg.group(3)!;
      final text = _cleanLabel(msg.group(4)!);
      addParticipant(from);
      addParticipant(to);
      messages.add(
        _SequenceMessage(
          from: from,
          to: to,
          text: text,
          dashed: arrow.startsWith('--'),
        ),
      );
    }
  }
  if (order.isEmpty) return null;
  return _SequenceModel(
    participants: [for (final id in order) (id, participants[id]!)],
    messages: messages,
  );
}

_TimelineModel? _parseTimeline(List<String> lines) {
  var title = '';
  String? section;
  final entries = <_TimelineEntry>[];
  for (var i = 1; i < lines.length; i++) {
    final line = lines[i].trim();
    final lower = line.toLowerCase();
    if (lower.startsWith('title ')) {
      title = _cleanLabel(line.substring(6));
      continue;
    }
    if (lower.startsWith('section ')) {
      section = _cleanLabel(line.substring(8));
      continue;
    }
    if (line.contains(':')) {
      final parts = line
          .split(':')
          .map(_cleanLabel)
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.isNotEmpty) {
        if (line.startsWith(':') && entries.isNotEmpty) {
          final prev = entries.removeLast();
          entries.add(
            _TimelineEntry(
              period: prev.period,
              events: [...prev.events, ...parts],
              section: prev.section,
            ),
          );
        } else {
          entries.add(
            _TimelineEntry(
              period: parts.first,
              events: parts.skip(1).toList(),
              section: section,
            ),
          );
        }
      }
    }
  }
  if (entries.isEmpty) return null;
  return _TimelineModel(title: title, entries: entries);
}

_MindmapModel? _parseMindmap(List<String> lines) {
  final stack = <_MindmapNode>[];
  _MindmapNode? root;
  for (var i = 1; i < lines.length; i++) {
    final raw = lines[i];
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    final indent = raw.length - raw.trimLeft().length;
    var label = trimmed;
    final shaped = RegExp(
      r'^(?:[A-Za-z0-9_]+)?(?:\(\((.+)\)\)|\(\[(.+)\]\)|\[(.+)\]|\((.+)\))$',
    ).firstMatch(trimmed);
    if (shaped != null) {
      label = _cleanLabel(
        shaped.group(1) ??
            shaped.group(2) ??
            shaped.group(3) ??
            shaped.group(4)!,
      );
    } else {
      label = _cleanLabel(trimmed);
    }
    final node = _MindmapNode(label: label, level: indent);
    if (root == null) {
      root = node;
      stack.add(node);
    } else {
      while (stack.length > 1 && stack.last.level >= indent) {
        stack.removeLast();
      }
      stack.last.children.add(node);
      stack.add(node);
    }
  }
  if (root == null) return null;
  return _MindmapModel(root: root);
}

// =============================================================================
// Shared Horizontal Scrollable Viewport (Scrollbar + Mouse Drag Support)
// =============================================================================

class _MermaidScrollArea extends StatefulWidget {
  const _MermaidScrollArea({
    required this.child,
    required this.colors,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 22),
  });

  final Widget child;
  final InkPalette colors;
  final EdgeInsets padding;

  @override
  State<_MermaidScrollArea> createState() => _MermaidScrollAreaState();
}

class _MermaidScrollAreaState extends State<_MermaidScrollArea> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        scrollbars: false,
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
      ),
      child: RawScrollbar(
        controller: _controller,
        thumbVisibility: true,
        interactive: true,
        thickness: 6,
        radius: const Radius.circular(3),
        mainAxisMargin: 10,
        crossAxisMargin: 5,
        thumbColor: widget.colors.muted.withValues(alpha: .38),
        scrollbarOrientation: ScrollbarOrientation.bottom,
        child: SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
  }
}

// =============================================================================
// Flowchart Auto-Layout & Painter
// =============================================================================

class _FlowchartCanvas extends StatelessWidget {
  const _FlowchartCanvas({required this.model, required this.colors});
  final _FlowchartModel model;
  final InkPalette colors;

  @override
  Widget build(BuildContext context) {
    final layout = _computeFlowLayout(model, colors);
    return _MermaidScrollArea(
      colors: colors,
      child: SizedBox(
        width: layout.size.width,
        height: layout.size.height,
        child: CustomPaint(
          painter: _FlowchartPainter(
            model: model,
            layout: layout,
            colors: colors,
            isDark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    );
  }
}

class _FlowLayout {
  const _FlowLayout({
    required this.size,
    required this.rects,
    required this.painters,
    required this.subgraphRects,
  });
  final Size size;
  final Map<String, Rect> rects;
  final Map<String, TextPainter> painters;
  final Map<String, Rect> subgraphRects;
}

_FlowLayout _computeFlowLayout(_FlowchartModel model, InkPalette colors) {
  final isHorizontal =
      model.direction == _FlowDirection.lr ||
      model.direction == _FlowDirection.rl;
  final reversed =
      model.direction == _FlowDirection.rl ||
      model.direction == _FlowDirection.bt;

  // Measure every node label accurately with TextPainter.
  final painters = <String, TextPainter>{};
  final nodeSizes = <String, Size>{};
  final textStyle = TextStyle(
    fontFamily: inkUiFontFamily,
    fontFamilyFallback: inkUiFontFallback,
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: colors.ink,
  );
  for (final node in model.nodes) {
    final tp = TextPainter(
      text: TextSpan(text: node.label, style: textStyle),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 230);
    painters[node.id] = tp;
    final padX = node.shape == _NodeShape.diamond ? 34.0 : 28.0;
    final padY = node.shape == _NodeShape.diamond ? 24.0 : 18.0;
    if (node.shape == _NodeShape.circle && node.label == '●') {
      nodeSizes[node.id] = const Size(26, 26);
    } else {
      nodeSizes[node.id] = Size(
        math.max(76.0, tp.width + padX),
        math.max(38.0, tp.height + padY),
      );
    }
  }

  // Compute DAG layers via longest-path BFS (safe against cycles).
  final layer = <String, int>{for (final n in model.nodes) n.id: 0};
  final inDegree = <String, int>{for (final n in model.nodes) n.id: 0};
  final adj = <String, List<String>>{for (final n in model.nodes) n.id: []};
  for (final edge in model.edges) {
    if (edge.from == edge.to) continue;
    if (!layer.containsKey(edge.from) || !layer.containsKey(edge.to)) continue;
    adj[edge.from]!.add(edge.to);
    inDegree[edge.to] = (inDegree[edge.to] ?? 0) + 1;
  }

  final queue = <String>[
    for (final n in model.nodes)
      if (inDegree[n.id] == 0) n.id,
  ];
  final processed = <String>{};
  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    if (!processed.add(current)) continue;
    for (final next in adj[current]!) {
      layer[next] = math.max(layer[next]!, layer[current]! + 1);
      inDegree[next] = inDegree[next]! - 1;
      if (inDegree[next] == 0) queue.add(next);
    }
  }
  // Handle any remaining cycle nodes cleanly.
  for (final edge in model.edges) {
    if (!processed.contains(edge.to) &&
        layer.containsKey(edge.from) &&
        layer.containsKey(edge.to) &&
        edge.from != edge.to) {
      if (layer[edge.to]! <= layer[edge.from]!) {
        layer[edge.to] = layer[edge.from]! + 1;
      }
    }
  }

  final maxLayer = layer.values.fold(0, math.max);
  final columns = List.generate(maxLayer + 1, (_) => <_FlowNode>[]);
  for (final node in model.nodes) {
    final idx = reversed ? maxLayer - layer[node.id]! : layer[node.id]!;
    columns[idx].add(node);
  }

  final maxEdgeLabelWidth = model.edges.fold<double>(0, (maxW, edge) {
    if (edge.label.isEmpty) return maxW;
    final lp = TextPainter(
      text: TextSpan(
        text: edge.label,
        style: TextStyle(
          fontFamily: inkUiFontFamily,
          fontFamilyFallback: inkUiFontFallback,
          fontSize: 11,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 160);
    return math.max(maxW, lp.width + 24);
  });
  final mainGap = isHorizontal
      ? math.max(52.0, maxEdgeLabelWidth + 26.0)
      : (model.edges.any((e) => e.label.isNotEmpty) ? 60.0 : 48.0);
  const crossGap = 20.0;
  const margin = 10.0;
  final rects = <String, Rect>{};

  if (isHorizontal) {
    final colWidths = [
      for (final col in columns)
        col.fold<double>(0, (m, n) => math.max(m, nodeSizes[n.id]!.width)),
    ];
    final colHeights = [
      for (final col in columns)
        col.isEmpty
            ? 0.0
            : col.fold<double>(0, (s, n) => s + nodeSizes[n.id]!.height) +
                  crossGap * (col.length - 1),
    ];
    final totalHeight = math.max(60.0, colHeights.fold(0.0, math.max));
    var x = margin;
    for (var c = 0; c < columns.length; c++) {
      final col = columns[c];
      var y = margin + (totalHeight - colHeights[c]) / 2;
      for (final node in col) {
        final sz = nodeSizes[node.id]!;
        final dx = (colWidths[c] - sz.width) / 2;
        rects[node.id] = Rect.fromLTWH(x + dx, y, sz.width, sz.height);
        y += sz.height + crossGap;
      }
      x += colWidths[c] + mainGap;
    }
    final totalWidth = math.max(120.0, x - mainGap + margin);
    return _finalizeSubgraphs(
      model,
      Size(totalWidth, totalHeight + margin * 2),
      rects,
      painters,
    );
  } else {
    final rowHeights = [
      for (final row in columns)
        row.fold<double>(0, (m, n) => math.max(m, nodeSizes[n.id]!.height)),
    ];
    final rowWidths = [
      for (final row in columns)
        row.isEmpty
            ? 0.0
            : row.fold<double>(0, (s, n) => s + nodeSizes[n.id]!.width) +
                  crossGap * (row.length - 1),
    ];
    final totalWidth = math.max(140.0, rowWidths.fold(0.0, math.max));
    var y = margin;
    for (var r = 0; r < columns.length; r++) {
      final row = columns[r];
      var x = margin + (totalWidth - rowWidths[r]) / 2;
      for (final node in row) {
        final sz = nodeSizes[node.id]!;
        final dy = (rowHeights[r] - sz.height) / 2;
        rects[node.id] = Rect.fromLTWH(x, y + dy, sz.width, sz.height);
        x += sz.width + crossGap;
      }
      y += rowHeights[r] + mainGap;
    }
    final totalHeight = math.max(60.0, y - mainGap + margin);
    return _finalizeSubgraphs(
      model,
      Size(totalWidth + margin * 2, totalHeight),
      rects,
      painters,
    );
  }
}

_FlowLayout _finalizeSubgraphs(
  _FlowchartModel model,
  Size size,
  Map<String, Rect> rects,
  Map<String, TextPainter> painters,
) {
  final sgRects = <String, Rect>{};
  for (final sg in model.subgraphs) {
    Rect? bounds;
    for (final node in model.nodes.where((n) => n.subgraphId == sg.id)) {
      final r = rects[node.id];
      if (r == null) continue;
      bounds = bounds == null ? r : bounds.expandToInclude(r);
    }
    if (bounds != null) {
      sgRects[sg.id] = Rect.fromLTRB(
        math.max(2, bounds.left - 12),
        math.max(2, bounds.top - 26),
        bounds.right + 12,
        bounds.bottom + 12,
      );
    }
  }
  return _FlowLayout(
    size: size,
    rects: rects,
    painters: painters,
    subgraphRects: sgRects,
  );
}

class _FlowchartPainter extends CustomPainter {
  const _FlowchartPainter({
    required this.model,
    required this.layout,
    required this.colors,
    required this.isDark,
  });

  final _FlowchartModel model;
  final _FlowLayout layout;
  final InkPalette colors;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final isHorizontal =
        model.direction == _FlowDirection.lr ||
        model.direction == _FlowDirection.rl;

    // 1. Subgraphs
    for (final sg in model.subgraphs) {
      final rect = layout.subgraphRects[sg.id];
      if (rect == null) continue;
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(12));
      canvas.drawRRect(
        rrect,
        Paint()..color = colors.selection.withValues(alpha: isDark ? .16 : .22),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colors.line.withValues(alpha: .85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final titlePainter = TextPainter(
        text: TextSpan(
          text: sg.title,
          style: TextStyle(
            fontFamily: inkUiFontFamily,
            fontFamilyFallback: inkUiFontFallback,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colors.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - 16);
      titlePainter.paint(canvas, Offset(rect.left + 10, rect.top + 6));
    }

    // 2. Edges
    for (final edge in model.edges) {
      final from = layout.rects[edge.from];
      final to = layout.rects[edge.to];
      if (from == null || to == null) continue;

      late Offset start;
      late Offset end;
      late Offset c1;
      late Offset c2;
      if (isHorizontal) {
        final forward = to.center.dx >= from.center.dx;
        start = Offset(forward ? from.right : from.left, from.center.dy);
        end = Offset(forward ? to.left : to.right, to.center.dy);
        final midX = (start.dx + end.dx) / 2;
        c1 = Offset(midX, start.dy);
        c2 = Offset(midX, end.dy);
      } else {
        final forward = to.center.dy >= from.center.dy;
        start = Offset(from.center.dx, forward ? from.bottom : from.top);
        end = Offset(to.center.dx, forward ? to.top : to.bottom);
        final midY = (start.dy + end.dy) / 2;
        c1 = Offset(start.dx, midY);
        c2 = Offset(end.dx, midY);
      }

      final path = Path()
        ..moveTo(start.dx, start.dy)
        ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);

      final paint = Paint()
        ..color = colors.accent.withValues(alpha: .72)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = edge.style == _EdgeStyle.thick ? 2.2 : 1.4;

      if (edge.style == _EdgeStyle.dashed) {
        _drawDashedPath(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
      }

      if (edge.style != _EdgeStyle.line) {
        final angle = math.atan2(end.dy - c2.dy, end.dx - c2.dx);
        _drawArrowhead(canvas, end, angle, colors.accent.withValues(alpha: .82));
      }

      if (edge.label.isNotEmpty) {
        final mid = Offset(
          (start.dx + end.dx) / 2,
          (start.dy + end.dy) / 2,
        );
        final lp = TextPainter(
          text: TextSpan(
            text: edge.label,
            style: TextStyle(
              fontFamily: inkUiFontFamily,
              fontFamilyFallback: inkUiFontFallback,
              fontSize: 11,
              color: colors.muted,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 140);
        final badge = Rect.fromCenter(
          center: mid,
          width: lp.width + 12,
          height: lp.height + 6,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badge, const Radius.circular(6)),
          Paint()..color = colors.paper,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badge, const Radius.circular(6)),
          Paint()
            ..color = colors.line.withValues(alpha: .8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8,
        );
        lp.paint(canvas, Offset(badge.left + 6, badge.top + 3));
      }
    }

    // 3. Nodes
    for (final node in model.nodes) {
      final rect = layout.rects[node.id]!;
      final fill = Paint()..color = colors.paper;
      final stroke = Paint()
        ..color = colors.accent.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;

      if (!isDark) {
        final shadowPaint = Paint()
          ..color = Colors.black.withValues(alpha: .045)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.shift(const Offset(0, 1.5)),
            const Radius.circular(10),
          ),
          shadowPaint,
        );
      }

      switch (node.shape) {
        case _NodeShape.diamond:
          final p = Path()
            ..moveTo(rect.center.dx, rect.top)
            ..lineTo(rect.right, rect.center.dy)
            ..lineTo(rect.center.dx, rect.bottom)
            ..lineTo(rect.left, rect.center.dy)
            ..close();
          canvas.drawPath(p, fill);
          canvas.drawPath(p, stroke);
        case _NodeShape.circle:
          canvas.drawOval(rect, fill);
          canvas.drawOval(rect, stroke);
        case _NodeShape.stadium:
          final rrect = RRect.fromRectAndRadius(
            rect,
            Radius.circular(rect.height / 2),
          );
          canvas.drawRRect(rrect, fill);
          canvas.drawRRect(rrect, stroke);
        case _NodeShape.round:
          final rrect = RRect.fromRectAndRadius(
            rect,
            const Radius.circular(14),
          );
          canvas.drawRRect(rrect, fill);
          canvas.drawRRect(rrect, stroke);
        case _NodeShape.rect:
        case _NodeShape.cylinder:
          final rrect = RRect.fromRectAndRadius(
            rect,
            const Radius.circular(10),
          );
          canvas.drawRRect(rrect, fill);
          canvas.drawRRect(rrect, stroke);
      }

      final tp = layout.painters[node.id]!;
      tp.paint(
        canvas,
        Offset(
          rect.left + (rect.width - tp.width) / 2,
          rect.top + (rect.height - tp.height) / 2,
        ),
      );
    }
  }

  void _drawArrowhead(Canvas canvas, Offset tip, double angle, Color color) {
    const len = 7.5;
    const spread = 0.48;
    final p1 = Offset(
      tip.dx - len * math.cos(angle - spread),
      tip.dy - len * math.sin(angle - spread),
    );
    final p2 = Offset(
      tip.dx - len * math.cos(angle + spread),
      tip.dy - len * math.sin(angle + spread),
    );
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + 5, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_FlowchartPainter oldDelegate) =>
      oldDelegate.model != model ||
      oldDelegate.colors != colors ||
      oldDelegate.isDark != isDark;
}

// =============================================================================
// Sequence, Timeline & Mindmap Renderers
// =============================================================================

class _SequenceCanvas extends StatelessWidget {
  const _SequenceCanvas({required this.model, required this.colors});
  final _SequenceModel model;
  final InkPalette colors;

  @override
  Widget build(BuildContext context) {
    const colWidth = 152.0;
    const rowHeight = 46.0;
    final width = math.max(260.0, model.participants.length * colWidth + 32);
    final height = 74.0 + model.messages.length * rowHeight + 24;
    return _MermaidScrollArea(
      colors: colors,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _SequencePainter(model: model, colors: colors),
        ),
      ),
    );
  }
}

class _SequencePainter extends CustomPainter {
  const _SequencePainter({required this.model, required this.colors});
  final _SequenceModel model;
  final InkPalette colors;

  @override
  void paint(Canvas canvas, Size size) {
    const colWidth = 152.0;
    const rowHeight = 46.0;
    final xs = <String, double>{};

    for (var i = 0; i < model.participants.length; i++) {
      final (id, label) = model.participants[i];
      final cx = 16 + colWidth * i + colWidth / 2;
      xs[id] = cx;
      final rect = Rect.fromCenter(
        center: Offset(cx, 24),
        width: colWidth - 24,
        height: 32,
      );
      final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(8));
      canvas.drawRRect(rrect, Paint()..color = colors.paper);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colors.accent.withValues(alpha: .55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontFamily: inkUiFontFamily,
            fontFamilyFallback: inkUiFontFallback,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: colors.ink,
          ),
        ),
        textAlign: TextAlign.center,
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - 12);
      tp.paint(
        canvas,
        Offset(cx - tp.width / 2, rect.center.dy - tp.height / 2),
      );

      // Dashed lifeline
      final linePaint = Paint()
        ..color = colors.line
        ..strokeWidth = 1;
      for (var y = rect.bottom + 4; y < size.height - 12; y += 8) {
        canvas.drawLine(
          Offset(cx, y),
          Offset(cx, math.min(y + 4, size.height - 12)),
          linePaint,
        );
      }
    }

    for (var i = 0; i < model.messages.length; i++) {
      final m = model.messages[i];
      final x1 = xs[m.from]!;
      final x2 = xs[m.to]!;
      final y = 74.0 + i * rowHeight;
      final paint = Paint()
        ..color = colors.accent.withValues(alpha: .8)
        ..strokeWidth = 1.3;
      if (m.dashed) {
        final left = math.min(x1, x2), right = math.max(x1, x2);
        for (var x = left; x < right; x += 8) {
          canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, right), y), paint);
        }
      } else {
        canvas.drawLine(Offset(x1, y), Offset(x2, y), paint);
      }
      final dir = x2 >= x1 ? 1.0 : -1.0;
      final arrow = Path()
        ..moveTo(x2, y)
        ..lineTo(x2 - dir * 7, y - 4)
        ..lineTo(x2 - dir * 7, y + 4)
        ..close();
      canvas.drawPath(arrow, Paint()..color = colors.accent);

      final tp = TextPainter(
        text: TextSpan(
          text: m.text,
          style: TextStyle(
            fontFamily: inkUiFontFamily,
            fontFamilyFallback: inkUiFontFallback,
            fontSize: 12,
            color: colors.ink,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(80, (x2 - x1).abs() - 16));
      tp.paint(canvas, Offset((x1 + x2) / 2 - tp.width / 2, y - tp.height - 5));
    }
  }

  @override
  bool shouldRepaint(_SequencePainter oldDelegate) =>
      oldDelegate.model != model || oldDelegate.colors != colors;
}

class _TimelineCanvas extends StatelessWidget {
  const _TimelineCanvas({required this.model, required this.colors});
  final _TimelineModel model;
  final InkPalette colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.title.isNotEmpty) ...[
            Text(
              model.title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colors.ink,
              ),
            ),
            const SizedBox(height: 12),
          ],
          for (var i = 0; i < model.entries.length; i++) ...[
            if (model.entries[i].section != null &&
                (i == 0 ||
                    model.entries[i - 1].section != model.entries[i].section))
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 10, bottom: 6),
                child: Text(
                  model.entries[i].section!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.accent,
                  ),
                ),
              ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 20,
                    child: Column(
                      children: [
                        const SizedBox(height: 6),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: colors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        if (i < model.entries.length - 1)
                          Expanded(
                            child: Container(
                              width: 1.2,
                              color: colors.line,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: colors.paper,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: colors.line.withValues(alpha: .75),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              model.entries[i].period,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: colors.accent,
                              ),
                            ),
                            for (final ev in model.entries[i].events)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  ev,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.ink,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MindmapCanvas extends StatelessWidget {
  const _MindmapCanvas({required this.model, required this.colors});
  final _MindmapModel model;
  final InkPalette colors;

  Widget _branch(_MindmapNode node, int depth) {
    final isRoot = depth == 0;
    return Padding(
      padding: EdgeInsets.only(left: isRoot ? 0 : 18, top: isRoot ? 0 : 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isRoot ? 14 : 11,
              vertical: isRoot ? 8 : 6,
            ),
            decoration: BoxDecoration(
              color: isRoot
                  ? colors.selection.withValues(alpha: .78)
                  : colors.paper,
              borderRadius: BorderRadius.circular(isRoot ? 10 : 8),
              border: Border.all(
                color: isRoot
                    ? colors.accent.withValues(alpha: .65)
                    : colors.line.withValues(alpha: .8),
              ),
            ),
            child: Text(
              node.label,
              style: TextStyle(
                fontSize: isRoot ? 13.5 : 12.5,
                fontWeight: isRoot ? FontWeight.w500 : FontWeight.w400,
                color: colors.ink,
              ),
            ),
          ),
          if (node.children.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(left: 12, top: 2),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color: colors.accent.withValues(alpha: .35),
                    width: 1.2,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final child in node.children) _branch(child, depth + 1),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => _MermaidScrollArea(
    colors: colors,
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
    child: _branch(model.root, 0),
  );
}
