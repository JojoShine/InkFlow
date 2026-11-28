import 'package:flutter/widgets.dart';
import '../../app/ink_icons.dart';
import '../works/work_codec.dart';
import '../works/work_models.dart';

enum NoteKind { outline, character, inspiration, world }

/// Display order in the worldbuilding / codex sidebar and filters.
const noteKindDisplayOrder = [
  NoteKind.world,
  NoteKind.character,
  NoteKind.outline,
  NoteKind.inspiration,
];

extension NoteKindMeta on NoteKind {
  String get label => switch (this) {
    NoteKind.world => '世界观',
    NoteKind.character => '角色',
    NoteKind.outline => '大纲',
    NoteKind.inspiration => '灵感',
  };

  String get defaultTitle => switch (this) {
    NoteKind.world => '新世界观',
    NoteKind.character => '新角色',
    NoteKind.outline => '新大纲',
    NoteKind.inspiration => '新灵感',
  };

  String get titleLabel => switch (this) {
    NoteKind.character => '角色名称',
    _ => '$label标题',
  };

  String get titleHint => switch (this) {
    NoteKind.world => '例如：九洲地理与境界体系',
    NoteKind.character => '例如：林晚',
    NoteKind.outline => '例如：第一卷 · 雾起长安',
    NoteKind.inspiration => '例如：雨夜巷口重逢',
  };

  String get bodyLabel => switch (this) {
    NoteKind.world => '设定正文',
    NoteKind.character => '详细设定',
    NoteKind.outline => '情节内容',
    NoteKind.inspiration => '灵感内容',
  };

  String get bodyHint => switch (this) {
    NoteKind.world => '支持 Markdown：记录时代背景、地理势力、力量体系或核心规则…',
    NoteKind.character => '支持 Markdown：记录性格、外貌、经历与人物关系…',
    NoteKind.outline => '支持 Markdown：梳理主线推进、关键转折与伏笔…',
    NoteKind.inspiration => '支持 Markdown：记下一段画面、台词或情节点…',
  };

  IconData get icon => switch (this) {
    NoteKind.world => InkIcons.world,
    NoteKind.character => InkIcons.person,
    NoteKind.outline => InkIcons.outline,
    NoteKind.inspiration => InkIcons.idea,
  };
}

const _absent = Object();

class NoteRecord {
  const NoteRecord({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.summary = '',
    this.parentId,
    this.order = 0,
    this.chapterId,
    this.deletedAt,
  });

  final String id;
  final NoteKind kind;
  final String title;
  final String body;
  final String summary;
  final String? parentId;
  final int order;
  final String? chapterId;
  final DateTime? deletedAt;
  bool get isDeleted => deletedAt != null;

  NoteRecord copyWith({
    String? title,
    String? body,
    String? summary,
    Object? parentId = _absent,
    int? order,
    Object? chapterId = _absent,
    Object? deletedAt = _absent,
  }) => NoteRecord(
    id: id,
    kind: kind,
    title: title ?? this.title,
    body: body ?? this.body,
    summary: summary ?? this.summary,
    order: order ?? this.order,
    parentId: identical(parentId, _absent)
        ? this.parentId
        : parentId as String?,
    chapterId: identical(chapterId, _absent)
        ? this.chapterId
        : chapterId as String?,
    deletedAt: identical(deletedAt, _absent)
        ? this.deletedAt
        : deletedAt as DateTime?,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'body': body,
    'summary': summary,
    'parentId': parentId,
    'order': order,
    'chapterId': chapterId,
    'deletedAt': deletedAt?.toIso8601String(),
  };

  static NoteRecord decode(List<int> bytes) {
    final json = WorkCodec.object(bytes);
    if (!validId(json['id']) ||
        json['title'] is! String ||
        json['body'] is! String ||
        json['summary'] is! String ||
        json['order'] is! int ||
        (json['parentId'] != null && !validId(json['parentId'])) ||
        (json['chapterId'] != null && !validId(json['chapterId']))) {
      throw const FormatException('创作资料格式损坏');
    }
    final kinds = NoteKind.values.where((kind) => kind.name == json['kind']);
    if (kinds.isEmpty) throw const FormatException('未知的创作资料类型');
    return NoteRecord(
      id: json['id'],
      kind: kinds.single,
      title: json['title'],
      body: json['body'],
      summary: json['summary'],
      parentId: json['parentId'],
      chapterId: json['chapterId'],
      order: json['order'],
      deletedAt: WorkCodec.date(json['deletedAt']),
    );
  }
}
