import 'dart:convert';

enum BlogRegion {
  global('global', 'Global (全局)'),
  cn('cn', 'CN (China)'),
  us('us', 'US (United States)'),
  eu('eu', 'EU (Europe)'),
  jp('jp', 'JP (Japan)'),
  hk('hk', 'HK (Hong Kong)'),
  tw('tw', 'TW (Taiwan)');

  final String code;
  final String displayName;

  const BlogRegion(this.code, this.displayName);

  static BlogRegion fromCode(String code) {
    return values.firstWhere(
      (r) => r.code == code,
      orElse: () => BlogRegion.global,
    );
  }
}

class AdminUser {
  AdminUser({
    required this.id,
    required this.username,
    required this.email,
    required this.roleName,
  });
  final int id;
  final String username;
  final String email;
  final String roleName;
}

class PostListResult {
  PostListResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });
  final List<PostItem> items;
  final int total;
  final int page;
  final int pageSize;
}

class PostItem {
  PostItem({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.visibility,
    required this.renderType,
    required this.editorType,
    required this.aiSummaryStatus,
    required this.version,
    this.categoryId,
    this.categoryIds = const [],
    this.userId,
    this.userName,
    this.authorName,
    this.allowComment = true,
    this.tagIds = const [],
    this.visibilityRegions = const [],
    required this.publishedRevisionNumber,
    required this.hasPublishedRevision,
    this.publishedAt,
    this.createdAt,
    this.updatedAt,
    this.articleMode = 0,
    this.publishIp,
    this.publishLocation,
  });
  final int id;
  final String slug;
  final Map<String, String> title;
  final int status;
  final int visibility;
  final int renderType;
  final int editorType;
  final int aiSummaryStatus;
  final int version;
  final int? categoryId;
  final List<int> categoryIds;
  final int? userId;
  final String? userName;
  final String? authorName;
  final bool allowComment;
  final List<int> tagIds;
  final List<String> visibilityRegions;
  final int publishedRevisionNumber;
  final bool hasPublishedRevision;
  final DateTime? publishedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int articleMode;
  final String? publishIp;
  final String? publishLocation;

  String get zhTitle =>
      title['zh-cn'] ?? (title.isEmpty ? '' : title.values.first);

  String get statusText => status == 0
      ? 'Draft'
      : (status == 1 ? 'Published' : (status == 2 ? 'Archived' : 'Unknown'));
  String get renderTypeText => postRenderTypeText(renderType);

  String get visibilityText => visibility == 0
      ? 'Public'
      : (visibility == 1
            ? 'Private'
            : (visibility == 2 ? 'Protected' : 'Unknown'));

  factory PostItem.fromMap(Map<String, dynamic> map) {
    return PostItem(
      id: toInt(map['id']) ?? 0,
      slug: map['slug']?.toString() ?? '',
      title: toStringMap(map['title']),
      status: toInt(map['status']) ?? 0,
      visibility: toInt(map['visibility']) ?? 0,
      renderType: toInt(map['renderType']) ?? 0,
      editorType: toInt(map['editorType']) ?? 0,
      aiSummaryStatus: toInt(map['aiSummaryStatus']) ?? 0,
      version: toInt(map['version']) ?? 0,
      categoryId: toInt(map['categoryId']),
      categoryIds: (asDynamicList(map['categoryIds']) ?? [])
          .map((e) => toInt(e) ?? 0)
          .where((id) => id > 0)
          .toList(),
      userId: toInt(map['userId']),
      userName: map['userName']?.toString(),
      authorName: map['authorName']?.toString(),
      allowComment: map['allowComment'] == null
          ? true
          : map['allowComment'] == true,
      tagIds: (asDynamicList(map['tagIds']) ?? [])
          .map((e) => toInt(e) ?? 0)
          .where((id) => id > 0)
          .toList(),
      visibilityRegions: toStringList(map['visibilityRegions']) ?? [],
      publishedRevisionNumber: toInt(map['publishedRevisionNumber']) ?? 0,
      hasPublishedRevision: map['hasPublishedRevision'] == true,
      publishedAt: map['publishedAt'] == null
          ? null
          : DateTime.tryParse(map['publishedAt'].toString()),
      createdAt: map['createdAt'] == null
          ? null
          : DateTime.tryParse(map['createdAt'].toString()),
      updatedAt: map['updatedAt'] == null
          ? null
          : DateTime.tryParse(map['updatedAt'].toString()),
      articleMode: toInt(map['articleMode']) ?? 0,
      publishIp: map['publishIp']?.toString(),
      publishLocation: map['publishLocation']?.toString(),
    );
  }
}

class PostDetail {
  PostDetail({
    required this.id,
    required this.slug,
    required this.title,
    required this.summary,
    required this.aiSummary,
    required this.contentMarkdown,
    this.contentBlocks,
    this.tutorialLevelDefs,
    required this.status,
    required this.visibility,
    this.password,
    this.seoTitle,
    this.seoDescription,
    this.seoKeywords,
    required this.hasPassword,
    required this.renderType,
    required this.editorType,
    required this.aiSummaryStatus,
    required this.currentRevisionNumber,
    required this.version,
    this.categoryId,
    this.categoryIds = const [],
    this.userId,
    this.userName,
    this.authorName,
    this.allowComment = true,
    this.tagIds = const [],
    this.visibilityRegions = const [],
    this.contentDeclarations = const [],
    this.repostPolicyCode = RepostPolicyItem.defaultCode,
    this.pointsPrice,
    this.freeLines,
    required this.publishedRevisionNumber,
    required this.hasPublishedRevision,
    this.publishedAt,
    this.createdAt,
    this.updatedAt,
    this.articleMode = 0,
    this.tutorialMeta,
    this.resourceMeta,
    this.coverMeta,
    this.publishIp,
    this.publishLocation,
  });

  final int id;
  final String slug;
  final Map<String, String> title;
  final Map<String, String> summary;
  final Map<String, String> aiSummary;
  final Map<String, String> contentMarkdown;
  final Map<String, List<TutorialBlock>>? contentBlocks;
  final List<TutorialLevelDef>? tutorialLevelDefs;
  final int status;
  final int visibility;
  final String? password;
  final String? seoTitle;
  final String? seoDescription;
  final String? seoKeywords;
  final bool hasPassword;
  final int renderType;
  final int editorType;
  final int aiSummaryStatus;
  final int currentRevisionNumber;
  final int version;
  final int? categoryId;
  final List<int> categoryIds;
  final int? userId;
  final String? userName;
  final String? authorName;
  final bool allowComment;
  final List<int> tagIds;
  final List<String> visibilityRegions;
  final List<String> contentDeclarations;
  final String repostPolicyCode;
  final int? pointsPrice;
  final int? freeLines;
  final int publishedRevisionNumber;
  final bool hasPublishedRevision;
  final DateTime? publishedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int articleMode;
  final Map<String, dynamic>? tutorialMeta;
  final Map<String, dynamic>? resourceMeta;
  final Map<String, dynamic>? coverMeta;
  final String? publishIp;
  final String? publishLocation;

  String get zhTitle =>
      title['zh-cn'] ?? (title.isEmpty ? '' : title.values.first);

  String get zhSummary =>
      summary['zh-cn'] ?? (summary.isEmpty ? '' : summary.values.first);

  String get zhContent =>
      contentMarkdown['zh-cn'] ??
      (contentMarkdown.isEmpty ? '' : contentMarkdown.values.first);

  String get zhAiSummary =>
      aiSummary['zh-cn'] ?? (aiSummary.isEmpty ? '' : aiSummary.values.first);

  factory PostDetail.fromMap(Map<String, dynamic> map) {
    final declarations = toStringList(map['contentDeclarations']) ?? [];
    return PostDetail(
      id: toInt(map['id']) ?? 0,
      slug: map['slug']?.toString() ?? '',
      title: toStringMap(map['title']),
      summary: toStringMap(map['summary']),
      aiSummary: toStringMap(map['aiSummary']),
      contentMarkdown: toStringMap(map['contentMarkdown']),
      contentBlocks: _parseContentBlocks(map['contentBlocks']),
      tutorialLevelDefs: _parseTutorialLevelDefs(map['tutorialLevelDefs']),
      status: toInt(map['status']) ?? 0,
      visibility: toInt(map['visibility']) ?? 0,
      password: map['password']?.toString(),
      seoTitle: map['seoTitle']?.toString(),
      seoDescription: map['seoDescription']?.toString(),
      seoKeywords: map['seoKeywords']?.toString(),
      hasPassword: map['hasPassword'] == true,
      renderType: toInt(map['renderType']) ?? 0,
      editorType: toInt(map['editorType']) ?? 0,
      aiSummaryStatus: toInt(map['aiSummaryStatus']) ?? 0,
      currentRevisionNumber: toInt(map['currentRevisionNumber']) ?? 0,
      version: toInt(map['version']) ?? 0,
      categoryId: toInt(map['categoryId']),
      categoryIds: (asDynamicList(map['categoryIds']) ?? [])
          .map((e) => toInt(e) ?? 0)
          .where((id) => id > 0)
          .toList(),
      userId: toInt(map['userId']),
      userName: map['userName']?.toString(),
      authorName: map['authorName']?.toString(),
      allowComment: map['allowComment'] == null
          ? true
          : map['allowComment'] == true,
      tagIds: (asDynamicList(map['tagIds']) ?? [])
          .map((e) => toInt(e) ?? 0)
          .where((id) => id > 0)
          .toList(),
      visibilityRegions: toStringList(map['visibilityRegions']) ?? [],
      contentDeclarations: declarations,
      repostPolicyCode: _repostPolicyCodeOrDefault(
        map['repostPolicyCode'],
        declarations,
      ),
      pointsPrice: toInt(map['pointsPrice']),
      freeLines: toInt(map['freeLines']),
      publishedRevisionNumber: toInt(map['publishedRevisionNumber']) ?? 0,
      hasPublishedRevision: map['hasPublishedRevision'] == true,
      publishedAt: parseDate(map['publishedAt']),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
      articleMode: toInt(map['articleMode']) ?? 0,
      tutorialMeta: map['tutorialMeta'] is Map
          ? Map<String, dynamic>.from(map['tutorialMeta'] as Map)
          : null,
      resourceMeta: map['resourceMeta'] is Map
          ? Map<String, dynamic>.from(map['resourceMeta'] as Map)
          : null,
      coverMeta: map['coverMeta'] is Map
          ? Map<String, dynamic>.from(map['coverMeta'] as Map)
          : null,
      publishIp: map['publishIp']?.toString(),
      publishLocation: map['publishLocation']?.toString(),
    );
  }
}

class RepostPolicyItem {
  const RepostPolicyItem({
    required this.code,
    required this.name,
    required this.nameEn,
    this.licenseUrl,
    required this.requiresApplication,
    required this.summary,
    required this.summaryEn,
    required this.conditions,
    required this.conditionsEn,
  });

  static const defaultCode = 'REQUEST_REQUIRED';

  final String code;
  final String name;
  final String nameEn;
  final String? licenseUrl;
  final bool requiresApplication;
  final String summary;
  final String summaryEn;
  final List<String> conditions;
  final List<String> conditionsEn;

  factory RepostPolicyItem.fromMap(Map<String, dynamic> map) {
    return RepostPolicyItem(
      code: map['code']?.toString() ?? defaultCode,
      name: map['name']?.toString() ?? '',
      nameEn: map['nameEn']?.toString() ?? map['name']?.toString() ?? '',
      licenseUrl: map['licenseUrl']?.toString(),
      requiresApplication: map['requiresApplication'] == true,
      summary: map['summary']?.toString() ?? '',
      summaryEn:
          map['summaryEn']?.toString() ?? map['summary']?.toString() ?? '',
      conditions: toStringList(map['conditions']) ?? const [],
      conditionsEn:
          toStringList(map['conditionsEn']) ??
          toStringList(map['conditions']) ??
          const [],
    );
  }
}

String _repostPolicyCodeOrDefault(
  dynamic value, [
  List<String> contentDeclarations = const [],
]) {
  final code = value?.toString().trim() ?? '';
  if (code.isNotEmpty) return code;
  if (contentDeclarations.contains('CC_BY_NC_4_0')) {
    return 'CC_BY_NC_4_0';
  }
  return RepostPolicyItem.defaultCode;
}

class PostTranslationResult {
  const PostTranslationResult({
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.title,
    required this.summary,
    required this.contentMarkdown,
    this.slug = '',
  });

  final String sourceLanguage;
  final String targetLanguage;
  final String title;
  final String summary;
  final String contentMarkdown;
  final String slug;

  factory PostTranslationResult.fromMap(Map<String, dynamic> map) {
    return PostTranslationResult(
      sourceLanguage: map['sourceLanguage']?.toString() ?? '',
      targetLanguage: map['targetLanguage']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      summary: map['summary']?.toString() ?? '',
      contentMarkdown: map['contentMarkdown']?.toString() ?? '',
      slug: map['slug']?.toString() ?? '',
    );
  }
}

class PostRevisionItem {
  PostRevisionItem({
    required this.id,
    required this.revisionNumber,
    required this.title,
    required this.editorType,
    this.createdBy,
    required this.createdByName,
    required this.isPublishedRevision,
    required this.createdAt,
  });

  final int id;
  final int revisionNumber;
  final Map<String, String> title;
  final int editorType;
  final int? createdBy;
  final String createdByName;
  final bool isPublishedRevision;
  final DateTime createdAt;

  String get zhTitle =>
      title['zh-cn'] ?? (title.isEmpty ? '' : title.values.first);

  factory PostRevisionItem.fromMap(Map<String, dynamic> map) {
    return PostRevisionItem(
      id: toInt(map['id']) ?? 0,
      revisionNumber: toInt(map['revisionNumber']) ?? 0,
      title: toStringMap(map['title']),
      editorType: toInt(map['editorType']) ?? 0,
      createdBy: toInt(map['createdBy']),
      createdByName: map['createdByName']?.toString() ?? '',
      isPublishedRevision: map['isPublishedRevision'] == true,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }
}

class PostPreviewLink {
  PostPreviewLink({
    required this.token,
    required this.previewPath,
    required this.previewUrl,
    this.expiresAt,
  });

  final String token;
  final String previewPath;
  final String previewUrl;
  final DateTime? expiresAt;
}

class PostEditRequest {
  PostEditRequest({
    required this.slug,
    required this.title,
    required this.summary,
    required this.aiSummary,
    required this.contentMarkdown,
    this.contentBlocks,
    this.tutorialLevelDefs,
    required this.status,
    required this.visibility,
    this.password,
    this.seoTitle,
    this.seoDescription,
    this.seoKeywords,
    required this.renderType,
    required this.editorType,
    required this.aiSummaryStatus,
    required this.version,
    this.categoryId,
    this.categoryIds = const [],
    this.tagIds = const [],
    this.visibilityRegions = const [],
    this.contentDeclarations = const [],
    this.repostPolicyCode = RepostPolicyItem.defaultCode,
    this.pointsPrice,
    this.freeLines,
    this.force = false,
    this.articleMode = 0,
    this.tutorialMeta,
    this.resourceMeta,
    this.coverMeta,
    this.userId,
    this.authorName,
    this.allowComment,
    this.publishedAt,
  });

  final String slug;
  final Map<String, String> title;
  final Map<String, String> summary;
  final Map<String, String> aiSummary;
  final Map<String, String> contentMarkdown;
  final Map<String, List<TutorialBlock>>? contentBlocks;
  final List<TutorialLevelDef>? tutorialLevelDefs;
  final int status;
  final int visibility;
  final String? password;
  final String? seoTitle;
  final String? seoDescription;
  final String? seoKeywords;
  final int renderType;
  final int editorType;
  final int aiSummaryStatus;
  final int version;
  final bool force;
  final int? categoryId;
  final List<int> categoryIds;
  final List<int> tagIds;
  final List<String> visibilityRegions;
  final List<String> contentDeclarations;
  final String repostPolicyCode;
  final int? pointsPrice;
  final int? freeLines;
  final int articleMode;
  final Map<String, dynamic>? tutorialMeta;
  final Map<String, dynamic>? resourceMeta;
  final Map<String, dynamic>? coverMeta;
  final int? userId;
  final String? authorName;
  final bool? allowComment;
  final DateTime? publishedAt;

  Map<String, dynamic> toCreateBody() {
    return {
      'slug': slug,
      'title': title,
      'summary': summary,
      'aiSummary': aiSummary,
      'contentMarkdown': contentMarkdown,
      if (contentBlocks != null) 'contentBlocks': _blocksToJson(contentBlocks!),
      if (tutorialLevelDefs != null)
        'tutorialLevelDefs': tutorialLevelDefs!.map((e) => e.toJson()).toList(),
      'status': status,
      'visibility': visibility,
      if (password != null) 'password': password,
      if (seoTitle != null) 'seoTitle': seoTitle,
      if (seoDescription != null) 'seoDescription': seoDescription,
      if (seoKeywords != null) 'seoKeywords': seoKeywords,
      'renderType': renderType,
      'editorType': editorType,
      'aiSummaryStatus': aiSummaryStatus,
      'categoryId': categoryId,
      'categoryIds': categoryIds,
      'tagIds': tagIds,
      'visibilityRegions': visibilityRegions,
      'contentDeclarations': contentDeclarations,
      'repostPolicyCode': repostPolicyCode,
      if (pointsPrice != null) 'pointsPrice': pointsPrice,
      if (freeLines != null) 'freeLines': freeLines,
      'articleMode': articleMode,
      if (tutorialMeta != null) 'tutorialMeta': tutorialMeta,
      if (resourceMeta != null) 'resourceMeta': resourceMeta,
      if (coverMeta != null) 'coverMeta': coverMeta,
      if (userId != null) 'userId': userId,
      if (authorName != null) 'authorName': authorName,
      if (allowComment != null) 'allowComment': allowComment,
      if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
    };
  }

  Map<String, dynamic> toUpdateBody() {
    return {
      'slug': slug,
      'title': title,
      'summary': summary,
      'aiSummary': aiSummary,
      'contentMarkdown': contentMarkdown,
      if (contentBlocks != null) 'contentBlocks': _blocksToJson(contentBlocks!),
      if (tutorialLevelDefs != null)
        'tutorialLevelDefs': tutorialLevelDefs!.map((e) => e.toJson()).toList(),
      'status': status,
      'visibility': visibility,
      if (password != null) 'password': password,
      if (seoTitle != null) 'seoTitle': seoTitle,
      if (seoDescription != null) 'seoDescription': seoDescription,
      if (seoKeywords != null) 'seoKeywords': seoKeywords,
      'renderType': renderType,
      'editorType': editorType,
      'aiSummaryStatus': aiSummaryStatus,
      'version': version,
      if (force) 'force': true,
      'categoryId': categoryId,
      'categoryIds': categoryIds,
      'tagIds': tagIds,
      'visibilityRegions': visibilityRegions,
      'contentDeclarations': contentDeclarations,
      'repostPolicyCode': repostPolicyCode,
      if (pointsPrice != null) 'pointsPrice': pointsPrice,
      if (freeLines != null) 'freeLines': freeLines,
      'articleMode': articleMode,
      if (tutorialMeta != null) 'tutorialMeta': tutorialMeta,
      if (resourceMeta != null) 'resourceMeta': resourceMeta,
      if (coverMeta != null) 'coverMeta': coverMeta,
      if (userId != null) 'userId': userId,
      if (authorName != null) 'authorName': authorName,
      if (allowComment != null) 'allowComment': allowComment,
      if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
    };
  }

