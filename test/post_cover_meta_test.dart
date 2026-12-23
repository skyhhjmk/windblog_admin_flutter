import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/utils/editor_draft_store.dart';

void main() {
  test('PostDetail.fromMap parses video coverMeta', () {
    final detail = PostDetail.fromMap({
      'id': 10,
      'slug': 'video-post',
      'title': {'zh-cn': '视频文章'},
      'coverMeta': {
        'type': 'video',
        'videoUrl': '/uploads/demo.mp4',
        'posterUrl': '/uploads/poster.jpg',
        'mediaId': 7,
        'posterMediaId': 8,
      },
    });

    expect(detail.coverMeta?['type'], 'video');
    expect(detail.coverMeta?['videoUrl'], '/uploads/demo.mp4');
    expect(detail.coverMeta?['posterUrl'], '/uploads/poster.jpg');
    expect(detail.coverMeta?['mediaId'], 7);
    expect(detail.coverMeta?['posterMediaId'], 8);
  });

  test('PostEditRequest includes coverMeta in create and update bodies', () {
    final req = PostEditRequest(
      slug: 'cover-post',
      title: const {'zh-cn': '封面测试'},
      summary: const {},
      aiSummary: const {},
      contentMarkdown: const {'zh-cn': 'hello'},
      status: 0,
      visibility: 0,
      renderType: 6,
      editorType: 6,
      aiSummaryStatus: 0,
      version: 3,
      coverMeta: const {
        'type': 'video',
        'videoUrl': '/uploads/clip.mp4',
        'posterUrl': '/uploads/clip.jpg',
      },
    );

    expect(req.toCreateBody()['coverMeta'], {
      'type': 'video',
      'videoUrl': '/uploads/clip.mp4',
      'posterUrl': '/uploads/clip.jpg',
    });
    expect(req.toUpdateBody()['coverMeta'], {
      'type': 'video',
      'videoUrl': '/uploads/clip.mp4',
      'posterUrl': '/uploads/clip.jpg',
    });
  });

  test('EditorDraft round-trips coverMeta', () {
    final draft = EditorDraft(
      baseUrl: 'https://example.com',
      postId: 1,
      savedAt: DateTime(2026, 12, 23),
      slug: 'video-draft',
      title: 'Title',
      summary: '',
      content: 'Body',
      seoTitle: '',
      seoDescription: '',
      seoKeywords: '',
      status: 0,
      visibility: 0,
      renderType: 6,
      editorType: 6,
      aiSummaryStatus: 0,
      categoryId: null,
      categoryIds: const [],
      tagIds: const [],
      visibilityRegions: const [],
      contentDeclarations: const [],
      repostPolicyCode: 'BY',
      pointsPrice: '',
      freeLines: '',
      titles: const {'zh-cn': 'Title'},
      summaries: const {'zh-cn': ''},
      contents: const {'zh-cn': 'Body'},
      coverMeta: const {
        'type': 'image',
        'imageUrl': '/uploads/cover.webp',
        'mediaId': 42,
      },
    );

    final restored = EditorDraft.fromJson(draft.toJson());
    expect(restored, isNotNull);
    expect(restored!.coverMeta?['type'], 'image');
    expect(restored.coverMeta?['imageUrl'], '/uploads/cover.webp');
    expect(restored.coverMeta?['mediaId'], 42);
  });
}
