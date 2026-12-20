import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';
import 'package:windblog_admin_flutter/utils/admin_local_pin_store.dart';

class _PinTestPostsApiClient extends AdminApiClient {
  _PinTestPostsApiClient(this.posts);

  final List<PostItem> posts;

  @override
  Future<List<CategoryItem>> listCategories() async => const [];

  @override
  Future<PostListResult> listPosts({
    required int page,
    required int pageSize,
    String? keyword,
    String sortBy = 'id',
    int? status,
    int? categoryId,
  }) async {
    return PostListResult(
      items: posts,
      total: posts.length,
      page: page,
      pageSize: pageSize,
    );
  }
}

PostItem _post(int id, String title) => PostItem.fromMap({
  'id': id,
  'slug': 'post-$id',
  'title': {'zh-cn': title},
  'status': 1,
  'visibility': 0,
  'renderType': 0,
  'aiSummaryStatus': 0,
  'version': 1,
  'publishedRevisionNumber': 1,
  'hasPublishedRevision': true,
  'updatedAt': '2026-12-08T00:00:00Z',
  'createdAt': '2026-12-08T00:00:00Z',
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AdminLocalPinStore.instance.resetForTesting();
    await AdminLocalPinStore.instance.load();
  });

  group('AdminLocalPinStore', () {
    test('persists only item IDs locally per scope and reloads them', () async {
      final store = AdminLocalPinStore.instance;
      await store.togglePin('posts', 101);
      await store.togglePin('posts', 202);
      await store.togglePin('tags', 5);

      expect(store.pinnedIds('posts'), ['202', '101']);
      expect(store.pinnedIds('tags'), ['5']);
      expect(store.isPinned('posts', 101), isTrue);
      expect(store.isPinned('tags', 101), isFalse);

      // Verify raw SharedPreferences payload only stores IDs.
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('admin_local_pins_v1');
      expect(raw, isNotNull);
      final decoded = jsonDecode(raw!) as Map<String, dynamic>;
      expect(decoded, {
        'posts': ['202', '101'],
        'tags': ['5'],
      });

      // Reload from local storage.
      store.resetForTesting();
      expect(store.isPinned('posts', 101), isFalse);
      await store.load();
      expect(store.pinnedIds('posts'), ['202', '101']);
      expect(store.pinnedIds('tags'), ['5']);
    });

    test('sortWithPinned puts pinned items first in pin order', () async {
      final store = AdminLocalPinStore.instance;
      await store.togglePin('posts', 3);
      await store.togglePin('posts', 1);

      final sorted = store.sortWithPinned('posts', [1, 2, 3, 4], (id) => id);
      expect(sorted, [1, 3, 2, 4]);

      await store.togglePin('posts', 1);
      final afterUnpin = store.sortWithPinned('posts', [
        1,
        2,
        3,
        4,
      ], (id) => id);
      expect(afterUnpin, [3, 1, 2, 4]);
    });
  });

  testWidgets('PostsPage pins and unpins posts locally and reorders rows', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    final api = _PinTestPostsApiClient([
      _post(1, '第一篇文章'),
      _post(2, '第二篇文章'),
      _post(3, '第三篇文章'),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AdminTheme.light(),
        darkTheme: AdminTheme.dark(),
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: PostsPage(api: api, onAuthError: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('第一篇文章')).dy,
      lessThan(tester.getTopLeft(find.text('第三篇文章')).dy),
    );

    // Pin the third post (id=3).
    final pinButtons = find.byType(AdminPinButton);
    expect(pinButtons, findsNWidgets(3));
    await tester.tap(pinButtons.at(2));
    await tester.pumpAndSettle();

    // Third post is now at the top with a pinned badge.
    expect(find.byType(AdminPinnedBadge), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('第三篇文章')).dy,
      lessThan(tester.getTopLeft(find.text('第一篇文章')).dy),
    );
    expect(AdminLocalPinStore.instance.pinnedIds('posts'), ['3']);

    // Unpin the third post (now at index 0).
    await tester.tap(find.byType(AdminPinButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(AdminPinnedBadge), findsNothing);
    expect(
      tester.getTopLeft(find.text('第一篇文章')).dy,
      lessThan(tester.getTopLeft(find.text('第三篇文章')).dy),
    );
    expect(AdminLocalPinStore.instance.pinnedIds('posts'), isEmpty);

    await tester.binding.setSurfaceSize(null);
  });
}