  PostEditRequest copyWith({
    int? version,
    int? categoryId,
    List<int>? categoryIds,
    List<int>? tagIds,
    String? password,
    String? repostPolicyCode,
    bool? force,
    int? articleMode,
    Map<String, dynamic>? tutorialMeta,
    Map<String, dynamic>? resourceMeta,
    Map<String, dynamic>? coverMeta,
    int? userId,
    String? authorName,
    bool? allowComment,
    DateTime? publishedAt,
  }) {
    return PostEditRequest(
      slug: slug,
      title: title,
      summary: summary,
      aiSummary: aiSummary,
      contentMarkdown: contentMarkdown,
      contentBlocks: contentBlocks,
      tutorialLevelDefs: tutorialLevelDefs,
      status: status,
      visibility: visibility,
      password: password ?? this.password,
      seoTitle: seoTitle,
      seoDescription: seoDescription,
      seoKeywords: seoKeywords,
      renderType: renderType,
      editorType: editorType,
      aiSummaryStatus: aiSummaryStatus,
      version: version ?? this.version,
      categoryId: categoryId ?? this.categoryId,
      categoryIds: categoryIds ?? this.categoryIds,
      tagIds: tagIds ?? this.tagIds,
      visibilityRegions: visibilityRegions,
      contentDeclarations: contentDeclarations,
      repostPolicyCode: repostPolicyCode ?? this.repostPolicyCode,
      pointsPrice: pointsPrice,
      freeLines: freeLines,
      force: force ?? this.force,
      articleMode: articleMode ?? this.articleMode,
      tutorialMeta: tutorialMeta ?? this.tutorialMeta,
      resourceMeta: resourceMeta ?? this.resourceMeta,
      coverMeta: coverMeta ?? this.coverMeta,
      userId: userId ?? this.userId,
      authorName: authorName ?? this.authorName,
      allowComment: allowComment ?? this.allowComment,
      publishedAt: publishedAt ?? this.publishedAt,
    );
  }
}

class PostQuickEditRequest {
  PostQuickEditRequest({
    this.slug,
    this.title,
    this.status,
    this.visibility,
    this.visibilityRegions,
    this.password,
    this.categoryId,
    this.categoryIds,
    this.tagIds,
    this.authorName,
    this.userId,
    this.publishedAt,
    this.articleMode,
    this.allowComment,
    required this.version,
  });

  final String? slug;
  final Map<String, String>? title;
  final int? status;
  final int? visibility;
  final List<String>? visibilityRegions;
  final String? password;
  final int? categoryId;
  final List<int>? categoryIds;
  final List<int>? tagIds;
  final String? authorName;
  final int? userId;
  final DateTime? publishedAt;
  final int? articleMode;
  final bool? allowComment;
  final int version;

  Map<String, dynamic> toJson() {
    return {
      if (slug != null) 'slug': slug,
      if (title != null) 'title': title,
      if (status != null) 'status': status,
      if (visibility != null) 'visibility': visibility,
      if (visibilityRegions != null) 'visibilityRegions': visibilityRegions,
      if (password != null) 'password': password,
      if (categoryId != null) 'categoryId': categoryId,
      if (categoryIds != null) 'categoryIds': categoryIds,
      if (tagIds != null) 'tagIds': tagIds,
      if (authorName != null) 'authorName': authorName,
      if (userId != null) 'userId': userId,
      if (publishedAt != null) 'publishedAt': publishedAt!.toIso8601String(),
      if (articleMode != null) 'articleMode': articleMode,
      if (allowComment != null) 'allowComment': allowComment,
      'version': version,
    };
  }
}

String postRenderTypeText(int renderType) {
  switch (renderType) {
    case 0:
      return 'Markdown (旧版/Retired)';
    case 1:
      return 'HTML';
    case 2:
      return 'Vditor (Retired)';
    case 3:
      return 'V Builder (Retired)';
    case 4:
      return 'Gutenberg (Retired)';
    case 5:
      return 'Quill (Retired)';
    case 6:
      return 'Markdown+';
    case 7:
      return 'Tutorial Block';
    default:
      return 'Unknown';
  }
}

class TutorialBlock {
  TutorialBlock({required this.type, this.level, this.data, this.children});

  final String type;
  final int? level;
  final Map<String, dynamic>? data;
  final List<TutorialBlock>? children;

  factory TutorialBlock.fromMap(Map<String, dynamic> map) {
    return TutorialBlock(
      type: map['type']?.toString() ?? 'p',
      level: toInt(map['level']),
      data: map['data'] as Map<String, dynamic>?,
      children: (asDynamicList(
        map['children'],
      ))?.map((e) => TutorialBlock.fromMap(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      if (level != null) 'level': level,
      if (data != null) 'data': data,
      if (children != null)
        'children': children!.map((e) => e.toJson()).toList(),
    };
  }
}

class TutorialLevelDef {
  TutorialLevelDef({required this.level, required this.name, this.color});

  final int level;
  final String name;
  final String? color;

  factory TutorialLevelDef.fromMap(Map<String, dynamic> map) {
    return TutorialLevelDef(
      level: toInt(map['level']) ?? 0,
      name: map['name']?.toString() ?? '',
      color: map['color']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {'level': level, 'name': name, if (color != null) 'color': color};
  }
}

Map<String, List<TutorialBlock>>? _parseContentBlocks(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value.map((k, v) {
      final list =
          asDynamicList(v)
              ?.map((e) => TutorialBlock.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [];
      return MapEntry(k, list);
    });
  }
  return null;
}

List<TutorialLevelDef>? _parseTutorialLevelDefs(dynamic value) {
  return asDynamicList(
    value,
  )?.map((e) => TutorialLevelDef.fromMap(e as Map<String, dynamic>)).toList();
}

Map<String, dynamic> _blocksToJson(Map<String, List<TutorialBlock>> blocks) {
  return blocks.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()));
}

Map<String, String> toStringMap(Object? value) {
  if (value is Map<String, String>) return value;
  if (value is Map) return value.map((k, v) => MapEntry('$k', '${v ?? ''}'));
  return {};
}

Map<String, dynamic> toDynamicMap(Object? value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return {};
}

class AiProviderConfig {
  AiProviderConfig({
    required this.id,
    required this.type,
    required this.name,
    required this.provider,
    required this.enabled,
    this.endpoint,
    this.model,
    this.rateLimitPerMinute,
    this.concurrencyLimit,
    this.apiKey,
    this.config,
    this.updatedAt,
  });

  final int id;
  final String type;
  final String name;
  final String provider;
  final bool enabled;
  final String? endpoint;
  final String? model;
  final int? rateLimitPerMinute;
  final int? concurrencyLimit;
  final String? apiKey;
  final String? config;
  final DateTime? updatedAt;

