part of 'package:windblog_admin_flutter/main.dart';

class HtmlSyntaxController extends TextEditingController {
  HtmlSyntaxController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final List<InlineSpan> spans = [];

    // Simple HTML highlighting regex
    // 1. Tags: <[^>]+>
    // 2. Comments: <!--.*?-->
    final pattern = RegExp(r'(<!--.*?-->)|(<[^>]+>)', dotAll: true);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final commentColor = isDark
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);
    final tagColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF0D6EFD);

    int lastMatchEnd = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > lastMatchEnd) {
        spans.add(
          TextSpan(
            text: text.substring(lastMatchEnd, match.start),
            style: style,
          ),
        );
      }

      if (match.group(1) != null) {
        // Comment
        spans.add(
          TextSpan(
            text: match.group(1),
            style: style?.copyWith(
              color: commentColor,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (match.group(2) != null) {
        // Tag
        final tagText = match.group(2)!;
        spans.add(
          TextSpan(
            text: tagText,
            style: style?.copyWith(
              color: tagColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }

      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastMatchEnd), style: style));
    }

    return TextSpan(style: style, children: spans);
  }
}

class HtmlSyntaxEditor extends StatelessWidget {
  const HtmlSyntaxEditor({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final editorBg = theme.cardTheme.color ?? colorScheme.surface;
    return Container(
      color: editorBg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: TextField(
            controller: controller,
            maxLines: null,
            expands: true,
            onChanged: (_) => onChanged(),
            cursorOpacityAnimates: true,
            decoration: InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 32,
                vertical: 24,
              ),
              hintText: '在这里输入 HTML 内容...',
              hintStyle: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
              ),
            ),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              height: 1.6,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
