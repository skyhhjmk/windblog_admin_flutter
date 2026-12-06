import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/main.dart';

/// Renders [source] in the editor preview and returns the plain text of every
/// rendered preview row (chrome labels such as toolbar icons are dropped).
Future<List<String>> renderPreviewTexts(
  WidgetTester tester,
  String source,
) async {
  await tester.binding.setSurfaceSize(const Size(1000, 3000));
  final controller = MarkdownSyntaxController(text: source);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MarkdownPlusEditor(controller: controller, api: AdminApiClient()),
      ),
    ),
  );
  await tester.pump();
  final texts = tester
      .widgetList<RichText>(find.byType(RichText))
      .map((widget) => widget.text.toPlainText().trim())
      .where((text) => text.isNotEmpty)
      .toList();
  await tester.pumpWidget(const SizedBox.shrink());
  controller.dispose();
  await tester.binding.setSurfaceSize(null);
  return texts;
}

void main() {
  // The server side parses authored content with HIDDEN_BLOCK_PATTERN, a
  // non-greedy DOTALL pattern, so `[hide-text ...]body[/hide-text]` is valid
  // whether or not the tags share a line with the body.
  testWidgets('hide block closed on its opening line keeps its body', (
    tester,
  ) async {
    final texts = await renderPreviewTexts(tester, '''
[hide-text price=5 show="隐藏的核心参数"]这一段购买后可见：核心参数是 `retry=3`、`timeout=15s`。[/hide-text]

[hide-attachment price=10 show="源码包"]购买后可下载：`windblog-src.zip`。[/hide-attachment]

尾段文本。''');

    expect(texts, contains('隐藏的核心参数'));
    expect(texts, contains('5 积分'));
    expect(texts, contains('这一段购买后可见：核心参数是 retry=3、timeout=15s。'));
    expect(texts, contains('源码包'));
    expect(texts, contains('10 积分'));
    expect(texts, contains('购买后可下载：windblog-src.zip。'));
    // A same-line block must not swallow the paragraphs after it.
    expect(texts, contains('尾段文本。'));
  });

  testWidgets('hide block spanning lines keeps body and stops at its tag', (
    tester,
  ) async {
    final texts = await renderPreviewTexts(tester, '''
[hide-text price=3 show="跨行隐藏块"]
第一段隐藏内容

第二段隐藏内容
[/hide-text]

收尾段落。''');

    expect(texts, contains('跨行隐藏块'));
    expect(texts, contains('3 积分'));
    expect(texts, contains('第一段隐藏内容'));
    expect(texts, contains('第二段隐藏内容'));
    expect(texts, contains('收尾段落。'));
  });

  testWidgets('hide block ending on its content line keeps body', (
    tester,
  ) async {
    final texts = await renderPreviewTexts(tester, '''
[hide-attachment price=7 show="半行闭合"]
附件说明写在结束标签同一行[/hide-attachment]

收尾段落。''');

    expect(texts, contains('半行闭合'));
    expect(texts, contains('7 积分'));
    expect(texts, contains('附件说明写在结束标签同一行'));
    expect(texts, contains('收尾段落。'));
  });

  testWidgets('shortcode-looking text after a hide block stays outside it', (
    tester,
  ) async {
    final texts = await renderPreviewTexts(tester, '''
[hide-text price=1 show="锁定项"]秘密内容[/hide-text]

[store-item id=1]

普通段落。''');

    expect(texts, contains('锁定项'));
    expect(texts, contains('秘密内容'));
    expect(texts, contains('商店物品引用 (ID: 1)'));
    expect(texts, contains('普通段落。'));
  });

  // The server matches these with INLINE_TEMPLATE_PATTERN, which accepts
  // double-quoted, single-quoted and (store-item only) bare values.
  testWidgets('legacy inline shortcodes render for quoted attributes', (
    tester,
  ) async {
    final texts = await renderPreviewTexts(tester, '''
[hide-image url='/uploads/a.png']

[hide-image url="/uploads/b.png"]

[attachment id='att-1']

[attachment id="att-2"]

[store-item id='7']

[store-item id="8"]

[store-item id=9]
''');

    expect(texts.where((t) => t == '付费图片已隐藏：购买文章后解锁。').length, 2);
    expect(texts.where((t) => t == '专属附件已隐藏：购买文章后解锁。').length, 2);
    expect(texts, contains('商店物品引用 (ID: 7)'));
    expect(texts, contains('商店物品引用 (ID: 8)'));
    expect(texts, contains('商店物品引用 (ID: 9)'));
    // Unparsed raw shortcode text must never leak into the rendered preview.
    expect(
      texts.any(
        (t) =>
            t.contains('[hide-image') ||
            t.contains('[attachment') ||
            t.contains('[store-item'),
      ),
      isFalse,
    );
  });
}