  AiProviderConfig copyWith({
    int? id,
    String? type,
    String? name,
    String? provider,
    bool? enabled,
    String? endpoint,
    String? model,
    int? rateLimitPerMinute,
    int? concurrencyLimit,
    String? apiKey,
    String? config,
    DateTime? updatedAt,
  }) {
    return AiProviderConfig(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      provider: provider ?? this.provider,
      enabled: enabled ?? this.enabled,
      endpoint: endpoint ?? this.endpoint,
      model: model ?? this.model,
      rateLimitPerMinute: rateLimitPerMinute ?? this.rateLimitPerMinute,
      concurrencyLimit: concurrencyLimit ?? this.concurrencyLimit,
      apiKey: apiKey ?? this.apiKey,
      config: config ?? this.config,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AiProviderConfig.fromMap(Map<String, dynamic> map) {
    return AiProviderConfig(
      id: toInt(map['id']) ?? 0,
      type: map['type']?.toString() ?? 'PROVIDER',
      name: map['name']?.toString() ?? '',
      provider: map['provider']?.toString() ?? '',
      enabled: toBool(map['enabled']) ?? false,
      endpoint: map['endpoint']?.toString(),
      model: map['model']?.toString(),
      rateLimitPerMinute: toInt(map['rateLimitPerMinute']),
      concurrencyLimit: toInt(map['concurrencyLimit']),
      apiKey: map['apiKey']?.toString(),
      config: map['config']?.toString(),
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString())
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiProviderConfig &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class AiProviderConfigUpdateRequest {
  AiProviderConfigUpdateRequest({
    required this.type,
    required this.name,
    required this.provider,
    required this.enabled,
    this.endpoint,
    this.model,
    this.rateLimitPerMinute,
    this.concurrencyLimit,
    this.apiKey,
    this.config,
  });

  final String type;
  final String name;
  final String provider;
  final bool enabled;
  final String? endpoint;
  final String? model;
  final int? rateLimitPerMinute;
  final int? concurrencyLimit;
  final String? apiKey;
  final String? config;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{
      'type': type,
      'name': name,
      'provider': provider,
      'enabled': enabled,
    };
    if (endpoint != null) {
      payload['endpoint'] = endpoint;
    }
    if (model != null) {
      payload['model'] = model;
    }
    if (rateLimitPerMinute != null) {
      payload['rateLimitPerMinute'] = rateLimitPerMinute;
    }
    if (concurrencyLimit != null) {
      payload['concurrencyLimit'] = concurrencyLimit;
    }
    if (apiKey != null) {
      payload['apiKey'] = apiKey;
    }
    if (config != null) {
      payload['config'] = config;
    }
    return payload;
  }
}

class AiUsageSummary {
  AiUsageSummary({
    required this.totalRequests,
    required this.successRequests,
    required this.failedRequests,
    required this.promptTokens,
    required this.completionTokens,
    required this.totalTokens,
    required this.providers,
    required this.features,
    required this.dailyStats,
  });

  final int totalRequests;
  final int successRequests;
  final int failedRequests;
  final int promptTokens;
  final int completionTokens;
  final int totalTokens;
  final List<AiProviderUsageStat> providers;
  final List<AiFeatureUsageStat> features;
  final List<AiDailyUsageStat> dailyStats;

  factory AiUsageSummary.fromJson(Map<String, dynamic> json) {
    return AiUsageSummary(
      totalRequests: json['totalRequests'] as int? ?? 0,
      successRequests: json['successRequests'] as int? ?? 0,
      failedRequests: json['failedRequests'] as int? ?? 0,
      promptTokens: json['promptTokens'] as int? ?? 0,
      completionTokens: json['completionTokens'] as int? ?? 0,
      totalTokens: json['totalTokens'] as int? ?? 0,
      providers: (json['providers'] as List<dynamic>? ?? [])
          .map((e) => AiProviderUsageStat.fromJson(e as Map<String, dynamic>))
          .toList(),
      features: (json['features'] as List<dynamic>? ?? [])
          .map((e) => AiFeatureUsageStat.fromJson(e as Map<String, dynamic>))
          .toList(),
      dailyStats: (json['dailyStats'] as List<dynamic>? ?? [])
          .map((e) => AiDailyUsageStat.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AiProviderUsageStat {
  AiProviderUsageStat({
    this.providerConfigId,
    required this.providerName,
    required this.providerType,
    this.model,
    required this.requests,
    required this.successRequests,
    required this.failedRequests,
    required this.promptTokens,
    required this.completionTokens,
    required this.totalTokens,
    this.lastUsedAt,
  });

  final int? providerConfigId;
  final String providerName;
  final String providerType;
  final String? model;
  final int requests;
  final int successRequests;
  final int failedRequests;
  final int promptTokens;
  final int completionTokens;
  final int totalTokens;
  final DateTime? lastUsedAt;

  factory AiProviderUsageStat.fromJson(Map<String, dynamic> json) {
    return AiProviderUsageStat(
      providerConfigId: json['providerConfigId'] as int?,
      providerName: json['providerName'] as String? ?? '',
      providerType: json['providerType'] as String? ?? '',
      model: json['model'] as String?,
      requests: json['requests'] as int? ?? 0,
      successRequests: json['successRequests'] as int? ?? 0,
      failedRequests: json['failedRequests'] as int? ?? 0,
      promptTokens: json['promptTokens'] as int? ?? 0,
      completionTokens: json['completionTokens'] as int? ?? 0,
      totalTokens: json['totalTokens'] as int? ?? 0,
      lastUsedAt: json['lastUsedAt'] != null
          ? DateTime.tryParse(json['lastUsedAt'].toString())
          : null,
    );
  }
}

class AiFeatureUsageStat {
  AiFeatureUsageStat({
    required this.feature,
    required this.requests,
    required this.promptTokens,
    required this.completionTokens,
    required this.totalTokens,
  });

  final String feature;
  final int requests;
  final int promptTokens;
  final int completionTokens;
  final int totalTokens;

  factory AiFeatureUsageStat.fromJson(Map<String, dynamic> json) {
    return AiFeatureUsageStat(
      feature: json['feature'] as String? ?? '',
      requests: json['requests'] as int? ?? 0,
      promptTokens: json['promptTokens'] as int? ?? 0,
      completionTokens: json['completionTokens'] as int? ?? 0,
      totalTokens: json['totalTokens'] as int? ?? 0,
    );
  }
}

class AiDailyUsageStat {
  AiDailyUsageStat({
    required this.date,
    required this.requests,
    required this.totalTokens,
  });

  final String date;
  final int requests;
  final int totalTokens;

  factory AiDailyUsageStat.fromJson(Map<String, dynamic> json) {
    return AiDailyUsageStat(
      date: json['date'] as String? ?? '',
      requests: json['requests'] as int? ?? 0,
      totalTokens: json['totalTokens'] as int? ?? 0,
    );
  }
}

class PageResult<T> {
  PageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });
  final List<T> items;
  final int total;
  final int page;
  final int pageSize;

  factory PageResult.fromMap(
    Map<String, dynamic> map,
    T Function(Map<String, dynamic>) converter,
  ) {
    final list =
        asDynamicList(
          map['items'],
        )?.map((e) => converter(toDynamicMap(e))).toList() ??
        [];
    return PageResult(
      items: list,
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? list.length,
    );
  }
}

class UserListItem {
  UserListItem({
    required this.id,
    required this.username,
    required this.email,
    required this.avatar,
    this.nickname,
    this.phone,
    required this.roleName,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.pointsBalance,
    this.lastLoginIp,
    this.lastLoginLocation,
    this.lastLoginAt,
  });

  final int id;
  final String username;
  final String email;
  final String avatar;
  final String? nickname;
  final String? phone;
  final String roleName;
  final int status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int? pointsBalance;
  final String? lastLoginIp;
  final String? lastLoginLocation;
  final DateTime? lastLoginAt;

  String get statusText => userStatusText(status);

  factory UserListItem.fromMap(Map<String, dynamic> map) {
    final statusValue = map['status'];
    int statusInt = 0;

    // 更详细地处理 status 值的各种可能类型
    if (statusValue != null) {
      if (statusValue is int) {
        statusInt = statusValue;
      } else if (statusValue is num) {
        statusInt = statusValue.toInt();
      } else if (statusValue is String) {
        statusInt = int.tryParse(statusValue) ?? 0;
      } else {
        // 尝试将其转换为字符串再解析
        try {
          statusInt = int.tryParse(statusValue.toString()) ?? 0;
        } catch (e) {
          statusInt = 0;
        }
      }
    }

    return UserListItem(
      id: toInt(map['id']) ?? 0,
      username: map['username']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      avatar:
          map['avatar']?.toString() ?? 'https://ui-avatars.com/api/?name=User',
      nickname: map['nickname']?.toString(),
      phone: map['phone']?.toString(),
      roleName: map['roleName']?.toString() ?? '',
      status: statusInt,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      updatedAt: parseDate(map['updatedAt']) ?? DateTime.now(),
      pointsBalance: toInt(map['pointsBalance']),
      lastLoginIp: map['lastLoginIp']?.toString(),
      lastLoginLocation: map['lastLoginLocation']?.toString(),
      lastLoginAt: parseDate(map['lastLoginAt']),
    );
  }
}

String userStatusText(int status) {
  // 使用 if-else 而不是 switch，确保正确匹配 int 值
  if (status == 1) {
    return 'Active';
  } else if (status == 0) {
    return 'Disabled';
  } else if (status == 2) {
    return 'Locked';
  } else {
    return 'Unknown ($status)';
  }
}

class PermissionRoleItem {
  PermissionRoleItem({
    required this.name,
    required this.displayName,
    required this.description,
    required this.canUpload,
    required this.allowedMimeTypes,
    this.maxSingleUploadBytes,
    this.maxTotalUploadBytes,
    this.createdAt,
    this.updatedAt,
  });

  final String name;
  final String displayName;
  final String description;
  final bool canUpload;
  final List<String> allowedMimeTypes;
  final int? maxSingleUploadBytes;
  final int? maxTotalUploadBytes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory PermissionRoleItem.fromMap(Map<String, dynamic> map) {
    final raw = asDynamicList(map['allowedMimeTypes']);
    return PermissionRoleItem(
      name: map['name']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      canUpload: toBool(map['canUpload']) ?? false,
      allowedMimeTypes:
          raw
              ?.map((e) => e?.toString() ?? '')
              .where((value) => value.isNotEmpty)
              .toList() ??
          [],
      maxSingleUploadBytes: toInt(map['maxSingleUploadBytes']),
      maxTotalUploadBytes: toInt(map['maxTotalUploadBytes']),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
    );
  }
}

class PermissionRoleRequest {
  PermissionRoleRequest({
    this.name,
    required this.displayName,
    required this.description,
    required this.canUpload,
    required this.allowedMimeTypes,
    this.maxSingleUploadBytes,
    this.maxTotalUploadBytes,
  });

  final String? name;
  final String displayName;
  final String description;
  final bool canUpload;
  final List<String> allowedMimeTypes;
  final int? maxSingleUploadBytes;
  final int? maxTotalUploadBytes;

  Map<String, dynamic> toCreateJson() {
    final payload = _basePayload();
    if (name != null) {
      payload['name'] = name;
    }
    return payload;
  }

  Map<String, dynamic> toUpdateJson() {
    return _basePayload();
  }

  Map<String, dynamic> _basePayload() {
    return {
      'displayName': displayName,
      'description': description,
      'canUpload': canUpload,
      'allowedMimeTypes': allowedMimeTypes,
      if (maxSingleUploadBytes != null)
        'maxSingleUploadBytes': maxSingleUploadBytes,
      if (maxTotalUploadBytes != null)
        'maxTotalUploadBytes': maxTotalUploadBytes,
    };
  }
}

class MediaReference {
  MediaReference({
    required this.postId,
    required this.postSlug,
    required this.postTitle,
    required this.usageType,
    required this.referencedAt,
  });

  final int postId;
  final String postSlug;
  final String postTitle;
  final int usageType;
  final DateTime referencedAt;

  factory MediaReference.fromMap(Map<String, dynamic> map) {
    return MediaReference(
      postId: toInt(map['postId']) ?? 0,
      postSlug: map['postSlug']?.toString() ?? '',
      postTitle: map['postTitle']?.toString() ?? '',
      usageType: toInt(map['usageType']) ?? 0,
      referencedAt: parseDate(map['referencedAt']) ?? DateTime.now(),
    );
  }
}

class MediaItem {
  MediaItem({
    required this.id,
    required this.storageKey,
    required this.url,
    this.thumbnailUrl,
    this.previewUrl,
    required this.requiresManualOriginal,
    required this.fileName,
    required this.mimeType,
    required this.size,
    required this.mediaType,
    this.width,
    this.height,
    this.uploadedBy,
    this.uploadedByName,
    required this.createdAt,
    required this.referenced,
    required this.references,
    this.visibilityRegions = const [],
    this.hiddenRegions = const [],
    this.syncStorageClasses = const [],
    this.skipStorageClasses = const [],
    this.storageClasses = const {},
    this.metadata = const {},
    this.processingStatus,
    this.processingProgress,
    this.processingError,
    this.virusScanStatus = 'NOT_SCANNED',
    this.virusScannedAt,
    this.virusScanMessage,
  });

  final int id;
  final String storageKey;
  final String url;
  final String? thumbnailUrl;
  final String? previewUrl;
  final bool requiresManualOriginal;
  final String fileName;
  final String mimeType;
  final int? size;
  final int mediaType;
  final int? width;
  final int? height;
  final int? uploadedBy;
  final String? uploadedByName;
  final DateTime createdAt;
  final bool referenced;
  final List<MediaReference> references;
  final List<String> visibilityRegions;
  final List<String> hiddenRegions;
  final List<String> syncStorageClasses;
  final List<String> skipStorageClasses;
  final Map<String, dynamic> storageClasses;
  final Map<String, dynamic> metadata;
  final String? processingStatus;
  final int? processingProgress;
  final String? processingError;
  final String virusScanStatus;
  final DateTime? virusScannedAt;
  final String? virusScanMessage;

  bool get isImage => mimeType.toLowerCase().startsWith('image/');

  bool get isAudio => mimeType.toLowerCase().startsWith('audio/');

  bool get isVideo => mimeType.toLowerCase().startsWith('video/');

  String? get coverUrl {
    final value = metadata['coverUrl'];
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  // Private post references deliberately omit all public image variants.
  bool get needsAuthorizedPreview =>
      isImage &&
      referenced &&
      processingStatus == 'COMPLETED' &&
      url.trim().isEmpty &&
      (previewUrl?.trim().isEmpty ?? true) &&
      (thumbnailUrl?.trim().isEmpty ?? true);

  factory MediaItem.fromMap(Map<String, dynamic> map) {
    final refList =
        asDynamicList(
          map['references'],
        )?.map((e) => MediaReference.fromMap(toStringMap(e))).toList() ??
        [];
    return MediaItem(
      processingStatus: map['processingStatus']?.toString(),
      processingProgress: toInt(map['processingProgress']),
      processingError: map['processingError']?.toString(),
      virusScanStatus: map['virusScanStatus']?.toString() ?? 'NOT_SCANNED',
      virusScannedAt: parseDate(map['virusScannedAt']),
      virusScanMessage: map['virusScanMessage']?.toString(),
      id: toInt(map['id']) ?? 0,
      storageKey: map['storageKey']?.toString() ?? '',
      url: map['url']?.toString() ?? '',
      thumbnailUrl: map['thumbnailUrl']?.toString(),
      previewUrl: map['previewUrl']?.toString(),
      requiresManualOriginal: toBool(map['requiresManualOriginal']) ?? false,
      fileName: map['fileName']?.toString() ?? '',
      mimeType: map['mimeType']?.toString() ?? '',
      size: toInt(map['size']),
      mediaType: toInt(map['mediaType']) ?? 0,
      width: toInt(map['width']),
      height: toInt(map['height']),
      uploadedBy: toInt(map['uploadedBy']),
      uploadedByName: map['uploadedByName']?.toString(),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      referenced: toBool(map['referenced']) ?? false,
      references: refList,
      visibilityRegions: toStringList(map['visibilityRegions']) ?? [],
      hiddenRegions: toStringList(map['hiddenRegions']) ?? [],
      syncStorageClasses: toStringList(map['syncStorageClasses']) ?? [],
      skipStorageClasses: toStringList(map['skipStorageClasses']) ?? [],
      storageClasses: map['storageClasses'] is Map
          ? Map<String, dynamic>.from(map['storageClasses'] as Map)
          : {},
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'])
          : {},
    );
  }
}

class MediaUploadSession {
  const MediaUploadSession({
    required this.uploadId,
    required this.chunkSize,
    required this.chunkCount,
    required this.totalSize,
    required this.uploadedChunks,
  });

  final String uploadId;
  final int chunkSize;
  final int chunkCount;
  final int totalSize;
  final List<int> uploadedChunks;

  factory MediaUploadSession.fromMap(Map<String, dynamic> map) {
    final rawChunks = map['uploadedChunks'];
    return MediaUploadSession(
      uploadId: map['uploadId']?.toString() ?? '',
      chunkSize: toInt(map['chunkSize']) ?? 0,
      chunkCount: toInt(map['chunkCount']) ?? 0,
      totalSize: toInt(map['totalSize']) ?? 0,
      uploadedChunks: rawChunks is List
          ? rawChunks.whereType<num>().map((item) => item.toInt()).toList()
          : const <int>[],
    );
  }
}

class MediaListResult {
  MediaListResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<MediaItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory MediaListResult.fromMap(Map<String, dynamic> map) {
    final rawItems = asDynamicList(map['items']);
    final List<MediaItem> items = [];
    if (rawItems != null) {
      for (int i = 0; i < rawItems.length; i++) {
        final raw = rawItems[i];
        if (raw is Map<String, dynamic>) {
          items.add(MediaItem.fromMap(raw));
        } else if (raw is Map) {
          items.add(MediaItem.fromMap(Map<String, dynamic>.from(raw)));
        }
      }
    }
    return MediaListResult(
      items: items,
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? items.length,
    );
  }
}

class MediaScanResult {
  MediaScanResult({
    required this.postsScanned,
    required this.referencesCreated,
    required this.unreferenced,
  });

  final int postsScanned;
  final int referencesCreated;
  final int unreferenced;

  factory MediaScanResult.fromMap(Map<String, dynamic> map) {
    return MediaScanResult(
      postsScanned: toInt(map['postsScanned']) ?? 0,
      referencesCreated: toInt(map['referencesCreated']) ?? 0,
      unreferenced: toInt(map['unreferenced']) ?? 0,
    );
  }
}

class CategoryItem {
  CategoryItem({
    required this.id,
    this.parentId,
    required this.slug,
    required this.name,
    this.description,
    required this.path,
    required this.createdAt,
    this.postCount = 0,
  });

  final int id;
  final int? parentId;
  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;
  final String path;
  final DateTime createdAt;
  final int postCount;

  String get zhName => name['zh-cn'] ?? (name.isEmpty ? '' : name.values.first);

  String get zhDescription =>
      description?['zh-cn'] ??
      (description == null || description!.isEmpty
          ? ''
          : description!.values.first);

  String get displayName => zhName.isEmpty ? slug : zhName;

  factory CategoryItem.fromMap(Map<String, dynamic> map) {
    return CategoryItem(
      id: toInt(map['id']) ?? 0,
      parentId: toInt(map['parentId']),
      slug: map['slug']?.toString() ?? '',
      name: toStringMap(map['name']),
      description: map['description'] != null
          ? toStringMap(map['description'])
          : null,
      path: map['path']?.toString() ?? '',
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      postCount: toInt(map['postCount']) ?? 0,
    );
  }
}

class CategoryCreateRequest {
  CategoryCreateRequest({
    this.parentId,
    required this.slug,
    required this.name,
    this.description,
  });

  final int? parentId;
  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{'slug': slug, 'name': name};
    if (parentId != null) {
      payload['parentId'] = parentId;
    }
    if (description != null) {
      payload['description'] = description;
    }
    return payload;
  }
}

class CategoryUpdateRequest {
  CategoryUpdateRequest({
    this.parentId,
    required this.slug,
    required this.name,
    this.description,
  });

  final int? parentId;
  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{'slug': slug, 'name': name};
    if (parentId != null) {
      payload['parentId'] = parentId;
    }
    if (description != null) {
      payload['description'] = description;
    }
    return payload;
  }
}

class TagItem {
  TagItem({
    required this.id,
    required this.slug,
    required this.name,
    this.description,
    required this.createdAt,
    this.postCount = 0,
  });

  final int id;
  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;
  final DateTime createdAt;
  final int postCount;

  String get zhName => name['zh-cn'] ?? (name.isEmpty ? '' : name.values.first);

  String get zhDescription =>
      description?['zh-cn'] ??
      (description == null || description!.isEmpty
          ? ''
          : description!.values.first);

  String get displayName => zhName.isEmpty ? slug : zhName;

  factory TagItem.fromMap(Map<String, dynamic> map) {
    return TagItem(
      id: toInt(map['id']) ?? 0,
      slug: map['slug']?.toString() ?? '',
      name: toStringMap(map['name']),
      description: map['description'] != null
          ? toStringMap(map['description'])
          : null,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      postCount: toInt(map['postCount']) ?? 0,
    );
  }
}

class TagCreateRequest {
  TagCreateRequest({required this.slug, required this.name, this.description});

  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{'slug': slug, 'name': name};
    if (description != null) {
      payload['description'] = description;
    }
    return payload;
  }
}

class TagUpdateRequest {
  TagUpdateRequest({required this.slug, required this.name, this.description});

  final String slug;
  final Map<String, String> name;
  final Map<String, String>? description;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{'slug': slug, 'name': name};
    if (description != null) {
      payload['description'] = description;
    }
    return payload;
  }
}

class CategoryTreeNode {
  CategoryTreeNode({
    required this.category,
    required this.children,
    required this.posts,
    this.isLoading = false,
    this.isExpanded = false,
    this.page = 1,
    this.total = 0,
  });

  final CategoryItem category;
  final List<CategoryTreeNode> children;
  final List<PostItem> posts;
  final bool isLoading;
  final bool isExpanded;
  final int page;
  final int total;

  CategoryTreeNode copyWith({
    List<CategoryTreeNode>? children,
    List<PostItem>? posts,
    bool? isLoading,
    bool? isExpanded,
    int? page,
    int? total,
  }) {
    return CategoryTreeNode(
      category: category,
      children: children ?? this.children,
      posts: posts ?? this.posts,
      isLoading: isLoading ?? this.isLoading,
      isExpanded: isExpanded ?? this.isExpanded,
      page: page ?? this.page,
      total: total ?? this.total,
    );
  }

  factory CategoryTreeNode.fromCategory(CategoryItem category) {
    return CategoryTreeNode(
      category: category,
      children: [],
      posts: [],
      isLoading: false,
      isExpanded: false,
      page: 1,
      total: 0,
    );
  }
}

class SystemSetting {
  SystemSetting({
    required this.id,
    required this.configKey,
    required this.configValue,
    required this.configType,
    required this.groupName,
    required this.uiSchema,
    this.description,
    required this.version,
    required this.isFrozen,
    this.settingLevel = 'NORMAL',
    this.requiresVerification = false,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String configKey;
  final dynamic configValue;
  final String configType;
  final String groupName;
  final UISchema uiSchema;
  final String? description;
  final int version;
  final bool isFrozen;
  final String settingLevel;
  final bool requiresVerification;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isCritical =>
      settingLevel.toUpperCase() == 'CRITICAL' || requiresVerification;

  factory SystemSetting.fromMap(Map<String, dynamic> map) {
    return SystemSetting(
      id: toInt(map['id']) ?? 0,
      configKey: map['configKey']?.toString() ?? '',
      configValue: map['configValue'],
      configType: map['configType']?.toString() ?? 'string',
      groupName: map['groupName']?.toString() ?? 'general',
      uiSchema: UISchema.fromMap(
        map['uiSchema'] is Map
            ? Map<String, dynamic>.from(map['uiSchema'] as Map)
            : {},
      ),
      description: map['description']?.toString(),
      version: toInt(map['version']) ?? 1,
      isFrozen: toBool(map['isFrozen']) ?? false,
      settingLevel: map['settingLevel']?.toString() ?? 'NORMAL',
      requiresVerification:
          toBool(map['requiresVerification']) ??
          (map['settingLevel']?.toString().toUpperCase() == 'CRITICAL'),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
    );
  }
}

class UISchema {
  UISchema({required this.type, required this.fields});

  final String type;
  final List<UISchemaField> fields;

  factory UISchema.fromMap(Map<String, dynamic> map) {
    return UISchema(
      type: map['type']?.toString() ?? 'object',
      fields: (asDynamicList(map['fields']) ?? [])
          .map(
            (e) => UISchemaField.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }
}

class UISchemaField {
  UISchemaField({
    required this.key,
    required this.label,
    required this.widget,
    this.required = false,
    this.options,
    this.validation,
    this.section,
    this.hint,
  });

  final String key;
  final String label;
  final String widget;
  final bool required;
  final List<Map<String, dynamic>>? options;
  final Map<String, dynamic>? validation;
  final String? section;
  final String? hint;

  factory UISchemaField.fromMap(Map<String, dynamic> map) {
    return UISchemaField(
      key: map['key']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      widget: map['widget']?.toString() ?? 'input',
      required: toBool(map['required']) ?? false,
      options: (asDynamicList(
        map['options'],
      ))?.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      validation: map['validation'] is Map
          ? Map<String, dynamic>.from(map['validation'] as Map)
          : null,
      section: map['section']?.toString(),
      hint: map['hint']?.toString(),
    );
  }
}

class SystemSettingHistory {
  SystemSettingHistory({
    required this.id,
    required this.settingId,
    required this.configKey,
    required this.configValue,
    required this.version,
    this.operatorId,
    this.changeReason,
    this.createdAt,
  });

  final int id;
  final int settingId;
  final String configKey;
  final dynamic configValue;
  final int version;
  final int? operatorId;
  final String? changeReason;
  final DateTime? createdAt;

  factory SystemSettingHistory.fromMap(Map<String, dynamic> map) {
    return SystemSettingHistory(
      id: toInt(map['id']) ?? 0,
      settingId: toInt(map['settingId']) ?? 0,
      configKey: map['configKey']?.toString() ?? '',
      configValue: map['configValue'],
      version: toInt(map['version']) ?? 0,
      operatorId: toInt(map['operatorId']),
      changeReason: map['changeReason']?.toString(),
      createdAt: parseDate(map['createdAt']),
    );
  }
}

int? toInt(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    final text = value.trim();
    if (text.isEmpty) {
      return null;
    }
    return int.tryParse(text) ?? double.tryParse(text)?.toInt();
  }
  return int.tryParse(value.toString());
}

bool? toBool(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  if (value is String) {
    final text = value.trim().toLowerCase();
    if (text.isEmpty) {
      return null;
    }
    if (text == 'true' || text == '1' || text == 'yes') {
      return true;
    }
    if (text == 'false' || text == '0' || text == 'no') {
      return false;
    }
  }
  return null;
}

DateTime? parseDate(Object? value) {
  if (value == null) {
    return null;
  }
  final dt = DateTime.tryParse(value.toString());
  return dt?.toLocal();
}

String? _parseSupportedTypes(Object? value) {
  if (value == null) return null;
  if (value is String) {
    final text = value.trim();
    if (text.startsWith('[') && text.endsWith(']')) {
      try {
        final list = jsonDecode(text);
        if (list is List) {
          return list.join(',');
        }
      } catch (_) {}
    }
    return text;
  }
  if (value is List) {
    return value.join(',');
  }
  return value.toString();
}

List<dynamic>? asDynamicList(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is List<dynamic>) {
    return value;
  }
  if (value is List) {
    return value.cast<dynamic>();
  }
  if (value is String) {
    final text = value.trim();
    if (text.isEmpty) {
      return null;
    }
    if (text.startsWith('[') && text.endsWith(']')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is List<dynamic>) {
          return decoded;
        }
        if (decoded is List) {
          return decoded.cast<dynamic>();
        }
      } catch (_) {}
    }
  }
  return null;
}

List<String>? toStringList(Object? value) {
  final list = asDynamicList(value);
  if (list == null) return null;
  return list.map((e) => e.toString()).toList();
}

// ==================== 钱包相关模型 ====================

class WalletInfo {
  WalletInfo({
    required this.id,
    required this.userId,
    required this.pointsBalance,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final int userId;
  final int pointsBalance;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory WalletInfo.fromMap(Map<String, dynamic> map) {
    return WalletInfo(
      id: toInt(map['id']) ?? 0,
      userId: toInt(map['userId']) ?? 0,
      pointsBalance: toInt(map['pointsBalance']) ?? 0,
      version: toInt(map['version']) ?? 0,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      updatedAt: parseDate(map['updatedAt']) ?? DateTime.now(),
    );
  }
}

class WalletTransactionItem {
  WalletTransactionItem({
    required this.id,
    required this.walletId,
    required this.userId,
    required this.changeAmount,
    required this.balanceAfter,
    required this.bizType,
    this.bizId,
    this.description,
    required this.createdAt,
  });

  final int id;
  final int walletId;
  final int userId;
  final int changeAmount;
  final int balanceAfter;
  final String bizType;
  final int? bizId;
  final String? description;
  final DateTime createdAt;

  String get bizTypeText => _bizTypeText(bizType);

  factory WalletTransactionItem.fromMap(Map<String, dynamic> map) {
    return WalletTransactionItem(
      id: toInt(map['id']) ?? 0,
      walletId: toInt(map['walletId']) ?? 0,
      userId: toInt(map['userId']) ?? 0,
      changeAmount: toInt(map['changeAmount']) ?? 0,
      balanceAfter: toInt(map['balanceAfter']) ?? 0,
      bizType: map['bizType']?.toString() ?? '',
      bizId: toInt(map['bizId']),
      description: map['description']?.toString(),
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }
}

class WalletTransactionHistory {
  WalletTransactionHistory({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<WalletTransactionItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory WalletTransactionHistory.fromMap(Map<String, dynamic> map) {
    final list = (map['items'] as List<dynamic>?) ?? [];
    return WalletTransactionHistory(
      items: list
          .map((e) => WalletTransactionItem.fromMap(e as Map<String, dynamic>))
          .toList(),
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? list.length,
    );
  }
}

class InventorySnapshot {
  InventorySnapshot({
    required this.revision,
    required this.items,
    required this.containers,
    required this.definitions,
  });

  final int revision;
  final List<InventoryItemSnapshot> items;
  final List<InventoryContainerSnapshot> containers;
  final Map<String, Map<String, dynamic>> definitions;

  factory InventorySnapshot.fromMap(Map<String, dynamic> map) {
    final rawDefinitions = map['definitions'] is Map
        ? Map<String, dynamic>.from(map['definitions'] as Map)
        : <String, dynamic>{};
    return InventorySnapshot(
      revision: toInt(map['revision']) ?? 0,
      items: (asDynamicList(map['items']) ?? [])
          .map((item) => InventoryItemSnapshot.fromMap(toDynamicMap(item)))
          .toList(),
      containers: (asDynamicList(map['containers']) ?? [])
          .map((item) => InventoryContainerSnapshot.fromMap(toDynamicMap(item)))
          .toList(),
      definitions: rawDefinitions.map(
        (key, value) => MapEntry(
          key,
          value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{},
        ),
      ),
    );
  }
}

class InventoryItemSnapshot {
  InventoryItemSnapshot({
    required this.instanceUuid,
    required this.itemCode,
    required this.definitionVersion,
    required this.quantity,
    required this.maxStackSize,
    required this.width,
    required this.height,
    required this.x,
    required this.y,
    required this.rotation,
    required this.containerId,
    required this.parentInstanceUuid,
    required this.deprecated,
    required this.metadata,
  });

  final String instanceUuid;
  final String itemCode;
  final String definitionVersion;
  final int quantity;
  final int maxStackSize;
  final int width;
  final int height;
  final int x;
  final int y;
  final bool rotation;
  final int? containerId;
  final String? parentInstanceUuid;
  final bool deprecated;
  final Map<String, dynamic> metadata;

  String get displayName =>
      metadata['name']?.toString().trim().isNotEmpty == true
      ? metadata['name'].toString()
      : itemCode;

  factory InventoryItemSnapshot.fromMap(Map<String, dynamic> map) {
    return InventoryItemSnapshot(
      instanceUuid: map['instanceUuid']?.toString() ?? '',
      itemCode: map['itemCode']?.toString() ?? '',
      definitionVersion: map['definitionVersion']?.toString() ?? '1',
      quantity: toInt(map['quantity']) ?? 0,
      maxStackSize: toInt(map['maxStackSize']) ?? 1,
      width: toInt(map['width']) ?? 1,
      height: toInt(map['height']) ?? 1,
      x: toInt(map['x']) ?? 0,
      y: toInt(map['y']) ?? 0,
      rotation: toBool(map['rotation']) ?? false,
      containerId: toInt(map['containerId']),
      parentInstanceUuid: map['parentInstanceUuid']?.toString(),
      deprecated: toBool(map['deprecated']) ?? false,
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'] as Map)
          : <String, dynamic>{},
    );
  }
}

class InventoryContainerSnapshot {
  InventoryContainerSnapshot({
    required this.id,
    required this.userId,
    required this.parentItemUuid,
    required this.rows,
    required this.columns,
    required this.revision,
  });

  final int? id;
  final int? userId;
  final String? parentItemUuid;
  final int rows;
  final int columns;
  final int revision;

  factory InventoryContainerSnapshot.fromMap(Map<String, dynamic> map) {
    return InventoryContainerSnapshot(
      id: toInt(map['id']),
      userId: toInt(map['userId']),
      parentItemUuid: map['parentItemUuid']?.toString(),
      rows: toInt(map['rows']) ?? 0,
      columns: toInt(map['columns']) ?? 0,
      revision: toInt(map['revision']) ?? 0,
    );
  }
}

String _bizTypeText(String bizType) {
  switch (bizType) {
    case 'REGISTER':
      return '注册奖励';
    case 'REWARD':
      return '奖励';
    case 'PURCHASE':
      return '消费';
    case 'ADMIN_ADJUST':
      return '管理员调整';
    case 'REFUND':
      return '退款';
    default:
      return bizType;
  }
}

// ==================== 评论相关模型 ====================

class AiAuditState {
  AiAuditState({
    required this.phase,
    required this.label,
    this.detail,
    required this.stuck,
    required this.canAbort,
    this.attemptCount = 0,
    this.maxAttempts = 0,
    this.elapsedSeconds,
    this.lastError,
    this.updatedAt,
    this.nextRetryAt,
  });

  final String phase;
  final String label;
  final String? detail;
  final bool stuck;
  final bool canAbort;
  final int attemptCount;
  final int maxAttempts;
  final int? elapsedSeconds;
  final String? lastError;
  final DateTime? updatedAt;
  final DateTime? nextRetryAt;

  factory AiAuditState.fromMap(Map<String, dynamic> map) {
    return AiAuditState(
      phase: map['phase']?.toString() ?? 'IDLE',
      label: map['label']?.toString() ?? '',
      detail: map['detail']?.toString(),
      stuck: toBool(map['stuck']) ?? false,
      canAbort: toBool(map['canAbort']) ?? false,
      attemptCount: toInt(map['attemptCount']) ?? 0,
      maxAttempts: toInt(map['maxAttempts']) ?? 0,
      elapsedSeconds: toInt(map['elapsedSeconds']),
      lastError: map['lastError']?.toString(),
      updatedAt: parseDate(map['updatedAt']),
      nextRetryAt: parseDate(map['nextRetryAt']),
    );
  }
}

class CommentBatchResult {
  CommentBatchResult({
    required this.requested,
    required this.succeeded,
    required this.skipped,
    required this.failed,
    required this.failedIds,
    required this.message,
  });

  final int requested;
  final int succeeded;
  final int skipped;
  final int failed;
  final List<int> failedIds;
  final String message;

  factory CommentBatchResult.fromMap(Map<String, dynamic> map) {
    final rawFailed = (map['failedIds'] as List<dynamic>?) ?? const [];
    return CommentBatchResult(
      requested: toInt(map['requested']) ?? 0,
      succeeded: toInt(map['succeeded']) ?? 0,
      skipped: toInt(map['skipped']) ?? 0,
      failed: toInt(map['failed']) ?? 0,
      failedIds: rawFailed
          .map((e) => toInt(e) ?? 0)
          .where((id) => id > 0)
          .toList(),
      message: map['message']?.toString() ?? '',
    );
  }
}

class CommentItem {
  CommentItem({
    required this.id,
    required this.postId,
    required this.postTitle,
    required this.userId,
    required this.userName,
    this.guestEmail,
    required this.content,
    this.parentId,
    required this.status,
    required this.auditStatus,
    this.aiReviewData,
    required this.isReviewing,
    this.aiAuditState,
    required this.createdAt,
    this.quoteId,
    this.quoteType,
    this.quoteText,
    this.quoteAnchorData,
    this.quoteStatus,
    this.clientIp,
    this.ipLocation,
  });

  final int id;
  final int postId;
  final String postTitle;
  final int userId;
  final String userName;
  final String? guestEmail;
  final String content;
  final int? parentId;
  final int status;
  final int auditStatus;
  final Map<String, dynamic>? aiReviewData;
  final bool isReviewing;
  final AiAuditState? aiAuditState;
  final DateTime createdAt;
  final int? quoteId;
  final String? quoteType;
  final String? quoteText;
  final Map<String, dynamic>? quoteAnchorData;
  final int? quoteStatus;
  final String? clientIp;
  final String? ipLocation;

  bool get hasQuote => quoteType != null && quoteType!.isNotEmpty;

  bool get canAbortAudit => isReviewing || (aiAuditState?.canAbort ?? false);

  String get quoteTypeText {
    switch (quoteType) {
      case 'CORRECTION':
        return '纠错';
      case 'QUOTE':
        return '引用';
      default:
        return quoteType ?? '';
    }
  }

  String get quoteStatusText {
    switch (quoteStatus) {
      case 0:
        return '待处理';
      case 1:
        return '已采纳';
      case 2:
        return '已驳回';
      default:
        return '未知';
    }
  }

  String get statusText {
    switch (status) {
      case 0:
        return '待审核';
      case 1:
        return '已通过';
      case 2:
        return '已驳回';
      default:
        return '未知';
    }
  }

  String get auditStatusText {
    switch (auditStatus) {
      case 0:
        return '未审核';
      case 1:
        return '审核中';
      case 2:
        return '审核通过';
      case 3:
        return '审核拒绝';
      case 4:
        return '审核失败';
      default:
        return '未知';
    }
  }

  String? get aiResultText {
    if (aiAuditState != null &&
        aiAuditState!.label.isNotEmpty &&
        aiAuditState!.phase != 'IDLE') {
      return aiAuditState!.label;
    }
    if (aiReviewData == null) return null;
    if (aiReviewData!['aborted'] == true) return '已强制中断';
    if (aiReviewData!['failed'] == true) return 'AI 审核失败';
    final isSafe = aiReviewData!['isSafe'];
    if (isSafe == null) return '无结果';
    return isSafe == true ? '建议通过' : '建议驳回';
  }

  factory CommentItem.fromMap(Map<String, dynamic> map) {
    final rawState = map['aiAuditState'];
    return CommentItem(
      id: toInt(map['id']) ?? 0,
      postId: toInt(map['postId']) ?? 0,
      postTitle: map['postTitle']?.toString() ?? '',
      userId: toInt(map['userId']) ?? 0,
      userName: map['userName']?.toString() ?? '',
      guestEmail: map['guestEmail']?.toString(),
      content: map['content']?.toString() ?? '',
      parentId: toInt(map['parentId']),
      status: toInt(map['status']) ?? 0,
      auditStatus: toInt(map['auditStatus']) ?? 0,
      aiReviewData: map['aiReviewData'] is Map<String, dynamic>
          ? map['aiReviewData'] as Map<String, dynamic>
          : null,
      isReviewing: toBool(map['isReviewing']) ?? false,
      aiAuditState: rawState is Map<String, dynamic>
          ? AiAuditState.fromMap(rawState)
          : null,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
      quoteId: toInt(map['quoteId']),
      quoteType: map['quoteType']?.toString(),
      quoteText: map['quoteText']?.toString(),
      quoteAnchorData: map['quoteAnchorData'] is Map<String, dynamic>
          ? map['quoteAnchorData'] as Map<String, dynamic>
          : null,
      quoteStatus: toInt(map['quoteStatus']),
      clientIp: map['clientIp']?.toString(),
      ipLocation: map['ipLocation']?.toString(),
    );
  }
}

class CommentListResult {
  CommentListResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<CommentItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory CommentListResult.fromMap(Map<String, dynamic> map) {
    final list = (map['items'] as List<dynamic>?) ?? [];
    return CommentListResult(
      items: list
          .map((e) => CommentItem.fromMap(e as Map<String, dynamic>))
          .toList(),
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? list.length,
    );
  }
}

// ==================== 队列相关模型 ====================

class QueueInfo {
  QueueInfo({
    required this.name,
    required this.messageCount,
    required this.consumerCount,
    this.description = '',
    required this.deadLetterQueue,
    this.deadLetterMessageCount = 0,
    this.isDeadLetter = false,
    this.exists = true,
    this.status = 'HEALTHY',
    this.activeTaskCount = 0,
    this.outboxEventType,
    this.outboxPendingCount = 0,
    this.outboxInFlightCount = 0,
    this.outboxFailedCount = 0,
    this.unprocessedDeadLetterCount = 0,
    this.error,
  });

  final String name;
  final int messageCount;
  final int consumerCount;
  final String description;
  final String deadLetterQueue;
  final int deadLetterMessageCount;
  final bool isDeadLetter;
  final bool exists;
  final String status;
  final int activeTaskCount;
  final String? outboxEventType;
  final int outboxPendingCount;
  final int outboxInFlightCount;
  final int outboxFailedCount;
  final int unprocessedDeadLetterCount;
  final String? error;

  factory QueueInfo.fromMap(Map<String, dynamic> map) {
    return QueueInfo(
      name: map['name']?.toString() ?? '',
      messageCount: toInt(map['messageCount']) ?? 0,
      consumerCount: toInt(map['consumerCount']) ?? 0,
      description: map['description']?.toString() ?? '',
      deadLetterQueue: map['deadLetterQueue']?.toString() ?? '',
      deadLetterMessageCount: toInt(map['deadLetterMessageCount']) ?? 0,
      isDeadLetter: toBool(map['isDeadLetter']) ?? false,
      exists: toBool(map['exists']) ?? true,
      status: map['status']?.toString() ?? 'HEALTHY',
      activeTaskCount: toInt(map['activeTaskCount']) ?? 0,
      outboxEventType: map['outboxEventType']?.toString(),
      outboxPendingCount: toInt(map['outboxPendingCount']) ?? 0,
      outboxInFlightCount: toInt(map['outboxInFlightCount']) ?? 0,
      outboxFailedCount: toInt(map['outboxFailedCount']) ?? 0,
      unprocessedDeadLetterCount: toInt(map['unprocessedDeadLetterCount']) ?? 0,
      error: map['error']?.toString(),
    );
  }
}

class QueueSummary {
  QueueSummary({
    required this.brokerConnected,
    required this.brokerHost,
    required this.brokerPort,
    this.brokerError,
    required this.nodeRole,
    required this.outboxEnabled,
    required this.outboxPending,
    required this.outboxInFlight,
    required this.outboxFailed,
    required this.outboxPublished24h,
    required this.outboxOldestPendingSeconds,
    required this.activeTaskCount,
    required this.unprocessedDeadLetters,
    required this.reviewingCommentsCount,
    this.checkedAt,
  });

  final bool brokerConnected;
  final String brokerHost;
  final int brokerPort;
  final String? brokerError;
  final String nodeRole;
  final bool outboxEnabled;
  final int outboxPending;
  final int outboxInFlight;
  final int outboxFailed;
  final int outboxPublished24h;
  final int outboxOldestPendingSeconds;
  final int activeTaskCount;
  final int unprocessedDeadLetters;
  final int reviewingCommentsCount;
  final DateTime? checkedAt;

  factory QueueSummary.fromMap(Map<String, dynamic> map) {
    return QueueSummary(
      brokerConnected: toBool(map['brokerConnected']) ?? false,
      brokerHost: map['brokerHost']?.toString() ?? '',
      brokerPort: toInt(map['brokerPort']) ?? 5672,
      brokerError: map['brokerError']?.toString(),
      nodeRole: map['nodeRole']?.toString() ?? 'primary',
      outboxEnabled: toBool(map['outboxEnabled']) ?? true,
      outboxPending: toInt(map['outboxPending']) ?? 0,
      outboxInFlight: toInt(map['outboxInFlight']) ?? 0,
      outboxFailed: toInt(map['outboxFailed']) ?? 0,
      outboxPublished24h: toInt(map['outboxPublished24h']) ?? 0,
      outboxOldestPendingSeconds: toInt(map['outboxOldestPendingSeconds']) ?? 0,
      activeTaskCount: toInt(map['activeTaskCount']) ?? 0,
      unprocessedDeadLetters: toInt(map['unprocessedDeadLetters']) ?? 0,
      reviewingCommentsCount: toInt(map['reviewingCommentsCount']) ?? 0,
      checkedAt: parseDate(map['checkedAt']),
    );
  }
}

class ActiveQueueTask {
  ActiveQueueTask({
    required this.runId,
    required this.queueName,
    required this.targetType,
    required this.targetId,
    required this.stage,
    required this.stageLabel,
    required this.stageDetail,
    required this.retryCount,
    required this.maxRetries,
    required this.elapsedSeconds,
    required this.aborting,
    this.startedAt,
    this.stageUpdatedAt,
  });

  final String runId;
  final String queueName;
  final String targetType;
  final int targetId;
  final String stage;
  final String stageLabel;
  final String stageDetail;
  final int retryCount;
  final int maxRetries;
  final int elapsedSeconds;
  final bool aborting;
  final DateTime? startedAt;
  final DateTime? stageUpdatedAt;

  factory ActiveQueueTask.fromMap(Map<String, dynamic> map) {
    return ActiveQueueTask(
      runId: map['runId']?.toString() ?? '',
      queueName: map['queueName']?.toString() ?? '',
      targetType: map['targetType']?.toString() ?? '',
      targetId: toInt(map['targetId']) ?? 0,
      stage: map['stage']?.toString() ?? '',
      stageLabel: map['stageLabel']?.toString() ?? '',
      stageDetail: map['stageDetail']?.toString() ?? '',
      retryCount: toInt(map['retryCount']) ?? 0,
      maxRetries: toInt(map['maxRetries']) ?? 0,
      elapsedSeconds: toInt(map['elapsedSeconds']) ?? 0,
      aborting: toBool(map['aborting']) ?? false,
      startedAt: parseDate(map['startedAt']),
      stageUpdatedAt: parseDate(map['stageUpdatedAt']),
    );
  }
}

class RecentQueueEvent {
  RecentQueueEvent({
    required this.runId,
    required this.queueName,
    required this.targetType,
    required this.targetId,
    required this.status,
    required this.detail,
    this.error,
    required this.retryCount,
    required this.maxRetries,
    required this.durationMs,
    this.finishedAt,
  });

  final String runId;
  final String queueName;
  final String targetType;
  final int targetId;
  final String status;
  final String detail;
  final String? error;
  final int retryCount;
  final int maxRetries;
  final int durationMs;
  final DateTime? finishedAt;

  factory RecentQueueEvent.fromMap(Map<String, dynamic> map) {
    return RecentQueueEvent(
      runId: map['runId']?.toString() ?? '',
      queueName: map['queueName']?.toString() ?? '',
      targetType: map['targetType']?.toString() ?? '',
      targetId: toInt(map['targetId']) ?? 0,
      status: map['status']?.toString() ?? '',
      detail: map['detail']?.toString() ?? '',
      error: map['error']?.toString(),
      retryCount: toInt(map['retryCount']) ?? 0,
      maxRetries: toInt(map['maxRetries']) ?? 0,
      durationMs: toInt(map['durationMs']) ?? 0,
      finishedAt: parseDate(map['finishedAt']),
    );
  }
}

class OutboxIssueItem {
  OutboxIssueItem({
    required this.id,
    required this.eventType,
    required this.aggregateType,
    required this.aggregateId,
    required this.status,
    required this.attemptCount,
    this.lastError,
    this.availableAt,
    this.createdAt,
  });

  final int id;
  final String eventType;
  final String aggregateType;
  final String aggregateId;
  final String status;
  final int attemptCount;
  final String? lastError;
  final DateTime? availableAt;
  final DateTime? createdAt;

  factory OutboxIssueItem.fromMap(Map<String, dynamic> map) {
    return OutboxIssueItem(
      id: toInt(map['id']) ?? 0,
      eventType: map['eventType']?.toString() ?? '',
      aggregateType: map['aggregateType']?.toString() ?? '',
      aggregateId: map['aggregateId']?.toString() ?? '',
      status: map['status']?.toString() ?? '',
      attemptCount: toInt(map['attemptCount']) ?? 0,
      lastError: map['lastError']?.toString(),
      availableAt: parseDate(map['availableAt']),
      createdAt: parseDate(map['createdAt']),
    );
  }
}

class QueueMonitorOverview {
  QueueMonitorOverview({
    required this.queues,
    this.summary,
    required this.activeTasks,
    required this.recentEvents,
    required this.recentOutboxIssues,
  });

  final List<QueueInfo> queues;
  final QueueSummary? summary;
  final List<ActiveQueueTask> activeTasks;
  final List<RecentQueueEvent> recentEvents;
  final List<OutboxIssueItem> recentOutboxIssues;

  factory QueueMonitorOverview.fromMap(Map<String, dynamic> map) {
    final rawQueues = (map['data'] as List<dynamic>?) ?? const [];
    final rawSummary = map['summary'];
    final rawActive = (map['activeTasks'] as List<dynamic>?) ?? const [];
    final rawRecent = (map['recentEvents'] as List<dynamic>?) ?? const [];
    final rawIssues = (map['recentOutboxIssues'] as List<dynamic>?) ?? const [];
    return QueueMonitorOverview(
      queues: rawQueues
          .whereType<Map<String, dynamic>>()
          .map(QueueInfo.fromMap)
          .toList(),
      summary: rawSummary is Map<String, dynamic>
          ? QueueSummary.fromMap(rawSummary)
          : null,
      activeTasks: rawActive
          .whereType<Map<String, dynamic>>()
          .map(ActiveQueueTask.fromMap)
          .toList(),
      recentEvents: rawRecent
          .whereType<Map<String, dynamic>>()
          .map(RecentQueueEvent.fromMap)
          .toList(),
      recentOutboxIssues: rawIssues
          .whereType<Map<String, dynamic>>()
          .map(OutboxIssueItem.fromMap)
          .toList(),
    );
  }
}

// ==================== 系统监控相关模型 ====================

class SystemMonitorInfo {
  SystemMonitorInfo({
    required this.jvm,
    required this.system,
    required this.application,
    required this.health,
  });

  final JvmInfo jvm;
  final SystemInfo system;
  final ApplicationInfo application;
  final HealthInfo health;

  factory SystemMonitorInfo.fromMap(Map<String, dynamic> map) {
    return SystemMonitorInfo(
      jvm: JvmInfo.fromMap(_toMap(map['jvm'])),
      system: SystemInfo.fromMap(_toMap(map['system'])),
      application: ApplicationInfo.fromMap(_toMap(map['application'])),
      health: HealthInfo.fromMap(_toMap(map['health'])),
    );
  }

  // 安全地把任意类型转为 Map<String, dynamic>，防止类型转换崩溃
  static Map<String, dynamic> _toMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry('$k', v));
    }
    return {};
  }
}

class JvmInfo {
  JvmInfo({
    required this.memoryUsed,
    required this.memoryMax,
    required this.memoryCommitted,
    required this.threadCount,
    required this.peakThreadCount,
    required this.uptime,
  });

  final int memoryUsed;
  final int memoryMax;
  final int memoryCommitted;
  final int threadCount;
  final int peakThreadCount;
  final int uptime;

  String get memoryUsedText => _formatBytes(memoryUsed);

  String get memoryMaxText => _formatBytes(memoryMax);

  String get memoryCommittedText => _formatBytes(memoryCommitted);

  String get uptimeText => _formatDuration(uptime);

  double get memoryUsagePercent {
    if (memoryMax == 0) return 0;
    return (memoryUsed / memoryMax * 100);
  }

  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
  }

  static String _formatDuration(int millis) {
    final seconds = millis ~/ 1000;
    final minutes = seconds ~/ 60;
    final hours = minutes ~/ 60;
    final days = hours ~/ 24;
    if (days > 0) return '${days}d ${hours % 24}h';
    if (hours > 0) return '${hours}h ${minutes % 60}m';
    if (minutes > 0) return '${minutes}m ${seconds % 60}s';
    return '${seconds}s';
  }

  factory JvmInfo.fromMap(Map<String, dynamic> map) {
    return JvmInfo(
      memoryUsed: toInt(map['memoryUsed']) ?? 0,
      memoryMax: toInt(map['memoryMax']) ?? 0,
      memoryCommitted: toInt(map['memoryCommitted']) ?? 0,
      threadCount: toInt(map['threadCount']) ?? 0,
      peakThreadCount: toInt(map['peakThreadCount']) ?? 0,
      uptime: toInt(map['uptime']) ?? 0,
    );
  }
}

class SystemInfo {
  SystemInfo({
    required this.cpuCount,
    required this.systemLoadAverage,
    required this.osName,
    required this.osVersion,
    required this.osArch,
  });

  final int cpuCount;
  final double systemLoadAverage;
  final String osName;
  final String osVersion;
  final String osArch;

  String get loadText {
    if (systemLoadAverage < 0) return 'N/A';
    return systemLoadAverage.toStringAsFixed(2);
  }

  factory SystemInfo.fromMap(Map<String, dynamic> map) {
    return SystemInfo(
      cpuCount: toInt(map['cpuCount']) ?? 0,
      systemLoadAverage: (map['systemLoadAverage'] is num)
          ? (map['systemLoadAverage'] as num).toDouble()
          : double.tryParse(map['systemLoadAverage']?.toString() ?? '') ?? -1,
      osName: map['osName']?.toString() ?? '',
      osVersion: map['osVersion']?.toString() ?? '',
      osArch: map['osArch']?.toString() ?? '',
    );
  }
}

class ApplicationInfo {
  ApplicationInfo({
    required this.name,
    required this.version,
    required this.startTime,
    required this.uptime,
  });

  final String name;
  final String version;
  final String startTime;
  final int uptime;

  String get uptimeText {
    final seconds = uptime ~/ 1000;
    final minutes = seconds ~/ 60;
    final hours = minutes ~/ 60;
    final days = hours ~/ 24;
    if (days > 0) return '${days}d ${hours % 24}h';
    if (hours > 0) return '${hours}h ${minutes % 60}m';
    if (minutes > 0) return '${minutes}m ${seconds % 60}s';
    return '${seconds}s';
  }

  factory ApplicationInfo.fromMap(Map<String, dynamic> map) {
    return ApplicationInfo(
      name: map['name']?.toString() ?? '',
      version: map['version']?.toString() ?? '',
      startTime: map['startTime']?.toString() ?? '',
      uptime: toInt(map['uptime']) ?? 0,
    );
  }
}

class HealthInfo {
  HealthInfo({required this.status, required this.components});

  final String status;
  final Map<String, HealthComponent> components;

  bool get isHealthy => status.toUpperCase() == 'UP';

  factory HealthInfo.fromMap(Map<String, dynamic> map) {
    final comps = <String, HealthComponent>{};
    final rawComponents = map['components'];
    if (rawComponents is Map) {
      for (final entry in rawComponents.entries) {
        final componentValue = entry.value;
        if (componentValue is Map) {
          final componentMap = componentValue.map((k, v) => MapEntry('$k', v));
          comps[entry.key.toString()] = HealthComponent.fromMap(componentMap);
        }
      }
    }
    return HealthInfo(
      status: map['status']?.toString() ?? 'UNKNOWN',
      components: comps,
    );
  }
}

class HealthComponent {
  HealthComponent({required this.status, this.details});

  final String status;
  final Map<String, dynamic>? details;

  bool get isHealthy => status.toUpperCase() == 'UP';

  factory HealthComponent.fromMap(Map<String, dynamic> map) {
    return HealthComponent(
      status: map['status']?.toString() ?? 'UNKNOWN',
      details: map['details'] as Map<String, dynamic>?,
    );
  }
}

class AmpInfo {
  AmpInfo({
    required this.enabled,
    required this.publicBaseUrl,
    required this.defaultRoute,
    required this.localizedRoute,
    required this.cacheMaxAgeSeconds,
    required this.protectedContentPolicy,
    required this.configurationSource,
  });

  final bool enabled;
  final String publicBaseUrl;
  final String defaultRoute;
  final String localizedRoute;
  final int cacheMaxAgeSeconds;
  final String protectedContentPolicy;
  final String configurationSource;

  factory AmpInfo.fromMap(Map<String, dynamic> map) {
    return AmpInfo(
      enabled: toBool(map['enabled']) ?? false,
      publicBaseUrl: map['publicBaseUrl']?.toString() ?? '',
      defaultRoute: map['defaultRoute']?.toString() ?? '',
      localizedRoute: map['localizedRoute']?.toString() ?? '',
      cacheMaxAgeSeconds: toInt(map['cacheMaxAgeSeconds']) ?? 0,
      protectedContentPolicy: map['protectedContentPolicy']?.toString() ?? '',
      configurationSource: map['configurationSource']?.toString() ?? '',
    );
  }
}

class AmpCheckResult {
  AmpCheckResult({
    required this.available,
    required this.enabled,
    this.reason,
    required this.slug,
    required this.language,
    required this.title,
    required this.canonicalUrl,
    required this.ampUrl,
    this.lastUpdated,
    required this.contentLength,
    required this.imageCount,
    required this.removedElementCount,
  });

  final bool available;
  final bool enabled;
  final String? reason;
  final String slug;
  final String language;
  final String title;
  final String canonicalUrl;
  final String ampUrl;
  final DateTime? lastUpdated;
  final int contentLength;
  final int imageCount;
  final int removedElementCount;

  factory AmpCheckResult.fromMap(Map<String, dynamic> map) {
    return AmpCheckResult(
      available: toBool(map['available']) ?? false,
      enabled: toBool(map['enabled']) ?? false,
      reason: map['reason']?.toString(),
      slug: map['slug']?.toString() ?? '',
      language: map['language']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      canonicalUrl: map['canonicalUrl']?.toString() ?? '',
      ampUrl: map['ampUrl']?.toString() ?? '',
      lastUpdated: parseDate(map['lastUpdated']),
      contentLength: toInt(map['contentLength']) ?? 0,
      imageCount: toInt(map['imageCount']) ?? 0,
      removedElementCount: toInt(map['removedElementCount']) ?? 0,
    );
  }
}

class ClamAvStatus {
  ClamAvStatus({
    required this.checkedAt,
    required this.enabled,
    required this.required,
    required this.host,
    required this.port,
    required this.timeout,
    required this.status,
    required this.available,
    required this.message,
    required this.autoDetected,
    required this.configurationSource,
  });

  final DateTime? checkedAt;
  final bool enabled;
  final bool required;
  final String host;
  final int port;
  final String timeout;
  final String status;
  final bool available;
  final String message;
  final bool autoDetected;
  final String configurationSource;

  bool get isHealthy => available;

  factory ClamAvStatus.fromMap(Map<String, dynamic> map) {
    return ClamAvStatus(
      checkedAt: parseDate(map['checkedAt']),
      enabled: toBool(map['enabled']) ?? false,
      required: toBool(map['required']) ?? false,
      host: map['host']?.toString() ?? '',
      port: toInt(map['port']) ?? 0,
      timeout: map['timeout']?.toString() ?? '',
      status: map['status']?.toString() ?? 'UNKNOWN',
      available: toBool(map['available']) ?? false,
      message: map['message']?.toString() ?? '',
      autoDetected: toBool(map['autoDetected']) ?? false,
      configurationSource:
          map['configurationSource']?.toString() ?? 'CONFIGURED',
    );
  }
}

class AuditLogItem {
  AuditLogItem({
    required this.id,
    required this.entityType,
    required this.entityId,
    required this.action,
    this.oldValue,
    this.newValue,
    this.extInfo,
    this.performedById,
    this.performedByUsername,
    this.requestId,
    this.requestMethod,
    this.requestPath,
    this.clientIp,
    this.userAgent,
    this.createdAt,
    this.createdAtFormatted,
  });

  final int id;
  final String entityType;
  final String entityId;
  final String action;
  final dynamic oldValue;
  final dynamic newValue;
  final Map<String, dynamic>? extInfo;
  final int? performedById;
  final String? performedByUsername;
  final String? requestId;
  final String? requestMethod;
  final String? requestPath;
  final String? clientIp;
  final String? userAgent;
  final DateTime? createdAt;
  final String? createdAtFormatted;

  factory AuditLogItem.fromMap(Map<String, dynamic> map) {
    return AuditLogItem(
      id: toInt(map['id']) ?? 0,
      entityType: map['entityType']?.toString() ?? '',
      entityId: map['entityId']?.toString() ?? '',
      action: map['action']?.toString() ?? '',
      oldValue: map['oldValue'],
      newValue: map['newValue'],
      extInfo: (map['extInfo'] is Map)
          ? Map<String, dynamic>.from(map['extInfo'] as Map)
          : null,
      performedById: toInt(map['performedById']),
      performedByUsername: map['performedByUsername']?.toString(),
      requestId: map['requestId']?.toString(),
      requestMethod: map['requestMethod']?.toString(),
      requestPath: map['requestPath']?.toString(),
      clientIp: map['clientIp']?.toString(),
      userAgent: map['userAgent']?.toString(),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString())
          : null,
      createdAtFormatted: map['createdAtFormatted']?.toString(),
    );
  }
}

class PaginatedAuditLogResult {
  PaginatedAuditLogResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<AuditLogItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory PaginatedAuditLogResult.fromMap(Map<String, dynamic> map) {
    return PaginatedAuditLogResult(
      items:
          (map['items'] as List?)
              ?.map((e) => AuditLogItem.fromMap(e as Map<String, dynamic>))
              .toList() ??
          [],
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? 10,
    );
  }
}

class AdminOutboxItem {
  AdminOutboxItem({
    required this.id,
    required this.eventKey,
    required this.eventType,
    required this.aggregateType,
    required this.aggregateId,
    required this.status,
    required this.attemptCount,
    required this.availableAt,
    required this.lockedUntil,
    required this.lastError,
    required this.traceId,
    required this.createdAt,
    required this.publishedAt,
  });

  final int id;
  final String eventKey;
  final String eventType;
  final String aggregateType;
  final String aggregateId;
  final String status;
  final int attemptCount;
  final DateTime? availableAt;
  final DateTime? lockedUntil;
  final String? lastError;
  final String traceId;
  final DateTime? createdAt;
  final DateTime? publishedAt;

  factory AdminOutboxItem.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    return AdminOutboxItem(
      id: toInt(map['id']) ?? 0,
      eventKey: map['eventKey']?.toString() ?? '',
      eventType: map['eventType']?.toString() ?? '',
      aggregateType: map['aggregateType']?.toString() ?? '',
      aggregateId: map['aggregateId']?.toString() ?? '',
      status: map['status']?.toString() ?? '',
      attemptCount: toInt(map['attemptCount']) ?? 0,
      availableAt: parseDate(map['availableAt']),
      lockedUntil: parseDate(map['lockedUntil']),
      lastError: map['lastError']?.toString(),
      traceId: map['traceId']?.toString() ?? '',
      createdAt: parseDate(map['createdAt']),
      publishedAt: parseDate(map['publishedAt']),
    );
  }
}

class PaginatedAdminOutboxResult {
  PaginatedAdminOutboxResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<AdminOutboxItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory PaginatedAdminOutboxResult.fromMap(Map<String, dynamic> map) {
    return PaginatedAdminOutboxResult(
      items: (map['items'] as List? ?? [])
          .map((item) => AdminOutboxItem.fromMap(item as Map<String, dynamic>))
          .toList(),
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? 20,
    );
  }
}

class EmailDeliveryItem {
  EmailDeliveryItem({
    required this.id,
    required this.scenario,
    required this.recipientAddress,
    required this.subject,
    required this.channelId,
    required this.channelGroupId,
    required this.status,
    required this.attemptCount,
    required this.nextAttemptAt,
    required this.lastError,
    required this.createdAt,
    required this.sentAt,
    required this.lockedUntil,
  });

