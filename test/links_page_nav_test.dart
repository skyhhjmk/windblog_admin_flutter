import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

void main() {
  test('LinkCreateRequest serializes tool navigation type and navCategory', () {
    final req = LinkCreateRequest(
      name: 'GitHub',
      url: 'https://github.com',
      type: 9,
      navCategory: '开发工具',
    );
    final json = req.toJson();
    expect(json['type'], 9);
    expect(json['navCategory'], '开发工具');
  });

  test('AdminLinkItem parses navCategory and tool navigation type', () {
    final item = AdminLinkItem.fromMap({
      'id': 42,
      'name': 'GitHub',
      'url': 'https://github.com',
      'sortOrder': 1,
      'status': 1,
      'target': '_blank',
      'redirectType': 1,
      'showUrl': true,
      'type': 9,
      'navCategory': '开发工具',
    });
    expect(item.type, 9);
    expect(item.navCategory, '开发工具');
  });

  testWidgets('LinksAddButton maps tab index to expected defaultLinkType', (
    tester,
  ) async {
    int? capturedType;

    Future<void> pumpForTab(int tabIndex) async {
      capturedType = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LinksAddButton(
              label: '新增链接',
              tabIndex: tabIndex,
              onOpen: (type) => capturedType = type,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('linksAddButton')));
      await tester.pump();
    }

    await pumpForTab(0);
    expect(capturedType, 0);

    await pumpForTab(1);
    expect(capturedType, 9);

    await pumpForTab(2);
    expect(capturedType, 3);
  });
}
