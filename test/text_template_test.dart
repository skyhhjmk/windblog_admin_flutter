import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _FakeTextTemplateApi extends AdminApiClient {
  List<TextTemplateItem> items = <TextTemplateItem>[];
  int nextId = 10;
  int scanCalls = 0;
  int? lastDeletedId;
  bool? lastDeletedForce;

  @override
  Future<TextTemplateListResult> listTextTemplates({
    int page = 1,
    int pageSize = 24,
    String? keyword,
    String filter = 'all',
  }) async {
    final kw = (keyword ?? '').trim().toLowerCase();
    final filtered = items.where((item) {
      if (filter == 'referenced' && item.referenceCount <= 0) return false;
      if (filter == 'unreferenced' && item.referenceCount > 0) return false;
      if (kw.isNotEmpty) {
        return item.name.toLowerCase().contains(kw) ||
            item.slug.toLowerCase().contains(kw) ||
            item.content.toLowerCase().contains(kw);
      }
      return true;
    }).toList();
    final refCount = items.where((i) => i.referenceCount > 0).length;
    return TextTemplateListResult(
      items: filtered,
      total: filtered.length,
      page: page,
      pageSize: pageSize,
      totalTemplates: items.length,
      referencedTemplates: refCount,
      unreferencedTemplates: items.length - refCount,
    );
  }

  @override
  Future<TextTemplateItem> getTextTemplate(int id) async =>
      items.firstWhere((item) => item.id == id);

  @override
  Future<TextTemplateItem> createTextTemplate({
    required String name,
    String? slug,
    String? description,
    required String content,
  }) async {
    final created = TextTemplateItem(
      id: nextId++,
      name: name,
      slug: (slug == null || slug.isEmpty) ? 'tpl-${nextId - 1}' : slug,
      description: description,
      content: content,
      referenced: false,
      referenceCount: 0,
      totalOccurrences: 0,
    );
    items = <TextTemplateItem>[created, ...items];
    return created;
  }

  @override
  Future<TextTemplateUpdateResult> updateTextTemplate({
    required int id,
    required String name,
    String? slug,
    String? description,
    required String content,
  }) async {
    final old = items.firstWhere((item) => item.id == id);
    final updated = TextTemplateItem(
      id: id,
      name: name,
      slug: (slug == null || slug.isEmpty) ? old.slug : slug,
      description: description,
      content: content,
      referenced: old.referenced,
      referenceCount: old.referenceCount,
      totalOccurrences: old.totalOccurrences,
      references: old.references,
    );
    items = items.map((e) => e.id == id ? updated : e).toList();
    return TextTemplateUpdateResult(
      template: updated,
      affectedPostCount: old.referenceCount,
    );
  }

  @override
  Future<void> deleteTextTemplate(int id, {bool force = false}) async {
    lastDeletedId = id;
    lastDeletedForce = force;
    items = items.where((e) => e.id != id).toList();
  }

  @override
  Future<TextTemplateScanResult> scanTextTemplates() async {
    scanCalls++;
    return const TextTemplateScanResult(
      postsScanned: 5,
      referencesCreated: 3,
      unreferenced: 1,
    );
  }
}