  final int id;
  final String scenario;
  final String recipientAddress;
  final String subject;
  final int? channelId;
  final int? channelGroupId;
  final String status;
  final int attemptCount;
  final DateTime? nextAttemptAt;
  final String? lastError;
  final DateTime? createdAt;
  final DateTime? sentAt;
  final DateTime? lockedUntil;

  factory EmailDeliveryItem.fromMap(Map<String, dynamic> map) {
    DateTime? parseDate(dynamic value) {
      if (value == null) return null;
      return DateTime.tryParse(value.toString());
    }

    return EmailDeliveryItem(
      id: toInt(map['id']) ?? 0,
      scenario: map['scenario']?.toString() ?? '',
      recipientAddress: map['recipientAddress']?.toString() ?? '',
      subject: map['subject']?.toString() ?? '',
      channelId: toInt(map['channelId']),
      channelGroupId: toInt(map['channelGroupId']),
      status: map['status']?.toString() ?? '',
      attemptCount: toInt(map['attemptCount']) ?? 0,
      nextAttemptAt: parseDate(map['nextAttemptAt']),
      lastError: map['lastError']?.toString(),
      createdAt: parseDate(map['createdAt']),
      sentAt: parseDate(map['sentAt']),
      lockedUntil: parseDate(map['lockedUntil']),
    );
  }
}

class PaginatedEmailDeliveryResult {
  PaginatedEmailDeliveryResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
  });

