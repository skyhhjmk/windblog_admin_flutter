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
    this.api,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final AdminApiClient? api;

  Future<void> _pickTextTemplate(BuildContext context) async {
    final client = api;
    if (client == null) return;
    final snapshot = controller.text;
    final selection = controller.selection;
    final item = await showDialog<TextTemplateItem>(
      context: context,
      builder: (_) => TextTemplatePickerDialog(api: client),
    );
    if (item == null) return;
    final text = controller.text;
    final range = text == snapshot ? selection : controller.selection;
    final start = range.isValid
        ? range.start.clamp(0, text.length)
        : text.length;
    final end = range.isValid ? range.end.clamp(start, text.length) : start;
    final shortcode = '\n${item.shortcode}\n';
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, shortcode),
      selection: TextSelection.collapsed(offset: start + shortcode.length),
    );
    onChanged();
  }

  Future<void> _saveSelectionAsTemplate(BuildContext context) async {
    final client = api;
    if (client == null) return;
    final snapshot = controller.text;
    final selection = controller.selection;
    final hasSelection = selection.isValid && !selection.isCollapsed;
    final start = hasSelection ? selection.start.clamp(0, snapshot.length) : 0;
    final end = hasSelection ? selection.end.clamp(start, snapshot.length) : 0;
    final selectedText = hasSelection ? snapshot.substring(start, end) : '';

    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) => TextTemplateEditorDialog(
        api: client,
        initialContent: selectedText,
        showReplaceOption: hasSelection,
      ),
    );
    if (result == null || !result.replaceSelection || !hasSelection) return;
    final text = controller.text;
    final targetRange = text == snapshot
        ? TextRange(start: start, end: end)
        : controller.selection;
    if (!targetRange.isValid) return;
    final rStart = targetRange.start.clamp(0, text.length);
    final rEnd = targetRange.end.clamp(rStart, text.length);
    final shortcode = result.template.shortcode;
    controller.value = TextEditingValue(
      text: text.replaceRange(rStart, rEnd, shortcode),
      selection: TextSelection.collapsed(offset: rStart + shortcode.length),
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final editorBg = theme.cardTheme.color ?? colorScheme.surface;
    return Container(
      color: editorBg,
      child: Column(
        children: [
          if (api != null)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: () => _pickTextTemplate(context),
                    icon: const Icon(Icons.snippet_folder_outlined, size: 17),
                    label: Text(
                      t(context, 'text_template_insert', fallback: '插入文本模板'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: () => _saveSelectionAsTemplate(context),
                    icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                    label: Text(
                      t(
                        context,
                        'text_template_save_selection',
                        fallback: '存为文本模板',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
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
                      color: colorScheme.onSurfaceVariant.withValues(
                        alpha: 0.7,
                      ),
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
          ),
        ],
      ),
    );
  }
}