void main() {
  tearDown(() {
    TextTemplatePreviewCache.clearAllForTest();
  });

  test('model parsing handles list, references, and scan result', () {
    final list = TextTemplateListResult.fromMap({
      'items': [
        {
          'id': 7,
          'name': '版权声明',
          'slug': 'copyright',
          'content': '转载请注明出处',
          'referenced': true,
          'referenceCount': 2,
          'totalOccurrences': 3,
          'references': [
            {
              'postId': 11,
              'postSlug': 'hello',
              'postTitle': '你好世界',
              'postStatus': 'PUBLISHED',
              'occurrenceCount': 2,
            },
          ],
        },
      ],
      'total': 1,
      'page': 1,
      'pageSize': 24,
      'totalTemplates': 2,
      'referencedTemplates': 1,
      'unreferencedTemplates': 1,
    });

    expect(list.items.single.shortcode, '[text-template id=7]');
    expect(list.items.single.references.single.postTitle, '你好世界');
    expect(list.referencedTemplates, 1);
    expect(list.unreferencedTemplates, 1);

    final scan = TextTemplateScanResult.fromMap({
      'postsScanned': 12,
      'referencesCreated': 4,
      'unreferenced': 1,
    });
    expect(scan.postsScanned, 12);
    expect(scan.referencesCreated, 4);
  });

  testWidgets('MarkdownPlusEditor inserts template shortcode from toolbar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = _FakeTextTemplateApi()
      ..items = [
        const TextTemplateItem(
          id: 3,
          name: '结尾署名',
          slug: 'signature',
          content: '感谢阅读！',
          referenced: false,
          referenceCount: 0,
          totalOccurrences: 0,
        ),
      ];
    final controller = MarkdownSyntaxController(text: '正文内容');
    controller.selection = const TextSelection.collapsed(offset: 4);
    var changed = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownPlusEditor(
            controller: controller,
            api: api,
            onChanged: () => changed++,
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('插入文本模板'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('结尾署名'));
    await tester.pumpAndSettle();

    expect(controller.text, contains('[text-template id=3]'));
    expect(changed, greaterThan(0));
  });

  testWidgets('MarkdownPlusEditor saves selection as template and replaces', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = _FakeTextTemplateApi();
    final controller = MarkdownSyntaxController(text: '前文 复用段落 后文');
    controller.selection = const TextSelection(baseOffset: 3, extentOffset: 7);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownPlusEditor(controller: controller, api: api),
        ),
      ),
    );
    await tester.tap(find.byTooltip('存为文本模板'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, '模板名称'),
      '常用免责声明',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(api.items.single.name, '常用免责声明');
    expect(api.items.single.content, '复用段落');
    expect(controller.text, '前文 [text-template id=10] 后文');
  });

  testWidgets('MarkdownBody renders live template preview from cache', (
    tester,
  ) async {
    final api = _FakeTextTemplateApi()
      ..items = [
        const TextTemplateItem(
          id: 5,
          name: '提示卡片',
          slug: 'tip-card',
          content: '这是实时展开的模板内容',
          referenced: true,
          referenceCount: 2,
          totalOccurrences: 2,
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MarkdownBody(
            data: '[text-template id=5]',
            extensionSet: markdownEditorExtensionSet(),
            builders: markdownEditorBuilders(api: api),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('提示卡片'), findsOneWidget);
    expect(find.text('这是实时展开的模板内容'), findsOneWidget);

    // Updating the cache updates open previews live.
    TextTemplatePreviewCache.forApi(api).upsert(
      const TextTemplateItem(
        id: 5,
        name: '提示卡片',
        slug: 'tip-card',
        content: '更新后的模板内容',
        referenced: true,
        referenceCount: 2,
        totalOccurrences: 2,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('更新后的模板内容'), findsOneWidget);
  });

  testWidgets('TextTemplatesPage filters, scans, and force-deletes referenced', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final api = _FakeTextTemplateApi()
      ..items = [
        const TextTemplateItem(
          id: 1,
          name: '已引用模板',
          slug: 'used-tpl',
          content: '内容 A',
          referenced: true,
          referenceCount: 2,
          totalOccurrences: 3,
          references: [
            TextTemplateReference(
              postId: 9,
              postSlug: 'post-9',
              postTitle: '示例文章',
              postStatus: 'PUBLISHED',
              occurrenceCount: 2,
            ),
          ],
        ),
        const TextTemplateItem(
          id: 2,
          name: '未引用模板',
          slug: 'unused-tpl',
          content: '内容 B',
          referenced: false,
          referenceCount: 0,
          totalOccurrences: 0,
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextTemplatesPage(api: api, onAuthError: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('已引用模板'), findsOneWidget);
    expect(find.text('未引用模板'), findsOneWidget);

    await tester.tap(find.text('未引用 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('已引用模板'), findsNothing);
    expect(find.text('未引用模板'), findsOneWidget);

    await tester.tap(find.text('已引用 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('已引用模板'), findsOneWidget);
    expect(find.text('未引用模板'), findsNothing);

    await tester.tap(find.text('重建引用统计'));
    await tester.pumpAndSettle();
    expect(api.scanCalls, 1);

    await tester.tap(find.byTooltip('删除').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('强制删除'));
    await tester.pumpAndSettle();

    expect(api.lastDeletedId, 1);
    expect(api.lastDeletedForce, isTrue);
  });
}
