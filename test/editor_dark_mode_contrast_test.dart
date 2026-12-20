import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/main.dart';

double _contrastRatio(Color foreground, Color background) {
  final blendedFg = Color.alphaBlend(foreground, background);
  final l1 = blendedFg.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  testWidgets(
    'MarkdownPlusEditor uses dark surfaces and high-contrast text in dark mode',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 900));
      final controller = MarkdownSyntaxController(
        text: '''# 标题一

正文内容 ![示例图片](/uploads/demo.png)

::: quick {group="g1", title="快速阅读"}
快速阅读内容
::: /quick''',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AdminTheme.light(),
          darkTheme: AdminTheme.dark(),
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: MarkdownPlusEditor(
              controller: controller,
              api: AdminApiClient(),
              isBlockMode: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkTheme = AdminTheme.dark();
      final editorBg =
          darkTheme.cardTheme.color ?? darkTheme.colorScheme.surface;

      // EditableText uses high-contrast light text on dark editor surface.
      final editable = tester.widget<EditableText>(find.byType(EditableText));
      expect(editable.style.color, darkTheme.colorScheme.onSurface);
      expect(
        _contrastRatio(editable.style.color!, editorBg),
        greaterThanOrEqualTo(7.0),
      );

      // No Container inside MarkdownPlusEditor should hardcode pure white in dark mode.
      final containers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(MarkdownPlusEditor),
          matching: find.byType(Container),
        ),
      );
      for (final container in containers) {
        final color =
            container.color ??
            (container.decoration is BoxDecoration
                ? (container.decoration as BoxDecoration).color
                : null);
        if (color != null && color.a > 0.5) {
          expect(
            color.computeLuminance(),
            lessThan(0.5),
            reason: 'Unexpected light surface $color in dark mode editor',
          );
        }
      }

      // Outline sidebar heading text has readable contrast against dark sidebar.
      final outlineTitle = tester.widget<Text>(find.text('文档大纲'));
      expect(
        _contrastRatio(
          outlineTitle.style!.color!,
          darkTheme.scaffoldBackgroundColor,
        ),
        greaterThanOrEqualTo(4.5),
      );

      // Image markdown syntax highlight is readable on dark editor surface.
      final buildContext = tester.element(find.byType(EditableText));
      final span = controller.buildTextSpan(
        context: buildContext,
        style: editable.style,
        withComposing: false,
      );
      final imageSpan = span.children!.whereType<TextSpan>().firstWhere(
        (child) => child.text == '![示例图片](/uploads/demo.png)',
      );
      expect(
        _contrastRatio(imageSpan.style!.color!, editorBg),
        greaterThanOrEqualTo(4.5),
      );

      // Toggling preview to light mode updates full colorScheme brightness too.
      await tester.tap(find.byTooltip('切换浅色预览'));
      await tester.pumpAndSettle();
      final previewLabelCtx = tester.element(find.text('正文预览'));
      expect(Theme.of(previewLabelCtx).brightness, Brightness.light);
      expect(
        Theme.of(previewLabelCtx).colorScheme.brightness,
        Brightness.light,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'HtmlSyntaxEditor renders dark surface and high-contrast syntax colors',
    (tester) async {
      final controller = HtmlSyntaxController(
        text: '<!-- 注释 -->\n<div class="box">Hello</div>',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AdminTheme.light(),
          darkTheme: AdminTheme.dark(),
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: HtmlSyntaxEditor(controller: controller, onChanged: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkTheme = AdminTheme.dark();
      final editorBg =
          darkTheme.cardTheme.color ?? darkTheme.colorScheme.surface;
      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.style!.color, darkTheme.colorScheme.onSurface);
      expect(
        _contrastRatio(textField.style!.color!, editorBg),
        greaterThanOrEqualTo(7.0),
      );

      final ctx = tester.element(find.byType(TextField));
      final span = controller.buildTextSpan(
        context: ctx,
        style: textField.style,
        withComposing: false,
      );
      final children = span.children!.whereType<TextSpan>().toList();
      final commentSpan = children.firstWhere((s) => s.text == '<!-- 注释 -->');
      final tagSpan = children.firstWhere((s) => s.text == '<div class="box">');

      expect(
        _contrastRatio(commentSpan.style!.color!, editorBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tagSpan.style!.color!, editorBg),
        greaterThanOrEqualTo(4.5),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    },
  );

  testWidgets(
    'ArticlePreviewMarkdown custom blocks maintain readable contrast in light and dark modes',
    (tester) async {
      const sampleMarkdown = '''
==高亮文本== `inline_code` [!! w | 警告徽章] [store-item id=42]

>! 警告提示内容

[hide-text price=10]
隐藏正文
[/hide-text]
''';

      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        final isDark = mode == ThemeMode.dark;
        final palette = ArticlePreviewPalette(isDark);
        await tester.pumpWidget(
          MaterialApp(
            theme: AdminTheme.light(),
            darkTheme: AdminTheme.dark(),
            themeMode: mode,
            home: Scaffold(
              backgroundColor: palette.background,
              body: const SingleChildScrollView(
                child: ArticlePreviewMarkdown(data: sampleMarkdown),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Highlight text contrast against its container background
        final highlightText = tester.widget<Text>(find.text('高亮文本'));
        final highlightContainer = tester.widget<Container>(
          find
              .ancestor(of: find.text('高亮文本'), matching: find.byType(Container))
              .first,
        );
        final highlightBg = Color.alphaBlend(
          highlightContainer.color!,
          palette.background,
        );
        expect(
          _contrastRatio(highlightText.style!.color!, highlightBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Highlight contrast failed in $mode',
        );

        // Inline code contrast against code input surface
        expect(
          _contrastRatio(palette.codeForeground, palette.input),
          greaterThanOrEqualTo(4.5),
          reason: 'Inline code contrast failed in $mode',
        );

        // Warning callout header contrast
        final warningLabel = tester.widget<Text>(find.text('WARNING'));
        final warningHeader = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('WARNING'),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(
          _contrastRatio(warningLabel.style!.color!, warningHeader.color!),
          greaterThanOrEqualTo(4.5),
          reason: 'Callout warning header contrast failed in $mode',
        );

        // Paid hidden block header contrast
        final hideLabel = tester.widget<Text>(find.text('付费隐藏内容'));
        final hideHeader = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('付费隐藏内容'),
                matching: find.byType(Container),
              )
              .first,
        );
        final hideHeaderBg = (hideHeader.decoration as BoxDecoration).color!;
        expect(
          _contrastRatio(hideLabel.style!.color!, hideHeaderBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Gamification hide header contrast failed in $mode',
        );

        // Status badge contrast
        final badgeText = tester.widget<Text>(find.text('警告徽章'));
        final badgeContainer = tester.widget<Container>(
          find
              .ancestor(of: find.text('警告徽章'), matching: find.byType(Container))
              .first,
        );
        final badgeBg = Color.alphaBlend(
          (badgeContainer.decoration as BoxDecoration).color!,
          palette.background,
        );
        expect(
          _contrastRatio(badgeText.style!.color!, badgeBg),
          greaterThanOrEqualTo(4.5),
          reason: 'Status badge contrast failed in $mode',
        );
      }
    },
  );
}
