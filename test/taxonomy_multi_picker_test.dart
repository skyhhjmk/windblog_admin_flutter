import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/l10n/app_localizations.dart';
import 'package:windblog_admin_flutter/main.dart';

class _FakeTaxonomyApi extends AdminApiClient {
  List<CategoryItem> categories = <CategoryItem>[
    CategoryItem(
      id: 1,
      slug: 'tech',
      name: const {'zh-cn': '技术'},
      path: 'tech',
      createdAt: DateTime(2026),
      postCount: 12,
    ),
    CategoryItem(
      id: 2,
      parentId: 1,
      slug: 'linux',
      name: const {'zh-cn': 'Linux'},
      path: 'tech.linux',
      createdAt: DateTime(2026),
      postCount: 5,
    ),
  ];

  List<TagItem> tags = <TagItem>[
    TagItem(
      id: 10,
      slug: 'flutter',
      name: const {'zh-cn': 'Flutter'},
      createdAt: DateTime(2026),
      postCount: 8,
    ),
    TagItem(
      id: 11,
      slug: 'quarkus',
      name: const {'zh-cn': 'Quarkus'},
      createdAt: DateTime(2026),
      postCount: 4,
    ),
  ];

  int nextId = 100;
  final List<String> createdCategories = <String>[];
  final List<String> createdTags = <String>[];

  @override
  Future<List<CategoryItem>> listCategories() async =>
      List<CategoryItem>.from(categories);

  @override
  Future<CategoryItem> createCategory(CategoryCreateRequest request) async {
    final name = request.name['zh-cn'] ?? '';
    createdCategories.add(name);
    final item = CategoryItem(
      id: nextId++,
      slug: name.toLowerCase(),
      name: request.name,
      path: name.toLowerCase(),
      createdAt: DateTime(2026),
    );
    categories = <CategoryItem>[...categories, item];
    return item;
  }

  @override
  Future<List<TagItem>> listTags() async => List<TagItem>.from(tags);

  @override
  Future<TagItem> createTag(TagCreateRequest request) async {
    final name = request.name['zh-cn'] ?? '';
    createdTags.add(name);
    final item = TagItem(
      id: nextId++,
      slug: name.toLowerCase(),
      name: request.name,
      createdAt: DateTime(2026),
    );
    tags = <TagItem>[...tags, item];
    return item;
  }

  @override
  Future<List<RepostPolicyItem>> listRepostPolicies() async => const [];

  @override
  Future<List<RegionRule>> listRegionRules() async => const [];

  @override
  Future<PageResult<UserListItem>> listUsers({
    int page = 1,
    int pageSize = 50,
    String? keyword,
  }) async => PageResult<UserListItem>(
    items: const [],
    total: 0,
    page: page,
    pageSize: pageSize,
  );
}

void main() {
  testWidgets(
    'TaxonomyMultiPicker searches, selects existing on Enter, creates new, and removes chips',
    (tester) async {
      var options = const <TaxonomyOption>[
        TaxonomyOption(id: 1, label: 'Flutter', count: 8),
        TaxonomyOption(id: 2, label: 'Quarkus', count: 4),
      ];
      var selectedIds = <int>[];
      final createdNames = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => SizedBox(
                width: 320,
                child: TaxonomyMultiPicker(
                  options: options,
                  selectedIds: selectedIds,
                  searchHint: '搜索或创建标签...',
                  sortByCountWhenIdle: true,
                  onChanged: (next) => setState(() => selectedIds = next),
                  onCreate: (name) async {
                    createdNames.add(name);
                    final added = TaxonomyOption(id: 99, label: name);
                    setState(() => options = [...options, added]);
                    return added;
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // No native DropdownButton is ever used.
      expect(find.byType(DropdownButton<int?>), findsNothing);

      // Focus expands inline list.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.text('Flutter'), findsOneWidget);
      expect(find.text('Quarkus'), findsOneWidget);

      // Exact match on Enter selects existing item without calling onCreate.
      await tester.enterText(find.byType(TextField), 'flutter');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(selectedIds, [1]);
      expect(createdNames, isEmpty);

      // Non-matching query shows inline create row and Enter creates + selects.
      await tester.enterText(find.byType(TextField), 'Rust');
      await tester.pumpAndSettle();
      expect(find.text('创建「Rust」'), findsOneWidget);
      await tester.tap(find.text('创建「Rust」'));
      await tester.pumpAndSettle();
      expect(createdNames, ['Rust']);
      expect(selectedIds, [1, 99]);

      // Removing a chip updates selectedIds.
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(selectedIds, [99]);
    },
  );

  testWidgets(
    'PostEditorPage uses TaxonomyMultiPicker for categories and tags and supports inline create',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final api = _FakeTaxonomyApi();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('zh'), Locale('en')],
          locale: const Locale('zh'),
          theme: AdminTheme.build(),
          home: PostEditorPage(api: api),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TaxonomyMultiPicker), findsNWidgets(2));
      expect(find.byType(DropdownButton<int?>), findsNothing);

      // Search and create a new tag directly from editor sidebar.
      final tagInput = find.widgetWithText(TextField, '搜索或创建标签...');
      await tester.ensureVisible(tagInput);
      await tester.tap(tagInput);
      await tester.pumpAndSettle();
      await tester.enterText(tagInput, 'AI工程');
      await tester.pumpAndSettle();
      await tester.tap(find.text('创建「AI工程」'));
      await tester.pumpAndSettle();
      expect(api.createdTags, ['AI工程']);

      // Search and create a new category directly from editor sidebar.
      final catInput = find.widgetWithText(TextField, '搜索或创建分类...');
      await tester.ensureVisible(catInput);
      await tester.tap(catInput);
      await tester.pumpAndSettle();
      await tester.enterText(catInput, '架构设计');
      await tester.pumpAndSettle();
      await tester.tap(find.text('创建「架构设计」'));
      await tester.pumpAndSettle();
      expect(api.createdCategories, ['架构设计']);
    },
  );
}