  final List<EmailDeliveryItem> items;
  final int total;
  final int page;
  final int pageSize;

  factory PaginatedEmailDeliveryResult.fromMap(Map<String, dynamic> map) {
    return PaginatedEmailDeliveryResult(
      items: (map['items'] as List? ?? [])
          .map(
            (item) => EmailDeliveryItem.fromMap(item as Map<String, dynamic>),
          )
          .toList(),
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? 20,
    );
  }
}

class StoreItem {
  StoreItem({
    required this.id,
    this.itemCode,
    this.definitionVersion = '1',
    this.deprecated = false,
    required this.name,
    this.description,
    required this.price,
    this.rarity,
    this.type,
    this.extraInfo,
    required this.status,
    this.width = 1,
    this.height = 1,
    this.stackable = false,
    this.maxStackSize = 1,
    this.containerRows,
    this.containerColumns,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String? itemCode;
  final String definitionVersion;
  final bool deprecated;
  final String name;
  final String? description;
  final int price;
  final String? rarity;
  final String? type;
  final dynamic extraInfo;
  final int status;
  final int width;
  final int height;
  final bool stackable;
  final int maxStackSize;
  final int? containerRows;
  final int? containerColumns;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory StoreItem.fromMap(Map<String, dynamic> map) {
    return StoreItem(
      id: toInt(map['id']) ?? 0,
      itemCode: map['itemCode']?.toString(),
      definitionVersion: map['definitionVersion']?.toString() ?? '1',
      deprecated: toBool(map['deprecated']) ?? false,
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString(),
      price: toInt(map['price']) ?? 0,
      rarity: map['rarity']?.toString(),
      type: map['type']?.toString(),
      extraInfo: map['extraInfo'],
      status: toInt(map['status']) ?? 1,
      width: toInt(map['width']) ?? 1,
      height: toInt(map['height']) ?? 1,
      stackable: toBool(map['stackable']) ?? false,
      maxStackSize: toInt(map['maxStackSize']) ?? 1,
      containerRows: toInt(map['containerRows']),
      containerColumns: toInt(map['containerColumns']),
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString())
          : null,
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString())
          : null,
    );
  }
}

class StoreItemRequest {
  StoreItemRequest({
    required this.name,
    this.itemCode,
    this.description,
    required this.price,
    this.rarity,
    this.type,
    this.extraInfo,
    required this.status,
    this.width = 1,
    this.height = 1,
    this.stackable = false,
    this.maxStackSize = 1,
    this.containerRows,
    this.containerColumns,
  });

  final String name;
  final String? itemCode;
  final String? description;
  final int price;
  final String? rarity;
  final String? type;
  final dynamic extraInfo;
  final int status;
  final int width;
  final int height;
  final bool stackable;
  final int maxStackSize;
  final int? containerRows;
  final int? containerColumns;

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      if (itemCode != null && itemCode!.isNotEmpty) 'itemCode': itemCode,
      if (description != null) 'description': description,
      'price': price,
      if (rarity != null) 'rarity': rarity,
      if (type != null) 'type': type,
      if (extraInfo != null) 'extraInfo': extraInfo,
      'status': status,
      'width': width,
      'height': height,
      'stackable': stackable,
      'maxStackSize': maxStackSize,
      if (containerRows != null) 'containerRows': containerRows,
      if (containerColumns != null) 'containerColumns': containerColumns,
    };
  }
}

class LinkMetaResponse {
  LinkMetaResponse({
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final String icon;

  factory LinkMetaResponse.fromMap(Map<String, dynamic> map) {
    return LinkMetaResponse(
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      icon: map['icon']?.toString() ?? '',
    );
  }
}

class LinkCreateRequest {
  LinkCreateRequest({
    required this.name,
    required this.url,
    this.description,
    this.image,
    this.icon,
    this.sortOrder,
    this.status,
    this.target,
    this.redirectType,
    this.showUrl,
    this.email,
    this.note,
    this.seoTitle,
    this.seoKeywords,
    this.seoDescription,
    this.placementUrl,
    this.type,
    this.monitoringEnabled,
    this.monitoringIntervalMinutes,
    this.hideWhenBacklinkMissing,
    this.hideWhenOffline,
    this.monitoringKeywords,
    this.hideWhenKeywordFraudDetected,
    this.displayRegion,
    this.backlinkCheckUrls,
    this.notifyOnBacklinkMissing,
    this.backlinkMissingGraceDays,
    this.notifyOnOffline,
    this.offlineGraceDays,
    this.notifyOnKeywordFraud,
    this.keywordFraudGraceDays,
    this.navCategory,
  });

  final String name;
  final String url;
  final String? description;
  final String? image;
  final String? icon;
  final int? sortOrder;
  final int? status;
  final String? target;
  final int? redirectType;
  final bool? showUrl;
  final String? email;
  final String? note;
  final String? seoTitle;
  final String? seoKeywords;
  final String? seoDescription;
  final String? placementUrl;
  final int? type;
  final bool? monitoringEnabled;
  final int? monitoringIntervalMinutes;
  final bool? hideWhenBacklinkMissing;
  final bool? hideWhenOffline;
  final String? monitoringKeywords;
  final bool? hideWhenKeywordFraudDetected;
  final String? displayRegion;
  final List<String>? backlinkCheckUrls;
  final bool? notifyOnBacklinkMissing;
  final int? backlinkMissingGraceDays;
  final bool? notifyOnOffline;
  final int? offlineGraceDays;
  final bool? notifyOnKeywordFraud;
  final int? keywordFraudGraceDays;
  final String? navCategory;

  Map<String, dynamic> toJson() {
    final payload = <String, dynamic>{'name': name, 'url': url};
    if (description != null) payload['description'] = description;
    if (image != null) payload['image'] = image;
    if (icon != null) payload['icon'] = icon;
    if (sortOrder != null) payload['sortOrder'] = sortOrder;
    if (status != null) payload['status'] = status;
    if (target != null) payload['target'] = target;
    if (redirectType != null) payload['redirectType'] = redirectType;
    if (showUrl != null) payload['showUrl'] = showUrl;
    if (email != null) payload['email'] = email;
    if (note != null) payload['note'] = note;
    if (seoTitle != null) payload['seoTitle'] = seoTitle;
    if (seoKeywords != null) payload['seoKeywords'] = seoKeywords;
    if (seoDescription != null) payload['seoDescription'] = seoDescription;
    if (placementUrl != null) payload['placementUrl'] = placementUrl;
    if (type != null) payload['type'] = type;
    if (monitoringEnabled != null) {
      payload['monitoringEnabled'] = monitoringEnabled;
    }
    if (monitoringIntervalMinutes != null) {
      payload['monitoringIntervalMinutes'] = monitoringIntervalMinutes;
    }
    if (hideWhenBacklinkMissing != null) {
      payload['hideWhenBacklinkMissing'] = hideWhenBacklinkMissing;
    }
    if (hideWhenOffline != null) payload['hideWhenOffline'] = hideWhenOffline;
    if (monitoringKeywords != null) {
      payload['monitoringKeywords'] = monitoringKeywords;
    }
    if (hideWhenKeywordFraudDetected != null) {
      payload['hideWhenKeywordFraudDetected'] = hideWhenKeywordFraudDetected;
    }
    if (displayRegion != null) payload['displayRegion'] = displayRegion;
    if (backlinkCheckUrls != null) {
      payload['backlinkCheckUrls'] = backlinkCheckUrls;
    }
    if (notifyOnBacklinkMissing != null) {
      payload['notifyOnBacklinkMissing'] = notifyOnBacklinkMissing;
    }
    if (backlinkMissingGraceDays != null) {
      payload['backlinkMissingGraceDays'] = backlinkMissingGraceDays;
    }
    if (notifyOnOffline != null) payload['notifyOnOffline'] = notifyOnOffline;
    if (offlineGraceDays != null) {
      payload['offlineGraceDays'] = offlineGraceDays;
    }
    if (notifyOnKeywordFraud != null) {
      payload['notifyOnKeywordFraud'] = notifyOnKeywordFraud;
    }
    if (keywordFraudGraceDays != null) {
      payload['keywordFraudGraceDays'] = keywordFraudGraceDays;
    }
    if (navCategory != null) {
      payload['navCategory'] = navCategory;
    }

    return payload;
  }
}

class AdminLinkItem {
  AdminLinkItem({
    required this.id,
    required this.name,
    required this.url,
    this.description,
    this.image,
    this.icon,
    required this.sortOrder,
    required this.status,
    required this.target,
    required this.redirectType,
    required this.showUrl,
    this.email,
    this.note,
    this.seoTitle,
    this.seoKeywords,
    this.seoDescription,
    this.type,
    this.applicationStatus = 1,
    this.availabilityStatus = 'UNKNOWN',
    this.backlinkStatus = 'UNKNOWN',
    this.lastCheckedAt,
    this.placementType,
    this.placementUrl,
    this.placementPageName,
    this.placementDescription,
    this.referencedPostCount = 0,
    this.referenceCount = 0,
    this.monitoringEnabled = true,
    this.monitoringIntervalMinutes = 60,
    this.hideWhenBacklinkMissing = false,
    this.hideWhenOffline = false,
    this.monitoringKeywords = '',
    this.hideWhenKeywordFraudDetected = false,
    this.keywordFraudStatus = 'UNKNOWN',
    this.displayRegion = 'global',
    this.backlinkCheckUrls = const [],
    this.notifyOnBacklinkMissing = false,
    this.backlinkMissingGraceDays = 7,
    this.notifyOnOffline = false,
    this.offlineGraceDays = 7,
    this.notifyOnKeywordFraud = false,
    this.keywordFraudGraceDays = 7,
    this.autoHideMessage = '',
    this.navCategory,
    this.createdAt,
  });

  final int id;
  final String name;
  final String url;
  final String? description;
  final String? image;
  final String? icon;
  final int sortOrder;
  final int status;
  final String target;
  final int redirectType;
  final bool showUrl;
  final String? email;
  final String? note;
  final String? seoTitle;
  final String? seoKeywords;
  final String? seoDescription;
  final int? type;
  final int applicationStatus;
  final String availabilityStatus;
  final String backlinkStatus;
  final DateTime? lastCheckedAt;
  final String? placementType;
  final String? placementUrl;
  final String? placementPageName;
  final String? placementDescription;
  final int referencedPostCount;
  final int referenceCount;
  final bool monitoringEnabled;
  final int monitoringIntervalMinutes;
  final bool hideWhenBacklinkMissing;
  final bool hideWhenOffline;
  final String monitoringKeywords;
  final bool hideWhenKeywordFraudDetected;
  final String keywordFraudStatus;
  final String displayRegion;
  final List<String> backlinkCheckUrls;
  final bool notifyOnBacklinkMissing;
  final int backlinkMissingGraceDays;
  final bool notifyOnOffline;
  final int offlineGraceDays;
  final bool notifyOnKeywordFraud;
  final int keywordFraudGraceDays;
  final String autoHideMessage;
  final String? navCategory;
  final DateTime? createdAt;

  factory AdminLinkItem.fromMap(Map<String, dynamic> map) {
    return AdminLinkItem(
      id: toInt(map["id"]) ?? 0,
      name: map["name"]?.toString() ?? '',
      url: map["url"]?.toString() ?? '',
      description: map["description"]?.toString(),
      image: map["image"]?.toString(),
      icon: map["icon"]?.toString(),
      sortOrder: toInt(map["sortOrder"]) ?? 0,
      status: toInt(map["status"]) ?? 1,
      target: map["target"]?.toString() ?? '_blank',
      redirectType: toInt(map["redirectType"]) ?? 1,
      showUrl: toBool(map["showUrl"]) ?? true,
      email: map["email"]?.toString(),
      note: map["note"]?.toString(),
      seoTitle: map["seoTitle"]?.toString(),
      seoKeywords: map["seoKeywords"]?.toString(),
      seoDescription: map["seoDescription"]?.toString(),
      type: toInt(map["type"]),
      applicationStatus: toInt(map["applicationStatus"]) ?? 1,
      availabilityStatus: map["availabilityStatus"]?.toString() ?? 'UNKNOWN',
      backlinkStatus: map["backlinkStatus"]?.toString() ?? 'UNKNOWN',
      lastCheckedAt: parseDate(map["lastCheckedAt"]),
      placementType: map["placementType"]?.toString(),
      placementUrl: map["placementUrl"]?.toString(),
      placementPageName: map["placementPageName"]?.toString(),
      placementDescription: map["placementDescription"]?.toString(),
      referencedPostCount: toInt(map["referencedPostCount"]) ?? 0,
      referenceCount: toInt(map["referenceCount"]) ?? 0,
      monitoringEnabled: toBool(map["monitoringEnabled"]) ?? true,
      monitoringIntervalMinutes: toInt(map["monitoringIntervalMinutes"]) ?? 60,
      hideWhenBacklinkMissing: toBool(map["hideWhenBacklinkMissing"]) ?? false,
      hideWhenOffline: toBool(map["hideWhenOffline"]) ?? false,
      monitoringKeywords: map["monitoringKeywords"]?.toString() ?? '',
      hideWhenKeywordFraudDetected:
          toBool(map["hideWhenKeywordFraudDetected"]) ?? false,
      keywordFraudStatus: map["keywordFraudStatus"]?.toString() ?? 'UNKNOWN',
      displayRegion: map["displayRegion"]?.toString() ?? 'global',
      backlinkCheckUrls: toStringList(map["backlinkCheckUrls"]) ?? const [],
      notifyOnBacklinkMissing: toBool(map["notifyOnBacklinkMissing"]) ?? false,
      backlinkMissingGraceDays: toInt(map["backlinkMissingGraceDays"]) ?? 7,
      notifyOnOffline: toBool(map["notifyOnOffline"]) ?? false,
      offlineGraceDays: toInt(map["offlineGraceDays"]) ?? 7,
      notifyOnKeywordFraud: toBool(map["notifyOnKeywordFraud"]) ?? false,
      keywordFraudGraceDays: toInt(map["keywordFraudGraceDays"]) ?? 7,
      autoHideMessage: map["autoHideMessage"]?.toString() ?? '',
      navCategory: map["navCategory"]?.toString(),
      createdAt: parseDate(map["createdAt"]),
    );
  }
}

class LinkReferenceItem {
  LinkReferenceItem({
    required this.id,
    required this.postId,
    required this.postSlug,
    required this.postTitle,
    this.anchorText,
    required this.normalizedUrl,
    required this.referenceCount,
    this.updatedAt,
  });

  final int id;
  final int postId;
  final String postSlug;
  final String postTitle;
  final String? anchorText;
  final String normalizedUrl;
  final int referenceCount;
  final DateTime? updatedAt;

  factory LinkReferenceItem.fromMap(Map<String, dynamic> map) {
    return LinkReferenceItem(
      id: toInt(map['id']) ?? 0,
      postId: toInt(map['postId']) ?? 0,
      postSlug: map['postSlug']?.toString() ?? '',
      postTitle: map['postTitle']?.toString() ?? '',
      anchorText: map['anchorText']?.toString(),
      normalizedUrl: map['normalizedUrl']?.toString() ?? '',
      referenceCount: toInt(map['referenceCount']) ?? 0,
      updatedAt: parseDate(map['updatedAt']),
    );
  }
}

class LinkMonitorLogItem {
  LinkMonitorLogItem({
    required this.id,
    required this.linkId,
    required this.linkName,
    required this.checkTime,
    required this.checkSource,
    required this.ok,
    required this.loadTimeMs,
    required this.backlinkFound,
    required this.statusCode,
    required this.checkBatchId,
    required this.nodeId,
    required this.nodeName,
    this.errorMessage,
    this.keywordFraudDetected = false,
    this.detectionDetails = const {},
  });

  final int id;
  final int linkId;
  final String linkName;
  final DateTime? checkTime;
  final String checkSource;
  final bool ok;
  final int loadTimeMs;
  final bool backlinkFound;
  final int statusCode;
  final String checkBatchId;
  final String nodeId;
  final String nodeName;
  final String? errorMessage;
  final bool keywordFraudDetected;
  final Map<String, dynamic> detectionDetails;

  factory LinkMonitorLogItem.fromMap(Map<String, dynamic> map) {
    return LinkMonitorLogItem(
      id: toInt(map['id']) ?? 0,
      linkId: toInt(map['linkId']) ?? 0,
      linkName: map['linkName']?.toString() ?? '',
      checkTime: parseDate(map['checkTime']),
      checkSource: map['checkSource']?.toString() ?? 'UNKNOWN',
      ok: toBool(map['ok']) ?? false,
      loadTimeMs: toInt(map['loadTimeMs']) ?? 0,
      backlinkFound: toBool(map['backlinkFound']) ?? false,
      statusCode: toInt(map['statusCode']) ?? 0,
      checkBatchId: map['checkBatchId']?.toString() ?? '',
      nodeId: map['nodeId']?.toString() ?? '',
      nodeName: map['nodeName']?.toString() ?? '',
      errorMessage: map['errorMessage']?.toString(),
      keywordFraudDetected: toBool(map['keywordFraudDetected']) ?? false,
      detectionDetails: map['detectionDetails'] is Map
          ? Map<String, dynamic>.from(map['detectionDetails'] as Map)
          : const {},
    );
  }
}

class LinkCheckJobItem {
  LinkCheckJobItem({
    required this.jobId,
    required this.linkId,
    required this.status,
    this.startedAt,
    this.completedAt,
    this.errorMessage,
  });

  final String jobId;
  final int linkId;
  final String status;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final String? errorMessage;

  factory LinkCheckJobItem.fromMap(Map<String, dynamic> map) {
    return LinkCheckJobItem(
      jobId: map['jobId']?.toString() ?? '',
      linkId: toInt(map['linkId']) ?? 0,
      status: map['status']?.toString() ?? 'UNKNOWN',
      startedAt: parseDate(map['startedAt']),
      completedAt: parseDate(map['completedAt']),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

// ==================== 存储管理相关模型 ====================

class StorageClassItem {
  StorageClassItem({
    required this.id,
    required this.name,
    required this.displayName,
    required this.providerType,
    required this.isEnabled,
    required this.isPrimary,
    this.role,
    this.configJson,
    this.supportedTypes,
    this.cdnDomain,
    this.cdnEnabled,
    this.serviceRegion,
    this.contentRegions = const [],
    this.excludedContentRegions = const [],
    this.allowEncryptedBackup = false,
    this.priority,
  });

  final int? id;
  final String name;
  final String displayName;
  final String providerType;
  final bool isEnabled;
  final bool isPrimary;
  final String? role;
  final String? configJson;
  final String? supportedTypes;
  final String? cdnDomain;
  final bool? cdnEnabled;
  final String? serviceRegion;
  final List<String> contentRegions;
  final List<String> excludedContentRegions;
  final bool allowEncryptedBackup;
  final int? priority;

  String get providerTypeText {
    switch (providerType) {
      case 'aliyun_oss_v2':
      case 'oss_aliyun':
        return '阿里云 OSS v2';
      case 'local_fs':
        return '本地文件系统';
      default:
        return providerType;
    }
  }

  String get roleText {
    switch (role) {
      case 'primary':
        return '主写入存储';
      case 'origin':
        return '对象存储同步源';
      case 'backup':
        return '普通副本';
      case 'archive':
        return '归档存储';
      default:
        return role ?? '未设置';
    }
  }

  factory StorageClassItem.fromMap(Map<String, dynamic> map) {
    return StorageClassItem(
      id: toInt(map['id']),
      name: map['name']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? '',
      providerType: map['providerType']?.toString() ?? '',
      isEnabled: toBool(map['isEnabled']) ?? false,
      isPrimary: toBool(map['isPrimary']) ?? false,
      role: map['role']?.toString(),
      configJson: map['configJson']?.toString(),
      supportedTypes: _parseSupportedTypes(map['supportedTypes']),
      cdnDomain: map['cdnDomain']?.toString(),
      cdnEnabled: toBool(map['cdnEnabled']),
      serviceRegion: map['serviceRegion']?.toString(),
      contentRegions: toStringList(map['contentRegions']) ?? [],
      excludedContentRegions: toStringList(map['excludedContentRegions']) ?? [],
      allowEncryptedBackup: toBool(map['allowEncryptedBackup']) ?? false,
      priority: toInt(map['priority']),
    );
  }

  Map<String, dynamic> toCreateJson() {
    return {
      'name': name,
      'displayName': displayName,
      'providerType': providerType,
      'isEnabled': isEnabled,
      'isPrimary': isPrimary,
      if (role != null) 'role': role,
      if (configJson != null) 'configJson': configJson,
      if (supportedTypes != null) 'supportedTypes': supportedTypes,
      if (cdnDomain != null) 'cdnDomain': cdnDomain,
      if (cdnEnabled != null) 'cdnEnabled': cdnEnabled,
      if (serviceRegion != null) 'serviceRegion': serviceRegion,
      'contentRegions': contentRegions,
      'excludedContentRegions': excludedContentRegions,
      'allowEncryptedBackup': allowEncryptedBackup,
      if (priority != null) 'priority': priority,
    };
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'displayName': displayName,
      'isEnabled': isEnabled,
      if (role != null) 'role': role,
      if (configJson != null) 'configJson': configJson,
      if (supportedTypes != null) 'supportedTypes': supportedTypes,
      if (cdnDomain != null) 'cdnDomain': cdnDomain,
      if (cdnEnabled != null) 'cdnEnabled': cdnEnabled,
      if (serviceRegion != null) 'serviceRegion': serviceRegion,
      'contentRegions': contentRegions,
      'excludedContentRegions': excludedContentRegions,
      'allowEncryptedBackup': allowEncryptedBackup,
      if (priority != null) 'priority': priority,
    };
  }
}

class StorageSyncStatus {
  StorageSyncStatus({
    required this.totalMedia,
    required this.totalVariants,
    required this.syncedCount,
    required this.pendingCount,
    required this.failedCount,
    required this.details,
    required this.totalDetails,
    required this.page,
    required this.size,
  });

  final int totalMedia;
  final int totalVariants;
  final int syncedCount;
  final int pendingCount;
  final int failedCount;
  final List<MediaSyncDetail> details;
  final int totalDetails;
  final int page;
  final int size;

  double get syncPercent {
    if (totalVariants == 0) return 0;
    return syncedCount / totalVariants * 100;
  }

  factory StorageSyncStatus.fromMap(Map<String, dynamic> map) {
    final rawDetails = asDynamicList(map['details']) ?? [];
    return StorageSyncStatus(
      totalMedia: toInt(map['totalMedia']) ?? 0,
      totalVariants: toInt(map['totalVariants']) ?? 0,
      syncedCount: toInt(map['syncedCount']) ?? 0,
      pendingCount: toInt(map['pendingCount']) ?? 0,
      failedCount: toInt(map['failedCount']) ?? 0,
      details: rawDetails
          .map((e) => MediaSyncDetail.fromMap(toStringMap(e)))
          .toList(),
      totalDetails: toInt(map['totalDetails']) ?? 0,
      page: toInt(map['page']) ?? 0,
      size: toInt(map['size']) ?? 20,
    );
  }
}

class MediaSyncDetail {
  MediaSyncDetail({
    required this.mediaId,
    required this.fileName,
    required this.mimeType,
    this.storageClasses,
  });

  final int mediaId;
  final String fileName;
  final String mimeType;
  final Map<String, dynamic>? storageClasses;

  factory MediaSyncDetail.fromMap(Map<String, dynamic> map) {
    return MediaSyncDetail(
      mediaId: toInt(map['mediaId']) ?? 0,
      fileName: map['fileName']?.toString() ?? '',
      mimeType: map['mimeType']?.toString() ?? '',
      storageClasses: map['storageClasses'] is Map
          ? Map<String, dynamic>.from(map['storageClasses'] as Map)
          : null,
    );
  }
}

class StorageTestResult {
  StorageTestResult({required this.success, required this.message});

  final bool success;
  final String message;

  factory StorageTestResult.fromMap(Map<String, dynamic> map) {
    return StorageTestResult(
      success: toBool(map['success']) ?? false,
      message: map['message']?.toString() ?? '',
    );
  }
}

class ImageProcessingConfigItem {
  ImageProcessingConfigItem({
    required this.id,
    required this.configKey,
    required this.configValue,
    this.description,
    required this.version,
    required this.isFrozen,
  });

  final int id;
  final String configKey;
  final String configValue;
  final String? description;
  final int version;
  final bool isFrozen;

  factory ImageProcessingConfigItem.fromMap(Map<String, dynamic> map) {
    return ImageProcessingConfigItem(
      id: toInt(map['id']) ?? 0,
      configKey: map['configKey']?.toString() ?? '',
      configValue: map['configValue']?.toString() ?? '',
      description: map['description']?.toString(),
      version: toInt(map['version']) ?? 1,
      isFrozen: toBool(map['isFrozen']) ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'configKey': configKey,
      'configValue': configValue,
      if (description != null) 'description': description,
      'version': version,
    };
  }
}

class DeadLetterMessageItem {
  DeadLetterMessageItem({
    required this.id,
    required this.queueName,
    required this.payload,
    required this.errorReason,
    required this.retryCount,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String queueName;
  final String payload;
  final String? errorReason;
  final int retryCount;
  final int status;
  final DateTime createdAt;

  String get statusText {
    if (status == 0) return '待处理';
    if (status == 1) return '处理中';
    if (status == 2) return '已处理';
    if (status == 3) return '已忽略';
    return '未知';
  }

  factory DeadLetterMessageItem.fromMap(Map<String, dynamic> map) {
    return DeadLetterMessageItem(
      id: toInt(map['id']) ?? 0,
      queueName: map['queueName']?.toString() ?? '',
      payload: map['payload']?.toString() ?? '',
      errorReason: map['errorReason']?.toString(),
      retryCount: toInt(map['retryCount']) ?? 0,
      status: toInt(map['status']) ?? 0,
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }
}

class ImageProcessingMetadata {
  ImageProcessingMetadata({
    required this.key,
    required this.label,
    required this.type,
    this.description,
    this.min,
    this.max,
    this.testUrl,
  });

  final String key;
  final String label;
  final String type;
  final String? description;
  final num? min;
  final num? max;
  final String? testUrl;

  factory ImageProcessingMetadata.fromMap(Map<String, dynamic> map) {
    return ImageProcessingMetadata(
      key: map['key']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      type: map['type']?.toString() ?? 'text',
      description: map['description']?.toString(),
      min: map['min'] as num?,
      max: map['max'] as num?,
      testUrl: map['testUrl']?.toString(),
    );
  }
}

enum EdgeConnectionType { wesp, heartbeat, activePoll }

class EdgeNode {
  final String nodeId;
  final String name;
  final String? externalUrl;
  final String? apiUrl;
  final String? grpcAddress;
  @Deprecated('Use grpcAddress instead')
  final String? address;
  final BlogRegion region;
  final EdgeConnectionType connectionType;
  final DateTime? lastHeartbeat;
  final Map<String, String> metrics;
  final String status;
  final bool isEnabled;
  final String? certificateSerial;
  final DateTime? certificateExpiry;
  final bool certificateRevoked;
  final String? certificateBackupSerial;
  final DateTime? certificateBackupExpiry;
  final bool isTrusted;
  final int? edgeGrpcPort;

  EdgeNode({
    required this.nodeId,
    required this.name,
    this.externalUrl,
    this.apiUrl,
    this.grpcAddress,
    @Deprecated('Use grpcAddress instead') this.address,
    required this.region,
    required this.connectionType,
    this.lastHeartbeat,
    required this.metrics,
    required this.status,
    required this.isEnabled,
    this.certificateSerial,
    this.certificateExpiry,
    this.certificateRevoked = false,
    this.certificateBackupSerial,
    this.certificateBackupExpiry,
    this.isTrusted = false,
    this.edgeGrpcPort,
  });

  factory EdgeNode.fromJson(Map<String, dynamic> json) {
    return EdgeNode(
      nodeId: json['nodeId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      externalUrl: json['externalUrl']?.toString(),
      apiUrl: json['apiUrl']?.toString(),
      grpcAddress:
          json['grpcAddress']?.toString() ?? json['address']?.toString(),
      // ignore: deprecated_member_use_from_same_package
      address: json['address']?.toString(),
      region: BlogRegion.fromCode(json['region']?.toString() ?? 'global'),
      connectionType: _parseConnectionType(json['connectionType']),
      lastHeartbeat: parseDate(json['lastHeartbeat']),
      metrics:
          (json['metrics'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ) ??
          {},
      status: json['status']?.toString() ?? 'OFFLINE',
      isEnabled: json['isEnabled'] == true || json['enabled'] == true,
      certificateSerial: json['certificateSerial']?.toString(),
      certificateExpiry: parseDate(json['certificateExpiry']),
      certificateRevoked: json['certificateRevoked'] == true,
      certificateBackupSerial: json['certificateBackupSerial']?.toString(),
      certificateBackupExpiry: parseDate(json['certificateBackupExpiry']),
      isTrusted: json['isTrusted'] == true,
      edgeGrpcPort: json['edgeGrpcPort'] != null
          ? int.tryParse(json['edgeGrpcPort'].toString())
          : null,
    );
  }

  static EdgeConnectionType _parseConnectionType(dynamic value) {
    if (value == 'wesp' || value == 'WESP' || value == 'WESP_V1') {
      return EdgeConnectionType.wesp;
    }
    if (value == 'activePoll' || value == 'ACTIVE_POLL') {
      return EdgeConnectionType.activePoll;
    }
    return EdgeConnectionType.heartbeat;
  }

  Map<String, dynamic> toJson() {
    return {
      'nodeId': nodeId,
      'name': name,
      'externalUrl': externalUrl,
      'apiUrl': apiUrl,
      'grpcAddress': grpcAddress,
      'region': region.code,
      'connectionType': connectionType.name,
      'isEnabled': isEnabled,
      'edgeGrpcPort': edgeGrpcPort,
    };
  }
}

class EdgeNodeConnectionResult {
  EdgeNodeConnectionResult({
    required this.node,
    required this.targetUrl,
    required this.checks,
    required this.message,
  });

  final EdgeNode node;
  final String targetUrl;
  final Map<String, dynamic> checks;
  final String message;

  factory EdgeNodeConnectionResult.fromMap(Map<String, dynamic> map) {
    return EdgeNodeConnectionResult(
      node: EdgeNode.fromJson(_mapValue(map['node'])),
      targetUrl: map['targetUrl']?.toString() ?? '',
      checks: _mapValue(map['checks']),
      message: map['message']?.toString() ?? '节点已连接',
    );
  }
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return <String, dynamic>{};
}

class NodeDeploymentPackage {
  final String primaryCert;
  final String primaryKey;
  final String backupCert;
  final String backupKey;
  final String caCert;
  final String envFile;
  final String dockerCompose;

  NodeDeploymentPackage({
    required this.primaryCert,
    required this.primaryKey,
    required this.backupCert,
    required this.backupKey,
    required this.caCert,
    required this.envFile,
    required this.dockerCompose,
  });

  factory NodeDeploymentPackage.fromJson(Map<String, dynamic> json) {
    return NodeDeploymentPackage(
      primaryCert: json['primaryCert']?.toString() ?? '',
      primaryKey: json['primaryKey']?.toString() ?? '',
      backupCert: json['backupCert']?.toString() ?? '',
      backupKey: json['backupKey']?.toString() ?? '',
      caCert: json['caCert']?.toString() ?? '',
      envFile: json['envFile']?.toString() ?? '',
      dockerCompose: json['dockerCompose']?.toString() ?? '',
    );
  }
}

class EdgeSyncStatus {
  final int total;
  final int processed;
  final String status;
  final String? lastError;

  EdgeSyncStatus({
    required this.total,
    required this.processed,
    required this.status,
    this.lastError,
  });

  factory EdgeSyncStatus.fromMap(Map<String, dynamic> map) {
    return EdgeSyncStatus(
      total: toInt(map['total']) ?? 0,
      processed: toInt(map['processed']) ?? 0,
      status: map['status']?.toString() ?? 'IDLE',
      lastError: map['lastError']?.toString(),
    );
  }

  double get progress => total > 0 ? processed / total : 0.0;
}

class EdgeNodeDataStatus {
  EdgeNodeDataStatus({
    required this.nodeId,
    required this.nodeStatus,
    required this.enabled,
    required this.trusted,
    required this.persistentChannelOnline,
    required this.primaryOnline,
    required this.readOnly,
    required this.readOnlyMessage,
    this.channelConnectedAt,
    this.lastHeartbeat,
    required this.metrics,
    this.availability,
    this.syncProgress,
  });

  final String nodeId;
  final String nodeStatus;
  final bool enabled;
  final bool trusted;
  final bool persistentChannelOnline;
  final bool primaryOnline;
  final bool readOnly;
  final String readOnlyMessage;
  final DateTime? channelConnectedAt;
  final DateTime? lastHeartbeat;
  final Map<String, String> metrics;
  final EdgeNodeAvailabilityRates? availability;
  final EdgeSyncStatus? syncProgress;

  factory EdgeNodeDataStatus.fromMap(Map<String, dynamic> map) {
    final rawSyncProgress = map['syncProgress'];
    EdgeSyncStatus? parsedSyncProgress;
    if (rawSyncProgress is Map) {
      parsedSyncProgress = EdgeSyncStatus.fromMap(
        rawSyncProgress.map((key, value) => MapEntry(key.toString(), value)),
      );
    }

    EdgeNodeAvailabilityRates? parsedAvailability;
    final rawAvailability = map['availability'];
    if (rawAvailability is Map) {
      parsedAvailability = EdgeNodeAvailabilityRates.fromMap(
        rawAvailability.map((key, value) => MapEntry(key.toString(), value)),
      );
    }

    return EdgeNodeDataStatus(
      nodeId: map['nodeId']?.toString() ?? '',
      nodeStatus: map['nodeStatus']?.toString() ?? 'OFFLINE',
      enabled: toBool(map['enabled']) ?? false,
      trusted: toBool(map['trusted']) ?? false,
      persistentChannelOnline: toBool(map['persistentChannelOnline']) ?? false,
      primaryOnline: toBool(map['primaryOnline']) ?? false,
      readOnly: toBool(map['readOnly']) ?? true,
      readOnlyMessage: map['readOnlyMessage']?.toString() ?? '',
      channelConnectedAt: parseDate(map['channelConnectedAt']),
      lastHeartbeat: parseDate(map['lastHeartbeat']),
      metrics:
          (map['metrics'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          {},
      availability: parsedAvailability,
      syncProgress: parsedSyncProgress,
    );
  }
}

class EdgeNodeAvailabilityRates {
  EdgeNodeAvailabilityRates({
    required this.lastHour,
    required this.last24Hours,
    required this.last7Days,
    required this.last30Days,
  });

  final EdgeNodeAvailabilityRate lastHour;
  final EdgeNodeAvailabilityRate last24Hours;
  final EdgeNodeAvailabilityRate last7Days;
  final EdgeNodeAvailabilityRate last30Days;

  factory EdgeNodeAvailabilityRates.fromMap(Map<String, dynamic> map) {
    return EdgeNodeAvailabilityRates(
      lastHour: EdgeNodeAvailabilityRate.fromMap(
        _availabilityRateMap(map['lastHour']),
      ),
      last24Hours: EdgeNodeAvailabilityRate.fromMap(
        _availabilityRateMap(map['last24Hours']),
      ),
      last7Days: EdgeNodeAvailabilityRate.fromMap(
        _availabilityRateMap(map['last7Days']),
      ),
      last30Days: EdgeNodeAvailabilityRate.fromMap(
        _availabilityRateMap(map['last30Days']),
      ),
    );
  }
}

Map<String, dynamic> _availabilityRateMap(Object? value) {
  if (value is Map) {
    return value.map((key, mapValue) => MapEntry(key.toString(), mapValue));
  }
  return {};
}

class EdgeNodeAvailabilityRate {
  EdgeNodeAvailabilityRate({
    this.onlineRate,
    required this.totalSamples,
    required this.onlineSamples,
  });

  final double? onlineRate;
  final int totalSamples;
  final int onlineSamples;

  factory EdgeNodeAvailabilityRate.fromMap(Map<String, dynamic> map) {
    double? parsedOnlineRate;
    final rawOnlineRate = map['onlineRate'];
    if (rawOnlineRate is num) {
      parsedOnlineRate = rawOnlineRate.toDouble();
    }

    return EdgeNodeAvailabilityRate(
      onlineRate: parsedOnlineRate,
      totalSamples: toInt(map['totalSamples']) ?? 0,
      onlineSamples: toInt(map['onlineSamples']) ?? 0,
    );
  }
}

class EdgeNodeAvailabilityHistory {
  EdgeNodeAvailabilityHistory({
    required this.nodeId,
    required this.from,
    required this.to,
    required this.rates,
    required this.samples,
    required this.onlinePeriods,
    required this.calendarDays,
  });

  final String nodeId;
  final DateTime? from;
  final DateTime? to;
  final EdgeNodeAvailabilityRates rates;
  final List<EdgeNodeAvailabilitySamplePoint> samples;
  final List<EdgeNodeOnlinePeriod> onlinePeriods;
  final List<EdgeNodeAvailabilityCalendarDay> calendarDays;

  factory EdgeNodeAvailabilityHistory.fromMap(Map<String, dynamic> map) {
    final List<EdgeNodeAvailabilitySamplePoint> parsedSamples = [];
    final rawSamples = asDynamicList(map['samples']) ?? [];
    for (int index = 0; index < rawSamples.length; index++) {
      final rawSample = rawSamples[index];
      if (rawSample is Map) {
        parsedSamples.add(
          EdgeNodeAvailabilitySamplePoint.fromMap(
            rawSample.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    }

    final List<EdgeNodeOnlinePeriod> parsedOnlinePeriods = [];
    final rawOnlinePeriods = asDynamicList(map['onlinePeriods']) ?? [];
    for (int index = 0; index < rawOnlinePeriods.length; index++) {
      final rawPeriod = rawOnlinePeriods[index];
      if (rawPeriod is Map) {
        parsedOnlinePeriods.add(
          EdgeNodeOnlinePeriod.fromMap(
            rawPeriod.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    }

    final List<EdgeNodeAvailabilityCalendarDay> parsedCalendarDays = [];
    final rawCalendarDays = asDynamicList(map['calendarDays']) ?? [];
    for (int index = 0; index < rawCalendarDays.length; index++) {
      final rawDay = rawCalendarDays[index];
      if (rawDay is Map) {
        parsedCalendarDays.add(
          EdgeNodeAvailabilityCalendarDay.fromMap(
            rawDay.map((key, value) => MapEntry(key.toString(), value)),
          ),
        );
      }
    }

    return EdgeNodeAvailabilityHistory(
      nodeId: map['nodeId']?.toString() ?? '',
      from: parseDate(map['from']),
      to: parseDate(map['to']),
      rates: EdgeNodeAvailabilityRates.fromMap(
        _availabilityRateMap(map['rates']),
      ),
      samples: parsedSamples,
      onlinePeriods: parsedOnlinePeriods,
      calendarDays: parsedCalendarDays,
    );
  }
}

class EdgeNodeAvailabilitySamplePoint {
  EdgeNodeAvailabilitySamplePoint({
    required this.sampledAt,
    required this.online,
    this.latencyMs,
  });

  final DateTime? sampledAt;
  final bool online;
  final int? latencyMs;

  factory EdgeNodeAvailabilitySamplePoint.fromMap(Map<String, dynamic> map) {
    return EdgeNodeAvailabilitySamplePoint(
      sampledAt: parseDate(map['sampledAt']),
      online: toBool(map['online']) ?? false,
      latencyMs: toInt(map['latencyMs']),
    );
  }
}

class EdgeNodeOnlinePeriod {
  EdgeNodeOnlinePeriod({required this.startAt, required this.endAt});

  final DateTime? startAt;
  final DateTime? endAt;

  factory EdgeNodeOnlinePeriod.fromMap(Map<String, dynamic> map) {
    return EdgeNodeOnlinePeriod(
      startAt: parseDate(map['startAt']),
      endAt: parseDate(map['endAt']),
    );
  }
}

class EdgeNodeAvailabilityCalendarDay {
  EdgeNodeAvailabilityCalendarDay({
    required this.date,
    this.onlineRate,
    required this.totalSamples,
    required this.onlineSamples,
  });

  final String date;
  final double? onlineRate;
  final int totalSamples;
  final int onlineSamples;

  factory EdgeNodeAvailabilityCalendarDay.fromMap(Map<String, dynamic> map) {
    double? parsedOnlineRate;
    final rawOnlineRate = map['onlineRate'];
    if (rawOnlineRate is num) {
      parsedOnlineRate = rawOnlineRate.toDouble();
    }

    return EdgeNodeAvailabilityCalendarDay(
      date: map['date']?.toString() ?? '',
      onlineRate: parsedOnlineRate,
      totalSamples: toInt(map['totalSamples']) ?? 0,
      onlineSamples: toInt(map['onlineSamples']) ?? 0,
    );
  }
}

class NodeCertificateResponse {
  final String nodeId;
  final String primaryCertificatePem;
  final String primaryPrivateKeyPem;
  final String backupCertificatePem;
  final String backupPrivateKeyPem;
  final String caCertificatePem;
  final DateTime primaryExpiry;
  final DateTime backupExpiry;

  NodeCertificateResponse({
    required this.nodeId,
    required this.primaryCertificatePem,
    required this.primaryPrivateKeyPem,
    required this.backupCertificatePem,
    required this.backupPrivateKeyPem,
    required this.caCertificatePem,
    required this.primaryExpiry,
    required this.backupExpiry,
  });

  factory NodeCertificateResponse.fromMap(Map<String, dynamic> map) {
    return NodeCertificateResponse(
      nodeId: map['nodeId']?.toString() ?? '',
      primaryCertificatePem: map['primaryCertificatePem']?.toString() ?? '',
      primaryPrivateKeyPem: map['primaryPrivateKeyPem']?.toString() ?? '',
      backupCertificatePem: map['backupCertificatePem']?.toString() ?? '',
      backupPrivateKeyPem: map['backupPrivateKeyPem']?.toString() ?? '',
      caCertificatePem: map['caCertificatePem']?.toString() ?? '',
      primaryExpiry: parseDate(map['primaryExpiry']) ?? DateTime.now(),
      backupExpiry: parseDate(map['backupExpiry']) ?? DateTime.now(),
    );
  }
}

class RegionRule {
  final int? id;
  final String name;
  final String ruleType;
  final String pattern;
  final String region;
  final int priority;
  final bool isEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  RegionRule({
    this.id,
    required this.name,
    required this.ruleType,
    required this.pattern,
    required this.region,
    this.priority = 0,
    this.isEnabled = true,
    this.createdAt,
    this.updatedAt,
  });

  factory RegionRule.fromJson(Map<String, dynamic> json) {
    return RegionRule(
      id: toInt(json['id']),
      name: json['name']?.toString() ?? '',
      ruleType: json['ruleType']?.toString() ?? '',
      pattern: json['pattern']?.toString() ?? '',
      region: json['region']?.toString() ?? '',
      priority: toInt(json['priority']) ?? 0,
      isEnabled: toBool(json['isEnabled']) ?? true,
      createdAt: parseDate(json['createdAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'ruleType': ruleType,
      'pattern': pattern,
      'region': region,
      'priority': priority,
      'isEnabled': isEnabled,
    };
  }
}

class RegionLanguageSetting {
  final String region;
  final String displayName;
  final String defaultLanguage;
  final bool overridden;

  RegionLanguageSetting({
    required this.region,
    required this.displayName,
    required this.defaultLanguage,
    this.overridden = false,
  });

  factory RegionLanguageSetting.fromJson(Map<String, dynamic> json) {
    return RegionLanguageSetting(
      region: json['region']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      defaultLanguage: json['defaultLanguage']?.toString() ?? 'zh-cn',
      overridden: toBool(json['overridden']) ?? false,
    );
  }
}

class TranslationItem {
  const TranslationItem({
    required this.id,
    required this.slug,
    required this.title,
    required this.status,
    required this.hasPublishedRevision,
    required this.currentRevisionPublished,
    required this.revisionNumber,
    required this.languages,
    required this.sourceLanguage,
    required this.translated,
    this.outdated = false,
    this.outdatedParagraphs = 0,
    this.totalParagraphs = 0,
    this.publishedAt,
    this.updatedAt,
  });

  final int id;
  final String slug;
  final Map<String, String> title;
  final int status;
  final bool hasPublishedRevision;
  final bool currentRevisionPublished;
  final int revisionNumber;
  final List<String> languages;
  final String sourceLanguage;
  final bool translated;
  final bool outdated;
  final int outdatedParagraphs;
  final int totalParagraphs;
  final DateTime? publishedAt;
  final DateTime? updatedAt;

  String get displayTitle {
    for (final key in ['zh-cn', 'zh-CN', 'en-US', 'en-us']) {
      final value = title[key];
      if (value != null && value.trim().isNotEmpty) return value;
    }
    return title.isEmpty ? slug : title.values.first;
  }

  factory TranslationItem.fromMap(Map<String, dynamic> map) {
    return TranslationItem(
      id: toInt(map['id']) ?? 0,
      slug: map['slug']?.toString() ?? '',
      title: toStringMap(map['title']),
      status: toInt(map['status']) ?? 0,
      hasPublishedRevision: map['hasPublishedRevision'] == true,
      currentRevisionPublished: map['currentRevisionPublished'] == true,
      revisionNumber: toInt(map['revisionNumber']) ?? 0,
      languages: (asDynamicList(map['languages']) ?? [])
          .map((e) => e.toString())
          .where((value) => value.isNotEmpty)
          .toList(),
      sourceLanguage: map['sourceLanguage']?.toString() ?? '',
      translated: map['translated'] == true,
      outdated: map['outdated'] == true,
      outdatedParagraphs: toInt(map['outdatedParagraphs']) ?? 0,
      totalParagraphs: toInt(map['totalParagraphs']) ?? 0,
      publishedAt: map['publishedAt'] == null
          ? null
          : DateTime.tryParse(map['publishedAt'].toString()),
      updatedAt: map['updatedAt'] == null
          ? null
          : DateTime.tryParse(map['updatedAt'].toString()),
    );
  }
}

class TranslationPageResult {
  const TranslationPageResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.targetLanguage,
  });

  final List<TranslationItem> items;
  final int total;
  final int page;
  final int pageSize;
  final String targetLanguage;

  factory TranslationPageResult.fromMap(Map<String, dynamic> map) {
    return TranslationPageResult(
      items: (asDynamicList(map['items']) ?? [])
          .map((e) => TranslationItem.fromMap(toDynamicMap(e)))
          .toList(),
      total: toInt(map['total']) ?? 0,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? 20,
      targetLanguage: map['targetLanguage']?.toString() ?? 'en-US',
    );
  }
}

class TranslatePostOutcome {
  const TranslatePostOutcome({
    required this.postId,
    required this.slug,
    required this.sourceLanguage,
    required this.targetLanguage,
    required this.translated,
    required this.skipped,
    required this.published,
    this.revisionNumber,
    this.message,
  });

  final int postId;
  final String slug;
  final String sourceLanguage;
  final String targetLanguage;
  final bool translated;
  final bool skipped;
  final bool published;
  final int? revisionNumber;
  final String? message;

  factory TranslatePostOutcome.fromMap(Map<String, dynamic> map) {
    return TranslatePostOutcome(
      postId: toInt(map['postId']) ?? 0,
      slug: map['slug']?.toString() ?? '',
      sourceLanguage: map['sourceLanguage']?.toString() ?? '',
      targetLanguage: map['targetLanguage']?.toString() ?? '',
      translated: map['translated'] == true,
      skipped: map['skipped'] == true,
      published: map['published'] == true,
      revisionNumber: toInt(map['revisionNumber']),
      message: map['message']?.toString(),
    );
  }
}

class BatchTranslateOutcome {
  const BatchTranslateOutcome({
    required this.requested,
    required this.translated,
    required this.skipped,
    required this.failed,
    required this.results,
    required this.errors,
  });

  final int requested;
  final int translated;
  final int skipped;
  final int failed;
  final List<TranslatePostOutcome> results;
  final List<String> errors;

  factory BatchTranslateOutcome.fromMap(Map<String, dynamic> map) {
    return BatchTranslateOutcome(
      requested: toInt(map['requested']) ?? 0,
      translated: toInt(map['translated']) ?? 0,
      skipped: toInt(map['skipped']) ?? 0,
      failed: toInt(map['failed']) ?? 0,
      results: (asDynamicList(map['results']) ?? [])
          .map((e) => TranslatePostOutcome.fromMap(toDynamicMap(e)))
          .toList(),
      errors: (asDynamicList(map['errors']) ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AiCompletionResult {
  const AiCompletionResult({
    required this.text,
    this.provider,
    this.modelId,
    this.totalTokens = 0,
  });

  final String text;
  final String? provider;
  final String? modelId;
  final int totalTokens;

  factory AiCompletionResult.fromMap(Map<String, dynamic> map) {
    return AiCompletionResult(
      text: map['text']?.toString() ?? '',
      provider: map['provider']?.toString(),
      modelId: map['modelId']?.toString(),
      totalTokens: toInt(map['totalTokens']) ?? 0,
    );
  }
}

class TranslationTaskItem {
  const TranslationTaskItem({
    required this.id,
    required this.postId,
    required this.targetLanguage,
    this.sourceLanguage,
    required this.overwrite,
    required this.status,
    this.message,
    this.revisionNumber,
    required this.published,
    required this.attempts,
    this.batchId,
    this.createdAt,
    this.startedAt,
    this.finishedAt,
  });

  final int id;
  final int postId;
  final String targetLanguage;
  final String? sourceLanguage;
  final bool overwrite;
  final String status;
  final String? message;
  final int? revisionNumber;
  final bool published;
  final int attempts;
  final String? batchId;
  final DateTime? createdAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  bool get isActive => status == 'QUEUED' || status == 'RUNNING';

  factory TranslationTaskItem.fromMap(Map<String, dynamic> map) {
    return TranslationTaskItem(
      id: toInt(map['id']) ?? 0,
      postId: toInt(map['postId']) ?? 0,
      targetLanguage: map['targetLanguage']?.toString() ?? '',
      sourceLanguage: map['sourceLanguage']?.toString(),
      overwrite: map['overwrite'] == true,
      status: map['status']?.toString() ?? 'QUEUED',
      message: map['message']?.toString(),
      revisionNumber: toInt(map['revisionNumber']),
      published: map['published'] == true,
      attempts: toInt(map['attempts']) ?? 0,
      batchId: map['batchId']?.toString(),
      createdAt: map['createdAt'] == null
          ? null
          : DateTime.tryParse(map['createdAt'].toString()),
      startedAt: map['startedAt'] == null
          ? null
          : DateTime.tryParse(map['startedAt'].toString()),
      finishedAt: map['finishedAt'] == null
          ? null
          : DateTime.tryParse(map['finishedAt'].toString()),
    );
  }
}

class TranslationBatchStatus {
  const TranslationBatchStatus({
    this.batchId,
    required this.tasks,
    required this.total,
    required this.queued,
    required this.running,
    required this.succeeded,
    required this.skipped,
    required this.failed,
  });

  final String? batchId;
  final List<TranslationTaskItem> tasks;
  final int total;
  final int queued;
  final int running;
  final int succeeded;
  final int skipped;
  final int failed;

  bool get active => queued > 0 || running > 0;
  int get finished => succeeded + skipped + failed;

  TranslationTaskItem? taskForPost(int postId) {
    for (final task in tasks) {
      if (task.postId == postId) return task;
    }
    return null;
  }

  factory TranslationBatchStatus.fromMap(Map<String, dynamic> map) {
    return TranslationBatchStatus(
      batchId: map['batchId']?.toString(),
      tasks: (asDynamicList(map['tasks']) ?? [])
          .map((e) => TranslationTaskItem.fromMap(toDynamicMap(e)))
          .toList(),
      total: toInt(map['total']) ?? 0,
      queued: toInt(map['queued']) ?? 0,
      running: toInt(map['running']) ?? 0,
      succeeded: toInt(map['succeeded']) ?? 0,
      skipped: toInt(map['skipped']) ?? 0,
      failed: toInt(map['failed']) ?? 0,
    );
  }
}

class AutoTranslationStatus {
  const AutoTranslationStatus({
    required this.enabled,
    required this.targetLanguage,
    required this.pendingCount,
    required this.queuedCount,
    required this.runningCount,
    this.lastPollAt,
  });

  final bool enabled;
  final String targetLanguage;
  final int pendingCount;
  final int queuedCount;
  final int runningCount;
  final DateTime? lastPollAt;

  factory AutoTranslationStatus.fromMap(Map<String, dynamic> map) {
    return AutoTranslationStatus(
      enabled: toBool(map['enabled']) ?? false,
      targetLanguage: map['targetLanguage']?.toString() ?? 'en-US',
      pendingCount: toInt(map['pendingCount']) ?? 0,
      queuedCount: toInt(map['queuedCount']) ?? 0,
      runningCount: toInt(map['runningCount']) ?? 0,
      lastPollAt: map['lastPollAt'] != null
          ? DateTime.tryParse(map['lastPollAt'].toString())
          : null,
    );
  }
}

class DatabaseTableStorageItem {
  const DatabaseTableStorageItem({
    required this.schema,
    required this.tableName,
    required this.totalBytes,
    required this.dataBytes,
    required this.indexBytes,
    required this.toastBytes,
    required this.estimatedRows,
    required this.sharePercent,
  });

  final String schema;
  final String tableName;
  final int totalBytes;
  final int dataBytes;
  final int indexBytes;
  final int toastBytes;
  final int estimatedRows;
  final double sharePercent;

  String get qualifiedName =>
      schema.isEmpty || schema == 'public' ? tableName : '$schema.$tableName';

  factory DatabaseTableStorageItem.fromMap(Map<String, dynamic> map) {
    final rawShare = map['sharePercent'];
    final sharePercent = rawShare is num
        ? rawShare.toDouble()
        : double.tryParse(rawShare?.toString() ?? '') ?? 0.0;
    return DatabaseTableStorageItem(
      schema: map['schema']?.toString() ?? 'public',
      tableName: map['tableName']?.toString() ?? '',
      totalBytes: toInt(map['totalBytes']) ?? 0,
      dataBytes: toInt(map['dataBytes']) ?? 0,
      indexBytes: toInt(map['indexBytes']) ?? 0,
      toastBytes: toInt(map['toastBytes']) ?? 0,
      estimatedRows: toInt(map['estimatedRows']) ?? 0,
      sharePercent: sharePercent,
    );
  }
}

class DatabaseStorageReport {
  const DatabaseStorageReport({
    required this.databaseName,
    required this.databaseTotalBytes,
    required this.tableTotalBytes,
    required this.tableDataBytes,
    required this.tableIndexBytes,
    required this.tableToastBytes,
    required this.tableCount,
    this.collectedAt,
    required this.tables,
  });

  final String databaseName;
  final int databaseTotalBytes;
  final int tableTotalBytes;
  final int tableDataBytes;
  final int tableIndexBytes;
  final int tableToastBytes;
  final int tableCount;
  final DateTime? collectedAt;
  final List<DatabaseTableStorageItem> tables;

  factory DatabaseStorageReport.fromMap(Map<String, dynamic> map) {
    final rawTables = map['tables'];
    final tables = rawTables is List
        ? rawTables
              .whereType<Map>()
              .map(
                (item) => DatabaseTableStorageItem.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : <DatabaseTableStorageItem>[];
    return DatabaseStorageReport(
      databaseName: map['databaseName']?.toString() ?? '',
      databaseTotalBytes: toInt(map['databaseTotalBytes']) ?? 0,
      tableTotalBytes: toInt(map['tableTotalBytes']) ?? 0,
      tableDataBytes: toInt(map['tableDataBytes']) ?? 0,
      tableIndexBytes: toInt(map['tableIndexBytes']) ?? 0,
      tableToastBytes: toInt(map['tableToastBytes']) ?? 0,
      tableCount: toInt(map['tableCount']) ?? tables.length,
      collectedAt: map['collectedAt'] != null
          ? DateTime.tryParse(map['collectedAt'].toString())
          : null,
      tables: tables,
    );
  }
}

class WespEgressServiceDescriptor {
  const WespEgressServiceDescriptor({
    required this.key,
    required this.label,
    required this.description,
  });

  final String key;
  final String label;
  final String description;

  factory WespEgressServiceDescriptor.fromMap(Map<String, dynamic> map) {
    return WespEgressServiceDescriptor(
      key: map['key']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
    );
  }
}

class WespEgressRouteConfig {
  const WespEgressRouteConfig({
    required this.enabled,
    required this.nodeIds,
    required this.strategy,
    required this.fallbackToDirect,
  });

  final bool enabled;
  final List<String> nodeIds;
  final String strategy;
  final bool fallbackToDirect;

  factory WespEgressRouteConfig.empty() => const WespEgressRouteConfig(
    enabled: false,
    nodeIds: <String>[],
    strategy: 'FAILOVER',
    fallbackToDirect: false,
  );

  factory WespEgressRouteConfig.fromMap(Map<String, dynamic> map) {
    final rawIds = map['nodeIds'] ?? map['node_ids'];
    final ids = rawIds is List
        ? rawIds.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];
    return WespEgressRouteConfig(
      enabled: map['enabled'] == true,
      nodeIds: ids,
      strategy: map['strategy']?.toString().isNotEmpty == true
          ? map['strategy'].toString()
          : 'FAILOVER',
      fallbackToDirect:
          map['fallbackToDirect'] == true || map['fallback_to_direct'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'nodeIds': nodeIds,
    'strategy': strategy,
    'fallbackToDirect': fallbackToDirect,
  };

  WespEgressRouteConfig copyWith({
    bool? enabled,
    List<String>? nodeIds,
    String? strategy,
    bool? fallbackToDirect,
  }) {
    return WespEgressRouteConfig(
      enabled: enabled ?? this.enabled,
      nodeIds: nodeIds ?? this.nodeIds,
      strategy: strategy ?? this.strategy,
      fallbackToDirect: fallbackToDirect ?? this.fallbackToDirect,
    );
  }
}

class WespEgressAvailableNode {
  const WespEgressAvailableNode({
    required this.nodeId,
    required this.name,
    required this.region,
    required this.status,
    required this.enabled,
    required this.reachable,
  });

  final String nodeId;
  final String name;
  final String region;
  final String status;
  final bool enabled;
  final bool reachable;

  factory WespEgressAvailableNode.fromMap(Map<String, dynamic> map) {
    return WespEgressAvailableNode(
      nodeId: map['nodeId']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      region: map['region']?.toString() ?? 'GLOBAL',
      status: map['status']?.toString() ?? 'OFFLINE',
      enabled: map['enabled'] == true,
      reachable: map['reachable'] == true,
    );
  }
}

class WespApiEgressConfig {
  const WespApiEgressConfig({
    required this.services,
    required this.routes,
    required this.availableNodes,
  });

  final List<WespEgressServiceDescriptor> services;
  final Map<String, WespEgressRouteConfig> routes;
  final List<WespEgressAvailableNode> availableNodes;

  factory WespApiEgressConfig.fromMap(Map<String, dynamic> map) {
    final rawServices = map['services'];
    final services = rawServices is List
        ? rawServices
              .whereType<Map>()
              .map(
                (item) => WespEgressServiceDescriptor.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : <WespEgressServiceDescriptor>[];

    final rawRoutes = map['routes'];
    final routes = <String, WespEgressRouteConfig>{};
    if (rawRoutes is Map) {
      rawRoutes.forEach((key, value) {
        if (value is Map) {
          routes[key.toString()] = WespEgressRouteConfig.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      });
    }

    final rawNodes = map['availableNodes'];
    final nodes = rawNodes is List
        ? rawNodes
              .whereType<Map>()
              .map(
                (item) => WespEgressAvailableNode.fromMap(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
        : <WespEgressAvailableNode>[];

    return WespApiEgressConfig(
      services: services,
      routes: routes,
      availableNodes: nodes,
    );
  }
}

class WespEgressProbeResult {
  const WespEgressProbeResult({
    required this.reachable,
    required this.enabled,
    required this.nodeId,
    required this.latencyMs,
    required this.maxRequestBytes,
    required this.maxResponseBytes,
    required this.maxTimeoutSeconds,
    required this.message,
  });

  final bool reachable;
  final bool enabled;
  final String nodeId;
  final int latencyMs;
  final int maxRequestBytes;
  final int maxResponseBytes;
  final int maxTimeoutSeconds;
  final String message;

  factory WespEgressProbeResult.fromMap(Map<String, dynamic> map) {
    return WespEgressProbeResult(
      reachable: map['reachable'] == true,
      enabled: map['enabled'] == true,
      nodeId: map['nodeId']?.toString() ?? '',
      latencyMs: toInt(map['latencyMs']) ?? 0,
      maxRequestBytes: toInt(map['maxRequestBytes']) ?? 0,
      maxResponseBytes: toInt(map['maxResponseBytes']) ?? 0,
      maxTimeoutSeconds: toInt(map['maxTimeoutSeconds']) ?? 0,
      message: map['message']?.toString() ?? '',
    );
  }
}

class AdItem {
  const AdItem({
    required this.id,
    required this.title,
    this.description,
    required this.creativeType,
    this.imageUrl,
    this.mediaId,
    required this.targetUrl,
    this.badgeText,
    this.ctaText,
    required this.openInNewTab,
    required this.enabled,
    this.startsAt,
    this.endsAt,
    this.rawPromoText,
    required this.clickCount,
    this.createdAt,
    this.updatedAt,
    this.boundSlots = const [],
  });

  final int id;
  final String title;
  final String? description;
  final String creativeType;
  final String? imageUrl;
  final int? mediaId;
  final String targetUrl;
  final String? badgeText;
  final String? ctaText;
  final bool openInNewTab;
  final bool enabled;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final String? rawPromoText;
  final int clickCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final List<String> boundSlots;

  factory AdItem.fromMap(Map<String, dynamic> map) {
    return AdItem(
      id: toInt(map['id']) ?? 0,
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString(),
      creativeType: map['creativeType']?.toString() ?? 'IMAGE',
      imageUrl: map['imageUrl']?.toString(),
      mediaId: toInt(map['mediaId']),
      targetUrl: map['targetUrl']?.toString() ?? '',
      badgeText: map['badgeText']?.toString(),
      ctaText: map['ctaText']?.toString(),
      openInNewTab: toBool(map['openInNewTab']) ?? true,
      enabled: toBool(map['enabled']) ?? true,
      startsAt: parseDate(map['startsAt']),
      endsAt: parseDate(map['endsAt']),
      rawPromoText: map['rawPromoText']?.toString(),
      clickCount: toInt(map['clickCount']) ?? 0,
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
      boundSlots: toStringList(map['boundSlots']) ?? const [],
    );
  }
}

class AdPlacementItem {
  const AdPlacementItem({
    required this.id,
    required this.adId,
    required this.sortOrder,
    required this.enabled,
    required this.adTitle,
    required this.adCreativeType,
    this.adImageUrl,
    required this.adTargetUrl,
    required this.adEnabled,
  });

  final int id;
  final int adId;
  final int sortOrder;
  final bool enabled;
  final String adTitle;
  final String adCreativeType;
  final String? adImageUrl;
  final String adTargetUrl;
  final bool adEnabled;

  factory AdPlacementItem.fromMap(Map<String, dynamic> map) {
    return AdPlacementItem(
      id: toInt(map['id']) ?? 0,
      adId: toInt(map['adId']) ?? 0,
      sortOrder: toInt(map['sortOrder']) ?? 0,
      enabled: toBool(map['enabled']) ?? true,
      adTitle: map['adTitle']?.toString() ?? '',
      adCreativeType: map['adCreativeType']?.toString() ?? 'IMAGE',
      adImageUrl: map['adImageUrl']?.toString(),
      adTargetUrl: map['adTargetUrl']?.toString() ?? '',
      adEnabled: toBool(map['adEnabled']) ?? true,
    );
  }
}

class AdPlacement {
  const AdPlacement({
    required this.id,
    required this.slotKey,
    required this.name,
    this.description,
    required this.pageScope,
    required this.enabled,
    required this.rotationMode,
    required this.autoplayIntervalMs,
    required this.showIndicators,
    required this.showControls,
    required this.maxHeight,
    required this.device,
    required this.inFeedStartIndex,
    required this.inFeedInterval,
    required this.inFeedMaxCount,
    this.updatedAt,
    this.items = const [],
  });

  final int id;
  final String slotKey;
  final String name;
  final String? description;
  final String pageScope;
  final bool enabled;
  final String rotationMode;
  final int autoplayIntervalMs;
  final bool showIndicators;
  final bool showControls;
  final int maxHeight;
  final String device;
  final int inFeedStartIndex;
  final int inFeedInterval;
  final int inFeedMaxCount;
  final DateTime? updatedAt;
  final List<AdPlacementItem> items;

  factory AdPlacement.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    return AdPlacement(
      id: toInt(map['id']) ?? 0,
      slotKey: map['slotKey']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString(),
      pageScope: map['pageScope']?.toString() ?? 'global',
      enabled: toBool(map['enabled']) ?? true,
      rotationMode: map['rotationMode']?.toString() ?? 'CAROUSEL',
      autoplayIntervalMs: toInt(map['autoplayIntervalMs']) ?? 5000,
      showIndicators: toBool(map['showIndicators']) ?? true,
      showControls: toBool(map['showControls']) ?? true,
      maxHeight: toInt(map['maxHeight']) ?? 220,
      device: map['device']?.toString() ?? 'all',
      inFeedStartIndex: toInt(map['inFeedStartIndex']) ?? 2,
      inFeedInterval: toInt(map['inFeedInterval']) ?? 3,
      inFeedMaxCount: toInt(map['inFeedMaxCount']) ?? 3,
      updatedAt: parseDate(map['updatedAt']),
      items: rawItems
          .whereType<Map>()
          .map((e) => AdPlacementItem.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class TextTemplateReference {
  const TextTemplateReference({
    required this.postId,
    required this.postSlug,
    required this.postTitle,
    required this.postStatus,
    required this.occurrenceCount,
    this.referencedAt,
  });

  final int postId;
  final String postSlug;
  final String postTitle;
  final String postStatus;
  final int occurrenceCount;
  final DateTime? referencedAt;

  factory TextTemplateReference.fromMap(Map<String, dynamic> map) {
    return TextTemplateReference(
      postId: toInt(map['postId']) ?? 0,
      postSlug: map['postSlug']?.toString() ?? '',
      postTitle: map['postTitle']?.toString() ?? '',
      postStatus: map['postStatus']?.toString() ?? 'DRAFT',
      occurrenceCount: toInt(map['occurrenceCount']) ?? 1,
      referencedAt: parseDate(map['referencedAt']),
    );
  }
}

class TextTemplateItem {
  const TextTemplateItem({
    required this.id,
    required this.name,
    required this.slug,
    this.description,
    required this.content,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.createdAt,
    this.updatedAt,
    required this.referenced,
    required this.referenceCount,
    required this.totalOccurrences,
    this.references = const [],
  });

  final int id;
  final String name;
  final String slug;
  final String? description;
  final String content;
  final int? createdBy;
  final String? createdByName;
  final int? updatedBy;
  final String? updatedByName;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool referenced;
  final int referenceCount;
  final int totalOccurrences;
  final List<TextTemplateReference> references;

  String get shortcode => '[text-template id=$id]';

  factory TextTemplateItem.fromMap(Map<String, dynamic> map) {
    final rawRefs = map['references'] is List
        ? map['references'] as List
        : const [];
    final refs = rawRefs
        .whereType<Map>()
        .map((e) => TextTemplateReference.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    final refCount = toInt(map['referenceCount']) ?? refs.length;
    return TextTemplateItem(
      id: toInt(map['id']) ?? 0,
      name: map['name']?.toString() ?? '',
      slug: map['slug']?.toString() ?? '',
      description: map['description']?.toString(),
      content: map['content']?.toString() ?? '',
      createdBy: toInt(map['createdBy']),
      createdByName: map['createdByName']?.toString(),
      updatedBy: toInt(map['updatedBy']),
      updatedByName: map['updatedByName']?.toString(),
      createdAt: parseDate(map['createdAt']),
      updatedAt: parseDate(map['updatedAt']),
      referenced: toBool(map['referenced']) ?? (refCount > 0),
      referenceCount: refCount,
      totalOccurrences: toInt(map['totalOccurrences']) ?? refCount,
      references: refs,
    );
  }
}

class TextTemplateListResult {
  const TextTemplateListResult({
    required this.items,
    required this.total,
    required this.page,
    required this.pageSize,
    required this.totalTemplates,
    required this.referencedTemplates,
    required this.unreferencedTemplates,
  });

  final List<TextTemplateItem> items;
  final int total;
  final int page;
  final int pageSize;
  final int totalTemplates;
  final int referencedTemplates;
  final int unreferencedTemplates;

  factory TextTemplateListResult.fromMap(Map<String, dynamic> map) {
    final rawItems = map['items'] is List ? map['items'] as List : const [];
    final items = rawItems
        .whereType<Map>()
        .map((e) => TextTemplateItem.fromMap(Map<String, dynamic>.from(e)))
        .toList();
    final total = toInt(map['total']) ?? items.length;
    return TextTemplateListResult(
      items: items,
      total: total,
      page: toInt(map['page']) ?? 1,
      pageSize: toInt(map['pageSize']) ?? 24,
      totalTemplates: toInt(map['totalTemplates']) ?? total,
      referencedTemplates: toInt(map['referencedTemplates']) ?? 0,
      unreferencedTemplates: toInt(map['unreferencedTemplates']) ?? 0,
    );
  }
}

class TextTemplateUpdateResult {
  const TextTemplateUpdateResult({
    required this.template,
    required this.affectedPostCount,
  });

  final TextTemplateItem template;
  final int affectedPostCount;

  factory TextTemplateUpdateResult.fromMap(Map<String, dynamic> map) {
    final rawTemplate = map['template'] is Map
        ? Map<String, dynamic>.from(map['template'] as Map)
        : map;
    return TextTemplateUpdateResult(
      template: TextTemplateItem.fromMap(rawTemplate),
      affectedPostCount: toInt(map['affectedPostCount']) ?? 0,
    );
  }
}

class TextTemplateScanResult {
  const TextTemplateScanResult({
    required this.postsScanned,
    required this.referencesCreated,
    required this.unreferenced,
  });

  final int postsScanned;
  final int referencesCreated;
  final int unreferenced;

  factory TextTemplateScanResult.fromMap(Map<String, dynamic> map) {
    return TextTemplateScanResult(
      postsScanned: toInt(map['postsScanned']) ?? 0,
      referencesCreated: toInt(map['referencesCreated']) ?? 0,
      unreferenced: toInt(map['unreferenced']) ?? 0,
    );
  }
}
