part of 'package:windblog_admin_flutter/main.dart';

md.ExtensionSet markdownEditorExtensionSet() => md.ExtensionSet(
  [
    ...md.ExtensionSet.gitHubWeb.blockSyntaxes,
    const CustomContainerSyntax(),
    const CalloutSyntax(),
    const HideContentSyntax(),
  ],
  [
    ...md.ExtensionSet.gitHubWeb.inlineSyntaxes,
    HighlightSyntax(),
    KeyboardSyntax(),
    ProgressSyntax(),
    StatusBadgeSyntax(),
    HideImageSyntax(),
    AttachmentRefSyntax(),
    StoreItemSyntax(),
    TextTemplateSyntax(),
  ],
);

Map<String, MarkdownElementBuilder> markdownEditorBuilders({
  AdminApiClient? api,
  ValueChanged<String>? onLinkTap,
  ValueChanged<String>? onImageTap,
  Set<int> renderingTemplateIds = const <int>{},
}) => {
  'mdplus-callout': CalloutElementBuilder(),
  'mark': HighlightElementBuilder(),
  'kbd': KeyboardElementBuilder(),
  'progress': ProgressElementBuilder(),
  'badge': StatusBadgeElementBuilder(),
  'error-block': ErrorBlockBuilder(),
  'custom-container': CustomContainerBuilder(
    api: api,
    onLinkTap: onLinkTap,
    onImageTap: onImageTap,
  ),
  'gamification-hide': GamificationHideBuilder(
    api: api,
    onLinkTap: onLinkTap,
    onImageTap: onImageTap,
  ),
  'store-item': StoreItemBuilder(),
  'text-template': TextTemplateBuilder(
    api: api,
    onLinkTap: onLinkTap,
    onImageTap: onImageTap,
    renderingTemplateIds: renderingTemplateIds,
  ),
  'md-region': MarkdownRegionBuilder(),
};

Map<String, MarkdownPaddingBuilder> markdownEditorPaddingBuilders() => {
  'blockquote': BlockquotePaddingBuilder(),
};

/// Custom Container Syntax (::: `<name>`)
class CustomContainerSyntax extends md.BlockSyntax {
  @override
  RegExp get pattern =>
      RegExp(r'^:::\s+([a-zA-Z0-9_-]+)(?:\s+\{([^}]*)\})?\s*$');

  const CustomContainerSyntax();

  @override
  md.Node? parse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content);
    if (match == null) return null;

    final name = match.group(1)!.trim();
    final rawAttrStr = match.group(2) ?? '';
    final childLines = <String>[];

    parser.advance();

    bool foundEnd = false;
    while (!parser.isDone) {
      final line = parser.current.content.trim();
      if (line == '::: /$name') {
        foundEnd = true;
        parser.advance();
        break;
      }
      childLines.add(parser.current.content);
      parser.advance();
    }

    if (!foundEnd) {
      return md.Element('error-block', [md.Text('解析错误：缺少闭合标签 ::: /$name')])
        ..attributes['name'] = name;
    }

    final el = md.Element('custom-container', [md.Text(childLines.join('\n'))])
      ..attributes['name'] = name;
    if (rawAttrStr.isNotEmpty) {
      el.attributes['raw_attrs'] = rawAttrStr;
      final attrReg = RegExp(
        r'''([a-zA-Z0-9_-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^,\s}]+))''',
      );
      for (final m in attrReg.allMatches(rawAttrStr)) {
        final key = m.group(1)!.toLowerCase();
        final val = m.group(2) ?? m.group(3) ?? m.group(4) ?? '';
        el.attributes[key] = val.trim();
      }
    }
    return el;
  }
}

/// Callout Syntax for >!, >?, >i (Block Level)
class CalloutSyntax extends md.BlockSyntax {
  @override
  RegExp get pattern => RegExp(r'^\s*>(!!|[!?i])\s*(.*)$');

  const CalloutSyntax();

  @override
  md.Node? parse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content);
    if (match == null) return null;

    final symbol = match.group(1);
    final content = match.group(2) ?? '';
    String type;
    switch (symbol) {
      case '!':
        type = 'warning';
        break;
      case '!!':
        type = 'danger';
        break;
      case '?':
        type = 'question';
        break;
      case 'i':
        type = 'info';
        break;
      default:
        type = 'info';
    }

    parser.advance();
    // Use a unique tag 'mdplus-callout' to avoid conflicts and force block rendering
    return md.Element('mdplus-callout', [md.Text(content)])
      ..attributes['type'] = type;
  }
}

/// Custom Inline Syntaxes
class HighlightSyntax extends md.InlineSyntax {
  HighlightSyntax() : super(r'==(.+?)==');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('mark', match.group(1)!));
    return true;
  }
}

class KeyboardSyntax extends md.InlineSyntax {
  KeyboardSyntax() : super(r'\[\[(.+?)\]\]');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Element.text('kbd', match.group(1)!));
    return true;
  }
}

class ProgressSyntax extends md.InlineSyntax {
  ProgressSyntax() : super(r'\[%\s*(\d+)\s*%\]');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.empty('progress');
    el.attributes['value'] = match.group(1)!;
    parser.addNode(el);
    return true;
  }
}

class StatusBadgeSyntax extends md.InlineSyntax {
  StatusBadgeSyntax() : super(r'\[!!\s*(\w+)\s*\|\s*(.+?)\s*\]');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.text('badge', match.group(2)!);
    el.attributes['status'] = match.group(1)!;
    parser.addNode(el);
    return true;
  }
}

/// Inline template shortcodes that the server substitutes verbatim:
/// `[store-item id=1]`, `[hide-image url="/uploads/x.png"]`,
/// `[attachment id="att-1"]`. Attribute values may be double-quoted,
/// single-quoted or (store-item only) bare, matching the server-side
/// `INLINE_TEMPLATE_PATTERN`.
String? _inlineAttr(Match match, int firstGroup, int groupCount) {
  for (var i = firstGroup; i < firstGroup + groupCount; i++) {
    final value = match.group(i);
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
}

/// [store-item id=X]
class StoreItemSyntax extends md.InlineSyntax {
  StoreItemSyntax()
    : super(
        '\\[store-item\\s+id\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s\\]]+))\\s*\\]',
        caseSensitive: false,
      );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.empty('store-item');
    el.attributes['id'] = _inlineAttr(match, 1, 3) ?? '';
    parser.addNode(el);
    return true;
  }
}

/// [text-template id=X] or [text-template slug="..."]
class TextTemplateSyntax extends md.InlineSyntax {
  TextTemplateSyntax()
    : super('\\[\\s*text-template\\s+([^\\]]+?)\\s*\\]', caseSensitive: false);

  static final RegExp _attrPattern = RegExp(
    '([a-zA-Z0-9_-]+)\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s\\]]+))',
    caseSensitive: false,
  );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final rawAttrs = match.group(1) ?? '';
    String? id;
    String? slug;
    for (final m in _attrPattern.allMatches(rawAttrs)) {
      final key = (m.group(1) ?? '').toLowerCase();
      final val = (m.group(2) ?? m.group(3) ?? m.group(4) ?? '').trim();
      if (val.isEmpty) continue;
      if (key == 'id') {
        final parsed = int.tryParse(val);
        if (parsed != null && parsed > 0) {
          id = parsed.toString();
        }
      } else if (key == 'slug' || key == 'key') {
        slug = val.toLowerCase();
      }
    }
    if (id == null && slug == null) {
      return false;
    }
    final el = md.Element.empty('text-template');
    if (id != null) el.attributes['id'] = id;
    if (slug != null) el.attributes['slug'] = slug;
    parser.addNode(el);
    return true;
  }
}

/// [hide-image url="..."] — legacy paid-image placeholder.
class HideImageSyntax extends md.InlineSyntax {
  HideImageSyntax()
    : super(
        '\\[hide-image\\s+url\\s*=\\s*(?:"([^"]+)"|\'([^\']+)\')\\s*\\]',
        caseSensitive: false,
      );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.empty('md-region');
    el.attributes['kind'] = 'hide-image';
    el.attributes['target'] = _inlineAttr(match, 1, 2) ?? '';
    parser.addNode(el);
    return true;
  }
}

/// [attachment id="..."] — legacy paid-attachment placeholder.
class AttachmentRefSyntax extends md.InlineSyntax {
  AttachmentRefSyntax()
    : super(
        '\\[attachment\\s+id\\s*=\\s*(?:"([^"]+)"|\'([^\']+)\')\\s*\\]',
        caseSensitive: false,
      );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.empty('md-region');
    el.attributes['kind'] = 'attachment';
    el.attributes['target'] = _inlineAttr(match, 1, 2) ?? '';
    parser.addNode(el);
    return true;
  }
}

/// [hide-text price=X] ... [/hide-text]
///
/// Mirrors the server-side `HIDDEN_BLOCK_PATTERN`
/// (`\[\s*(hide-text|hide-attachment)\b(.*?)\](.*?)\[\s*/\s*\1\s*\]`, DOTALL and
/// non-greedy): the body may start on the opening tag's own line, span multiple
/// lines, and end on the closing tag's line. Requiring the closing tag to sit
/// alone on a line made same-line blocks swallow the rest of the document.
class HideContentSyntax extends md.BlockSyntax {
  @override
  RegExp get pattern =>
      RegExp(r'^\[(hide-text|hide-attachment)\b', caseSensitive: false);

  const HideContentSyntax();

  static final RegExp _openPattern = RegExp(
    r'^\[(hide-text|hide-attachment)\b(.*?)\]',
    caseSensitive: false,
  );

  @override
  md.Node? parse(md.BlockParser parser) {
    final open = _openPattern.firstMatch(parser.current.content);
    if (open == null) return null;

    final type = open.group(1)!.toLowerCase();
    final attrStr = open.group(2) ?? '';
    final closePattern = RegExp(
      '\\[\\s*/\\s*$type\\s*\\]',
      caseSensitive: false,
    );

    // 提取属性
    String price = '0';
    final priceMatch = RegExp(
      r'price\s*=\s*(?:"([^"]*)"|(\d+))',
      caseSensitive: false,
    ).firstMatch(attrStr);
    if (priceMatch != null) {
      price = priceMatch.group(1) ?? priceMatch.group(2) ?? '0';
    }

    String? showText;
    final showMatch = RegExp(
      r'show\s*=\s*"([^"]*)"',
      caseSensitive: false,
    ).firstMatch(attrStr);
    if (showMatch != null) {
      showText = showMatch.group(1);
    }

    final childLines = <String>[];
    bool foundEnd = false;

    // 起始标签之后同行可能直接跟着正文，也可能直接就是结束标签
    final restOfOpenLine = parser.current.content.substring(open.end);
    final sameLineClose = closePattern.firstMatch(restOfOpenLine);
    if (sameLineClose != null) {
      final body = restOfOpenLine.substring(0, sameLineClose.start);
      if (body.trim().isNotEmpty) childLines.add(body);
      foundEnd = true;
      parser.advance();
    } else {
      if (restOfOpenLine.trim().isNotEmpty) childLines.add(restOfOpenLine);
      parser.advance();

      while (!parser.isDone) {
        final lineContent = parser.current.content;
        final close = closePattern.firstMatch(lineContent);
        if (close != null) {
          final body = lineContent.substring(0, close.start);
          if (body.trim().isNotEmpty) childLines.add(body);
          foundEnd = true;
          parser.advance();
          break;
        }

        childLines.add(lineContent);
        parser.advance();
      }
    }

    // 将捕获到的所有行合并，并包装成 gamification-hide 元素
    final el = md.Element('gamification-hide', [
      md.Text(childLines.join('\n')),
    ]);
    el.attributes['type'] = type;
    el.attributes['price'] = price;
    if (showText != null) el.attributes['show'] = showText;
    el.attributes['foundEnd'] = foundEnd.toString();
    return el;
  }
}

/// Padding Builders
class BlockquotePaddingBuilder extends MarkdownPaddingBuilder {
  int _paragraphIndex = 0;
  int _paragraphCount = 0;

  @override
  void visitElementBefore(md.Element element) {
    _paragraphIndex = 0;
    _paragraphCount = element.children?.whereType<md.Element>().length ?? 0;
  }

  @override
  EdgeInsets getPadding() {
    _paragraphIndex++;
    if (_paragraphCount > 1 && _paragraphIndex < _paragraphCount) {
      return const EdgeInsets.only(bottom: 16);
    }
    return EdgeInsets.zero;
  }
}

/// Element Builders
class BlockquoteBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    const color = Colors.green;
    const icon = Icons.check_circle_outline;

    // We don't have access to the pre-rendered children in visitElementAfter if we just use the text.
    // Standard blockquote has its own children parsed, but MarkdownElementBuilder is limited.
    // If we return a widget here, flutter_markdown uses it instead of standard blockquote.
    // We will just use textContent like the old RegionElementBuilder did.
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.05),
        border: const Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              element.textContent,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class CalloutElementBuilder extends MarkdownElementBuilder {
  @override
  bool isBlockElement() => true;
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final colors = ArticlePreviewPalette.of(context);
    final type = element.attributes['type'] ?? 'info';
    Color color;
    String label;
    IconData icon;

    switch (type) {
      case 'danger':
        color = const Color(0xffdc2626);
        label = 'DANGER';
        icon = Icons.error_outline;
        break;
      case 'warning':
        color = const Color(0xffb45309);
        label = 'WARNING';
        icon = Icons.warning_amber_rounded;
        break;
      case 'question':
        color = const Color(0xff7c3aed);
        label = 'QUESTION';
        icon = Icons.help_outline;
        break;
      default:
        color = const Color(0xff2563eb);
        label = 'INFO';
        icon = Icons.info_outline;
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12),
      clipBehavior: Clip.antiAlias, // For rounded corners
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: colors.dark ? 0.5 : 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            width: double.infinity,
            color: color,
            child: Row(
              children: [
                Icon(icon, color: Colors.white, size: 14),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
          // Content Area
          Container(
            padding: const EdgeInsets.all(12),
            width: double.infinity,
            color: colors.hover,
            child: Text(
              element.textContent,
              style: TextStyle(color: colors.main, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class ProgressElementBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final colors = ArticlePreviewPalette.of(context);
    final value = double.tryParse(element.attributes['value'] ?? '0') ?? 0;
    return Container(
      width: 120,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LinearProgressIndicator(
        value: value.clamp(0, 100) / 100,
        color: colors.accent,
        backgroundColor: colors.input,
        minHeight: 6,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

class StatusBadgeElementBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final status = element.attributes['status'] ?? 'default';
    final Color color = switch (status) {
      'p' => isDark ? const Color(0xff34d399) : const Color(0xff047857),
      'w' => isDark ? const Color(0xfffbbf24) : const Color(0xff92400e),
      'e' => isDark ? const Color(0xfff87171) : const Color(0xffb91c1c),
      _ => isDark ? const Color(0xff60a5fa) : const Color(0xff1d4ed8),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: isDark ? 0.4 : 0.3)),
      ),
      child: Text(
        element.textContent,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class KeyboardElementBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final colors = ArticlePreviewPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: colors.input,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(4),
        boxShadow: [
          BoxShadow(color: colors.border, offset: const Offset(0, 1)),
        ],
      ),
      child: Text(
        element.textContent,
        style: TextStyle(
          color: colors.main,
          fontFamily: 'monospace',
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class HighlightElementBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      color: isDark
          ? const Color(0xff854d0e).withValues(alpha: 0.5)
          : const Color(0xfffef08a).withValues(alpha: 0.85),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        element.textContent,
        style: TextStyle(
          color: isDark ? const Color(0xfffef08a) : const Color(0xff713f12),
          fontSize: 15,
          height: 1.6,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class ErrorBlockBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF7F1D1D).withValues(alpha: 0.3)
            : Colors.red.withValues(alpha: 0.1),
        border: Border.all(
          color: isDark
              ? Colors.red.shade400.withValues(alpha: 0.5)
              : Colors.red.withValues(alpha: 0.5),
        ),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            color: isDark ? Colors.red.shade300 : Colors.red.shade700,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            element.textContent,
            style: TextStyle(
              color: isDark ? Colors.red.shade200 : Colors.red.shade700,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class CustomContainerBuilder extends MarkdownElementBuilder {
  CustomContainerBuilder({this.api, this.onLinkTap, this.onImageTap});
  final AdminApiClient? api;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<String>? onImageTap;
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final containerName = (element.attributes['name'] ?? '').toLowerCase();
    if (containerName == 'article') {
      final colors = ArticlePreviewPalette.of(context);
      return ArticleReferenceCard(
        child: ArticlePreviewMarkdown(
          data: element.textContent,
          api: api,
          onLinkTap: onLinkTap,
          onImageTap: onImageTap,
          styleSheet: articlePreviewStyle(context).copyWith(
            p: TextStyle(fontSize: 13, height: 1.6, color: colors.body),
            a: TextStyle(
              fontSize: 16,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: colors.accent,
            ),
          ),
        ),
      );
    }
    if (containerName == 'asciinema-player' || containerName == 'asciinema') {
      return AsciinemaPreviewCard(element: element, api: api);
    }
    if (containerName == 'model-3d' ||
        containerName == '3d-model' ||
        containerName == 'model3d' ||
        containerName == '3d') {
      return Model3dPreviewCard(
        element: element,
        api: api,
        onLinkTap: onLinkTap,
      );
    }
    return SizedBox(
      width: double.infinity,
      child: ArticlePreviewMarkdown(
        data: element.textContent,
        api: api,
        onLinkTap: onLinkTap,
        onImageTap: onImageTap,
      ),
    );
  }
}

class AsciinemaPreviewCard extends StatefulWidget {
  const AsciinemaPreviewCard({super.key, required this.element, this.api});

  final md.Element element;
  final AdminApiClient? api;

  @override
  State<AsciinemaPreviewCard> createState() => _AsciinemaPreviewCardState();
}

class _AsciinemaPreviewCardState extends State<AsciinemaPreviewCard> {
  AsciicastEditorController? _previewController;
  bool _loadingCast = false;
  bool _showTerminalPreview = false;
  String? _loadError;
  String? _loadedSrc;

  ({
    String src,
    String title,
    String idleTimeLimit,
    String speed,
    bool pauseOnMarkers,
  })
  _extractConfig() {
    final attrs = widget.element.attributes;
    var src = attrs['src'] ?? attrs['url'] ?? '';
    var title = attrs['title'] ?? '';
    final idle =
        attrs['idletimelimit'] ??
        attrs['idle-time-limit'] ??
        attrs['idle_time_limit'] ??
        '2';
    final speed = attrs['speed'] ?? '1';
    final pauseOnMarkers =
        (attrs['pauseonmarkers'] ??
                attrs['pause-on-markers'] ??
                attrs['pause_on_markers'] ??
                'true')
            .toLowerCase() !=
        'false';

    final body = widget.element.textContent.trim();
    if (body.isNotEmpty) {
      final linkMatch = RegExp(r'\[([^\]]*)\]\(([^)]+)\)').firstMatch(body);
      if (linkMatch != null) {
        if (title.isEmpty) title = linkMatch.group(1)!.trim();
        if (src.isEmpty) src = linkMatch.group(2)!.trim();
      } else if (src.isEmpty) {
        for (final rawLine in body.split('\n')) {
          final line = rawLine.trim();
          if (line.startsWith('/') ||
              line.startsWith('http://') ||
              line.startsWith('https://')) {
            src = line;
            break;
          }
        }
      }
    }
    if (title.isEmpty) {
      title = src.isEmpty ? 'Asciinema Recording' : src.split('/').last;
    }
    return (
      src: src,
      title: title,
      idleTimeLimit: idle,
      speed: speed,
      pauseOnMarkers: pauseOnMarkers,
    );
  }

  @override
  void dispose() {
    _previewController?.dispose();
    super.dispose();
  }

  Future<void> _toggleLivePreview(String src) async {
    if (_showTerminalPreview) {
      _previewController?.pause();
      setState(() => _showTerminalPreview = false);
      return;
    }

    setState(() {
      _showTerminalPreview = true;
      _loadError = null;
    });

    if (_previewController != null && _loadedSrc == src) {
      return;
    }

    setState(() => _loadingCast = true);
    try {
      String castText;
      if (widget.api != null && src.isNotEmpty) {
        castText = await widget.api!.fetchTextResource(src);
      } else {
        castText = '';
      }
      if (!mounted) return;
      _previewController?.dispose();
      _previewController = AsciicastEditorController(
        initialCastContent: castText,
        initialClipName: src.split('/').last,
      );
      _loadedSrc = src;
      setState(() => _loadingCast = false);
    } catch (e) {
      if (!mounted) return;
      _previewController?.dispose();
      _previewController = AsciicastEditorController();
      setState(() {
        _loadingCast = false;
        _loadError = '加载远程录屏失败，已载入演示预览 ($e)';
      });
    }
  }

  Future<void> _openNleDialog(String src, String title) async {
    String? initialCast;
    if (widget.api != null && src.isNotEmpty) {
      try {
        initialCast = await widget.api!.fetchTextResource(src);
      } catch (_) {}
    }
    if (!mounted) return;
    await AsciicastEditorDialog.show(
      context,
      initialCastContent: initialCast,
      initialFileName: title.endsWith('.cast') ? title : '$title.cast',
      exportButtonLabel: '完成预览剪辑',
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ArticlePreviewPalette.of(context);
    final cfg = _extractConfig();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: colors.input,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: colors.hover,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.terminal, size: 16, color: Colors.cyan),
                    const SizedBox(width: 6),
                    Text(
                      cfg.title,
                      style: TextStyle(
                        color: colors.main,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'idleTimeLimit: ${cfg.idleTimeLimit}s · ${cfg.speed}x · pauseOnMarkers: ${cfg.pauseOnMarkers}',
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: 10,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: () => _toggleLivePreview(cfg.src),
                      icon: Icon(
                        _showTerminalPreview
                            ? Icons.visibility_off_outlined
                            : Icons.play_circle_outline,
                        size: 15,
                      ),
                      label: Text(
                        _showTerminalPreview
                            ? '收起 termui_flutter 预览'
                            : 'termui_flutter 实时预览',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 4),
                    OutlinedButton.icon(
                      onPressed: () => _openNleDialog(cfg.src, cfg.title),
                      icon: const Icon(Icons.video_settings_outlined, size: 14),
                      label: const Text(
                        '非线性编辑器',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (cfg.src.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Text(
                '录屏源: ${cfg.src}',
                style: TextStyle(
                  color: colors.body,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          if (_showTerminalPreview)
            Container(
              height: 300,
              padding: const EdgeInsets.all(10),
              color: const Color(0xFF0B0E14),
              child: _loadingCast
                  ? const Center(child: CircularProgressIndicator())
                  : _previewController == null
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        if (_loadError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              _loadError!,
                              style: const TextStyle(
                                color: Colors.amber,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        Expanded(
                          child: AsciicastTerminalPreview(
                            controller: _previewController!,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ListenableBuilder(
                          listenable: _previewController!,
                          builder: (context, _) {
                            final ctrl = _previewController!;
                            return Row(
                              children: [
                                IconButton(
                                  icon: Icon(
                                    ctrl.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  onPressed: ctrl.togglePlay,
                                ),
                                Expanded(
                                  child: Slider(
                                    value: ctrl.playheadTime.clamp(
                                      0.0,
                                      ctrl.totalDuration > 0
                                          ? ctrl.totalDuration
                                          : 1.0,
                                    ),
                                    min: 0.0,
                                    max: ctrl.totalDuration > 0
                                        ? ctrl.totalDuration
                                        : 1.0,
                                    onChanged: (v) {
                                      ctrl.pause();
                                      ctrl.seek(v);
                                    },
                                  ),
                                ),
                                TextButton(
                                  onPressed: ctrl.jumpToFinalResult,
                                  child: const Text(
                                    '查看最终结果',
                                    style: TextStyle(
                                      color: Colors.tealAccent,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class GamificationHideBuilder extends MarkdownElementBuilder {
  GamificationHideBuilder({this.api, this.onLinkTap, this.onImageTap});
  final AdminApiClient? api;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<String>? onImageTap;
  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final type = element.attributes['type'] ?? 'hide-text';
    final price = element.attributes['price'] ?? '0';
    final showText = element.attributes['show'];
    final isAttachment = type == 'hide-attachment';
    final content = element.textContent;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerBg = isDark ? const Color(0xff92400e) : const Color(0xffb45309);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xff78350f).withValues(alpha: 0.22)
            : Colors.amber.withValues(alpha: 0.08),
        border: Border.all(
          color: isDark
              ? const Color(0xfff59e0b).withValues(alpha: 0.45)
              : const Color(0xffd97706).withValues(alpha: 0.35),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: headerBg,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(7),
                topRight: Radius.circular(7),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isAttachment ? Icons.attach_file : Icons.lock_open,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 6),
                Text(
                  showText ?? (isAttachment ? '付费附件区块' : '付费隐藏内容'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (price != '0') ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      '$price 积分',
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: ArticlePreviewMarkdown(
              data: content.trim().isEmpty ? '_该区块内容为空_' : content,
              api: api,
              onLinkTap: onLinkTap,
              onImageTap: onImageTap,
            ),
          ),
        ],
      ),
    );
  }
}

class StoreItemBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff60a5fa) : const Color(0xff1d4ed8);
    final id = element.attributes['id'] ?? '0';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.4 : 0.25),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shopping_bag_outlined, color: accent, size: 18),
          const SizedBox(width: 8),
          Text(
            '商店物品引用 (ID: $id)',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.arrow_forward_ios, color: accent, size: 10),
        ],
      ),
    );
  }
}

class TextTemplateBuilder extends MarkdownElementBuilder {
  TextTemplateBuilder({
    this.api,
    this.onLinkTap,
    this.onImageTap,
    this.renderingTemplateIds = const <int>{},
  });

  final AdminApiClient? api;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<String>? onImageTap;
  final Set<int> renderingTemplateIds;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final id = int.tryParse(element.attributes['id'] ?? '');
    final slug = element.attributes['slug'];
    final currentApi = api;
    if (currentApi == null) {
      return _StaticTemplatePlaceholder(id: id, slug: slug);
    }
    return _TextTemplatePreviewCard(
      api: currentApi,
      templateId: id,
      templateSlug: slug,
      onLinkTap: onLinkTap,
      onImageTap: onImageTap,
      renderingTemplateIds: renderingTemplateIds,
    );
  }
}

class _StaticTemplatePlaceholder extends StatelessWidget {
  const _StaticTemplatePlaceholder({this.id, this.slug});

  final int? id;
  final String? slug;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final label = id != null ? '#$id' : (slug ?? '');
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer.withValues(alpha: 0.35),
        border: Border.all(color: colorScheme.tertiary.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.snippet_folder_outlined,
            size: 16,
            color: colorScheme.tertiary,
          ),
          const SizedBox(width: 6),
          Text(
            '文本模板 $label',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colorScheme.tertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _TextTemplatePreviewCard extends StatefulWidget {
  const _TextTemplatePreviewCard({
    required this.api,
    this.templateId,
    this.templateSlug,
    this.onLinkTap,
    this.onImageTap,
    this.renderingTemplateIds = const <int>{},
  });

  final AdminApiClient api;
  final int? templateId;
  final String? templateSlug;
  final ValueChanged<String>? onLinkTap;
  final ValueChanged<String>? onImageTap;
  final Set<int> renderingTemplateIds;

  @override
  State<_TextTemplatePreviewCard> createState() =>
      _TextTemplatePreviewCardState();
}

class _TextTemplatePreviewCardState extends State<_TextTemplatePreviewCard> {
  late TextTemplatePreviewCache _cache;

  @override
  void initState() {
    super.initState();
    _cache = TextTemplatePreviewCache.forApi(widget.api);
    if (!_cache.loaded) {
      unawaited(_cache.ensureLoaded(widget.api));
    }
  }

  @override
  void didUpdateWidget(covariant _TextTemplatePreviewCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _cache = TextTemplatePreviewCache.forApi(widget.api);
      if (!_cache.loaded) {
        unawaited(_cache.ensureLoaded(widget.api));
      }
    }
  }

  Future<void> _editTemplate(TextTemplateItem item) async {
    TextTemplateItem target = item;
    try {
      target = await widget.api.getTextTemplate(item.id);
    } catch (_) {}
    if (!mounted) return;
    await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) =>
          TextTemplateEditorDialog(api: widget.api, template: target),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final accent = isDark ? const Color(0xff2dd4bf) : const Color(0xff0f766e);

    return ListenableBuilder(
      listenable: _cache,
      builder: (context, _) {
        final item = _cache.resolve(
          id: widget.templateId,
          slug: widget.templateSlug,
        );
        final keyLabel = widget.templateId != null
            ? '#${widget.templateId}'
            : (widget.templateSlug ?? '');

        if (!_cache.loaded && !_cache.failed) {
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.1 : 0.06),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '文本模板 $keyLabel',
                  style: TextStyle(fontSize: 12, color: accent),
                ),
              ],
            ),
          );
        }

        if (item == null) {
          return Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.errorContainer.withValues(alpha: 0.4),
              border: Border.all(
                color: colorScheme.error.withValues(alpha: 0.4),
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: colorScheme.error,
                ),
                const SizedBox(width: 6),
                Text(
                  '${t(context, 'text_template_not_found', fallback: '模板未找到')} ($keyLabel)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.error,
                  ),
                ),
              ],
            ),
          );
        }

        final isCycle =
            widget.renderingTemplateIds.contains(item.id) ||
            widget.renderingTemplateIds.length >= 5;

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: isDark ? 0.08 : 0.04),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.35 : 0.25),
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                color: accent.withValues(alpha: isDark ? 0.16 : 0.1),
                child: Row(
                  children: [
                    Icon(
                      Icons.snippet_folder_outlined,
                      size: 15,
                      color: accent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _TemplateRefCountBadge(count: item.referenceCount),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(4),
                      onTap: () => _editTemplate(item),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_outlined, size: 13, color: accent),
                            const SizedBox(width: 3),
                            Text(
                              t(context, 'edit', fallback: '编辑'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: isCycle
                    ? Text(
                        '循环引用已截断 (${item.name})',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.error,
                        ),
                      )
                    : MarkdownBody(
                        data: item.content,
                        selectable: false,
                        extensionSet: markdownEditorExtensionSet(),
                        styleSheet: articlePreviewStyle(context),
                        onTapLink: (text, href, title) {
                          if (href != null && href.isNotEmpty) {
                            widget.onLinkTap?.call(href);
                          }
                        },
                        builders: markdownEditorBuilders(
                          api: widget.api,
                          onLinkTap: widget.onLinkTap,
                          onImageTap: widget.onImageTap,
                          renderingTemplateIds: <int>{
                            ...widget.renderingTemplateIds,
                            item.id,
                          },
                        ),
                        paddingBuilders: markdownEditorPaddingBuilders(),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Renders the legacy `[hide-image]` / `[attachment]` placeholders with the
/// same wording the server substitutes (`LEGACY_HIDE_IMAGE_HTML` /
/// `LEGACY_ATTACHMENT_HTML`), so the preview matches what readers see.
class MarkdownRegionBuilder extends MarkdownElementBuilder {
  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? const Color(0xffcbd5e1) : const Color(0xff334155);
    final isHideImage = element.attributes['kind'] == 'hide-image';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: isDark ? 0.1 : 0.06),
        border: Border.all(color: fg.withValues(alpha: isDark ? 0.3 : 0.25)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isHideImage ? Icons.image_outlined : Icons.attach_file,
            color: fg,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: isHideImage ? '付费图片已隐藏' : '专属附件已隐藏',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const TextSpan(text: '：购买文章后解锁。'),
              ],
            ),
            style: TextStyle(color: fg, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class Model3dPreviewCard extends StatefulWidget {
  const Model3dPreviewCard({
    super.key,
    required this.element,
    this.api,
    this.onLinkTap,
  });

  final md.Element element;
  final AdminApiClient? api;
  final ValueChanged<String>? onLinkTap;

  @override
  State<Model3dPreviewCard> createState() => _Model3dPreviewCardState();
}

class _Model3dPreviewCardState extends State<Model3dPreviewCard>
    with SingleTickerProviderStateMixin {
  bool _showInteractivePreview = false;
  bool _loadingModel = false;
  bool _autoRotate = true;
  bool _wireframe = false;
  String? _loadError;
  String? _loadedSrc;
  _ParsedMesh3D? _mesh;

  double _yaw = 0.6;
  double _pitch = 0.35;
  double _zoom = 1.0;

  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    final cfg = _extractConfig();
    _autoRotate = cfg.autoRotate;
    _wireframe = cfg.wireframe;
    _spinController =
        AnimationController(vsync: this, duration: const Duration(seconds: 12))
          ..addListener(() {
            if (_autoRotate && _showInteractivePreview && _mesh != null) {
              setState(() {
                _yaw += 0.012;
              });
            }
          });
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  ({
    String src,
    String title,
    String poster,
    String format,
    int height,
    bool autoRotate,
    bool cameraControls,
    bool wireframe,
    String background,
  })
  _extractConfig() {
    final attrs = widget.element.attributes;
    var src = attrs['src'] ?? attrs['url'] ?? '';
    var title = attrs['title'] ?? '';
    var poster = attrs['poster'] ?? attrs['cover'] ?? '';
    var rawHeight = attrs['height'] ?? '440';
    var rawAutoRotate =
        attrs['autorotate'] ??
        attrs['auto-rotate'] ??
        attrs['auto_rotate'] ??
        'true';
    var rawCameraControls =
        attrs['cameracontrols'] ??
        attrs['camera-controls'] ??
        attrs['camera_controls'] ??
        'true';
    var rawWireframe = attrs['wireframe'] ?? 'false';
    var background = attrs['background'] ?? attrs['bg'] ?? 'auto';

    final body = widget.element.textContent;
    final linkMatch = RegExp(r'\[([^\]]*)\]\(([^)\s]+)\)').firstMatch(body);
    if (linkMatch != null) {
      if (title.trim().isEmpty) title = linkMatch.group(1)?.trim() ?? '';
      if (src.trim().isEmpty) src = linkMatch.group(2)?.trim() ?? '';
    }
    for (final rawLine in body.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('[')) continue;
      if (src.trim().isEmpty &&
          ((line.startsWith('/') && !line.startsWith('//')) ||
              line.startsWith('http://') ||
              line.startsWith('https://'))) {
        src = line;
        continue;
      }
      final sep = line.contains('=') ? line.indexOf('=') : line.indexOf(':');
      if (sep > 0) {
        final k = line.substring(0, sep).trim().toLowerCase();
        var v = line.substring(sep + 1).trim();
        if ((v.startsWith('"') && v.endsWith('"')) ||
            (v.startsWith("'") && v.endsWith("'"))) {
          v = v.substring(1, v.length - 1).trim();
        }
        if (k == 'src' || k == 'url') {
          if (src.trim().isEmpty) src = v;
        } else if (k == 'title' && title.trim().isEmpty) {
          title = v;
        } else if ((k == 'poster' || k == 'cover') && poster.trim().isEmpty) {
          poster = v;
        } else if (k == 'height') {
          rawHeight = v;
        } else if (k == 'autorotate' || k == 'auto-rotate') {
          rawAutoRotate = v;
        } else if (k == 'cameracontrols' || k == 'camera-controls') {
          rawCameraControls = v;
        } else if (k == 'wireframe') {
          rawWireframe = v;
        } else if (k == 'background' || k == 'bg') {
          background = v;
        }
      }
    }

    final cleanSrc = src.trim();
    var cleanTitle = title.trim();
    if (cleanTitle.isEmpty && cleanSrc.isNotEmpty) {
      final segments = Uri.tryParse(cleanSrc)?.pathSegments;
      if (segments != null && segments.isNotEmpty) {
        cleanTitle = segments.last;
      }
    }
    if (cleanTitle.isEmpty) {
      cleanTitle = '3D 模型';
    }

    final format = _detect3dFormat(cleanSrc);
    final parsedHeight =
        (int.tryParse(rawHeight.replaceAll('px', '').trim()) ?? 440).clamp(
          220,
          900,
        );

    return (
      src: cleanSrc,
      title: cleanTitle,
      poster: poster.trim(),
      format: format,
      height: parsedHeight,
      autoRotate: rawAutoRotate.toLowerCase() != 'false',
      cameraControls: rawCameraControls.toLowerCase() != 'false',
      wireframe: rawWireframe.toLowerCase() == 'true',
      background: background.trim().isEmpty ? 'auto' : background.trim(),
    );
  }

  static String _detect3dFormat(String src) {
    if (src.isEmpty) return '3D';
    var clean = src;
    final hashIdx = clean.indexOf('#');
    if (hashIdx >= 0) clean = clean.substring(0, hashIdx);
    final qIdx = clean.indexOf('?');
    if (qIdx >= 0) clean = clean.substring(0, qIdx);
    final dot = clean.lastIndexOf('.');
    if (dot < 0 || dot == clean.length - 1) return '3D';
    final ext = clean.substring(dot + 1).toUpperCase();
    if (ext == 'GLB' ||
        ext == 'GLTF' ||
        ext == 'OBJ' ||
        ext == 'STL' ||
        ext == '3MF') {
      return ext;
    }
    return '3D';
  }

  Future<void> _toggleInteractivePreview(String src, String format) async {
    if (_showInteractivePreview) {
      _spinController.stop();
      setState(() => _showInteractivePreview = false);
      return;
    }
    setState(() {
      _showInteractivePreview = true;
      _loadError = null;
    });

    if (_mesh != null && _loadedSrc == src) {
      if (_autoRotate) _spinController.repeat();
      return;
    }
    if (src.isEmpty) {
      setState(() => _loadError = '未配置有效的 3D 模型地址');
      return;
    }
    if (widget.api == null) {
      setState(() => _loadError = '当前预览上下文未提供 API 客户端，请在前台 Web 查看完整渲染');
      return;
    }

    setState(() => _loadingModel = true);
    try {
      final bytes = await widget.api!.fetchBytesResource(src);
      final parsed = _ParsedMesh3D.parse(bytes, format);
      if (!mounted) return;
      if (parsed == null || parsed.triangles.isEmpty) {
        setState(() {
          _loadingModel = false;
          _loadError = format == 'GLTF'
              ? '外置贴图/缓冲区 .gltf 请在前台 Web 渲染器中查看，推荐使用自包含 .glb 格式'
              : '无法解析该 3D 模型网格（前台 Web Three.js 渲染器仍可正常加载）';
        });
        return;
      }
      setState(() {
        _mesh = parsed;
        _loadedSrc = src;
        _loadingModel = false;
        _loadError = null;
      });
      if (_autoRotate) {
        _spinController.repeat();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingModel = false;
        _loadError = '加载 3D 模型失败: $e';
      });
    }
  }

  Color _resolveStageColor(String bg, bool isDark) {
    final lower = bg.toLowerCase();
    if (lower.startsWith('#')) {
      final hex = lower.substring(1);
      if (hex.length == 6) {
        final v = int.tryParse(hex, radix: 16);
        if (v != null) return Color(0xFF000000 | v);
      } else if (hex.length == 3) {
        final expanded =
            '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
        final v = int.tryParse(expanded, radix: 16);
        if (v != null) return Color(0xFF000000 | v);
      }
    }
    return isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ArticlePreviewPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cfg = _extractConfig();
    final stageColor = _resolveStageColor(cfg.background, isDark);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: colors.input,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: colors.hover,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.view_in_ar, size: 17, color: colors.accent),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '3D · ${cfg.format}',
                        style: TextStyle(
                          color: colors.accent,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        cfg.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.main,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: cfg.src.isEmpty
                          ? null
                          : () =>
                                _toggleInteractivePreview(cfg.src, cfg.format),
                      icon: Icon(
                        _showInteractivePreview
                            ? Icons.visibility_off_outlined
                            : Icons.threed_rotation,
                        size: 15,
                      ),
                      label: Text(
                        _showInteractivePreview ? '收起 3D 预览' : '交互式 3D 预览',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    if (cfg.src.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      OutlinedButton.icon(
                        onPressed: () {
                          final resolved =
                              widget.api?.normalizeUrl(cfg.src) ?? cfg.src;
                          if (widget.onLinkTap != null) {
                            widget.onLinkTap!(resolved);
                          } else {
                            web_helper.openUrl(resolved);
                          }
                        },
                        icon: const Icon(Icons.open_in_new, size: 13),
                        label: const Text(
                          '打开源文件',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  cfg.src.isEmpty ? '未配置有效的 3D 模型地址' : '模型源: ${cfg.src}',
                  style: TextStyle(
                    color: cfg.src.isEmpty ? Colors.redAccent : colors.body,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
                Text(
                  '高度: ${cfg.height}px · 自动旋转: ${cfg.autoRotate ? "开" : "关"} · 线框: ${cfg.wireframe ? "开" : "关"} · 背景: ${cfg.background}',
                  style: TextStyle(
                    color: colors.body.withValues(alpha: 0.78),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (!_showInteractivePreview && cfg.poster.isNotEmpty)
            Container(
              height: 180,
              color: stageColor,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    widget.api?.normalizeUrl(cfg.poster) ?? cfg.poster,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Center(
                      child: Icon(
                        Icons.view_in_ar_outlined,
                        size: 40,
                        color: colors.body.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                  Center(
                    child: FilledButton.icon(
                      onPressed: () =>
                          _toggleInteractivePreview(cfg.src, cfg.format),
                      icon: const Icon(Icons.threed_rotation, size: 16),
                      label: const Text('加载交互式 3D 预览'),
                    ),
                  ),
                ],
              ),
            ),
          if (_showInteractivePreview)
            Container(
              height: cfg.height.toDouble().clamp(240.0, 420.0),
              color: stageColor,
              child: _loadingModel
                  ? const Center(child: CircularProgressIndicator())
                  : _loadError != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _loadError!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark
                                ? Colors.amber.shade200
                                : Colors.brown,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    )
                  : _mesh == null
                  ? const SizedBox.shrink()
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: GestureDetector(
                            onPanUpdate: (details) {
                              setState(() {
                                _yaw += details.delta.dx * 0.012;
                                _pitch = (_pitch + details.delta.dy * 0.012)
                                    .clamp(-1.45, 1.45);
                              });
                            },
                            child: CustomPaint(
                              painter: _Mesh3DPainter(
                                mesh: _mesh!,
                                yaw: _yaw,
                                pitch: _pitch,
                                zoom: _zoom,
                                wireframe: _wireframe,
                                accentColor: colors.accent,
                                isDarkStage:
                                    stageColor.computeLuminance() < 0.5,
                              ),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 10,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '拖拽旋转 · ${_mesh!.triangleCount} 三角面',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          bottom: 6,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: '自动旋转',
                                iconSize: 18,
                                color: _autoRotate
                                    ? colors.accent
                                    : Colors.white70,
                                icon: const Icon(Icons.rotate_right),
                                onPressed: () {
                                  setState(() => _autoRotate = !_autoRotate);
                                  if (_autoRotate) {
                                    _spinController.repeat();
                                  } else {
                                    _spinController.stop();
                                  }
                                },
                              ),
                              IconButton(
                                tooltip: '线框模式',
                                iconSize: 18,
                                color: _wireframe
                                    ? colors.accent
                                    : Colors.white70,
                                icon: const Icon(Icons.grid_4x4),
                                onPressed: () =>
                                    setState(() => _wireframe = !_wireframe),
                              ),
                              IconButton(
                                tooltip: '放大',
                                iconSize: 18,
                                color: Colors.white70,
                                icon: const Icon(Icons.zoom_in),
                                onPressed: () => setState(
                                  () => _zoom = (_zoom * 1.2).clamp(0.4, 3.0),
                                ),
                              ),
                              IconButton(
                                tooltip: '缩小',
                                iconSize: 18,
                                color: Colors.white70,
                                icon: const Icon(Icons.zoom_out),
                                onPressed: () => setState(
                                  () => _zoom = (_zoom / 1.2).clamp(0.4, 3.0),
                                ),
                              ),
                              IconButton(
                                tooltip: '重置视角',
                                iconSize: 18,
                                color: Colors.white70,
                                icon: const Icon(Icons.center_focus_strong),
                                onPressed: () => setState(() {
                                  _yaw = 0.6;
                                  _pitch = 0.35;
                                  _zoom = 1.0;
                                }),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);
  final double x;
  final double y;
  final double z;
}

class _Tri3D {
  const _Tri3D(this.a, this.b, this.c);
  final _Vec3 a;
  final _Vec3 b;
  final _Vec3 c;
}

class _ParsedMesh3D {
  _ParsedMesh3D(this.triangles, this.triangleCount);

  final List<_Tri3D> triangles;
  final int triangleCount;

  static const int _maxPreviewTriangles = 6000;

  static _ParsedMesh3D? parse(Uint8List bytes, String format) {
    if (bytes.isEmpty) return null;
    final fmt = format.toUpperCase();
    List<_Tri3D> raw = const [];
    if (fmt == 'STL') {
      raw = _parseStl(bytes);
    } else if (fmt == 'OBJ') {
      raw = _parseObj(utf8.decode(bytes, allowMalformed: true));
    } else if (fmt == '3MF') {
      raw = _parse3mf(bytes);
    } else if (fmt == 'GLB' || _looksLikeGlb(bytes)) {
      raw = _parseGlb(bytes);
    }
    if (raw.isEmpty) return null;
    final total = raw.length;
    final sampled = _downsample(raw, _maxPreviewTriangles);
    return _ParsedMesh3D(_normalize(sampled), total);
  }

  static bool _looksLikeGlb(Uint8List bytes) {
    return bytes.length >= 12 &&
        bytes[0] == 0x67 &&
        bytes[1] == 0x6C &&
        bytes[2] == 0x54 &&
        bytes[3] == 0x46;
  }

  static List<_Tri3D> _downsample(List<_Tri3D> tris, int maxCount) {
    if (tris.length <= maxCount) return tris;
    final step = tris.length / maxCount;
    final out = <_Tri3D>[];
    for (var i = 0; i < maxCount; i++) {
      out.add(tris[(i * step).floor()]);
    }
    return out;
  }

  static List<_Tri3D> _normalize(List<_Tri3D> tris) {
    var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    var maxX = -double.infinity,
        maxY = -double.infinity,
        maxZ = -double.infinity;
    void visit(_Vec3 v) {
      if (v.x < minX) minX = v.x;
      if (v.y < minY) minY = v.y;
      if (v.z < minZ) minZ = v.z;
      if (v.x > maxX) maxX = v.x;
      if (v.y > maxY) maxY = v.y;
      if (v.z > maxZ) maxZ = v.z;
    }

    for (final t in tris) {
      visit(t.a);
      visit(t.b);
      visit(t.c);
    }
    final cx = (minX + maxX) * 0.5;
    final cy = (minY + maxY) * 0.5;
    final cz = (minZ + maxZ) * 0.5;
    final span = max(max(maxX - minX, maxY - minY), maxZ - minZ);
    final inv = span > 1e-6 ? 1.8 / span : 1.0;

    _Vec3 norm(_Vec3 v) =>
        _Vec3((v.x - cx) * inv, (v.y - cy) * inv, (v.z - cz) * inv);
    return [for (final t in tris) _Tri3D(norm(t.a), norm(t.b), norm(t.c))];
  }

  static List<_Tri3D> _parseStl(Uint8List bytes) {
    // Check binary STL first
    if (bytes.length >= 84) {
      final bd = ByteData.sublistView(bytes);
      final triCount = bd.getUint32(80, Endian.little);
      final expectedLen = 84 + triCount * 50;
      if (triCount > 0 && expectedLen <= bytes.length && triCount < 5000000) {
        final out = <_Tri3D>[];
        var offset = 84;
        for (var i = 0; i < triCount; i++) {
          offset += 12; // skip normal
          final a = _Vec3(
            bd.getFloat32(offset, Endian.little),
            bd.getFloat32(offset + 4, Endian.little),
            bd.getFloat32(offset + 8, Endian.little),
          );
          final b = _Vec3(
            bd.getFloat32(offset + 12, Endian.little),
            bd.getFloat32(offset + 16, Endian.little),
            bd.getFloat32(offset + 20, Endian.little),
          );
          final c = _Vec3(
            bd.getFloat32(offset + 24, Endian.little),
            bd.getFloat32(offset + 28, Endian.little),
            bd.getFloat32(offset + 32, Endian.little),
          );
          out.add(_Tri3D(a, b, c));
          offset += 38; // 36 bytes vertices + 2 bytes attr
        }
        return out;
      }
    }
    // ASCII STL fallback
    final text = utf8.decode(bytes, allowMalformed: true);
    final verts = <_Vec3>[];
    final reg = RegExp(
      r'vertex\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)',
    );
    for (final m in reg.allMatches(text)) {
      final x = double.tryParse(m.group(1) ?? '');
      final y = double.tryParse(m.group(2) ?? '');
      final z = double.tryParse(m.group(3) ?? '');
      if (x != null && y != null && z != null) {
        verts.add(_Vec3(x, y, z));
      }
    }
    final out = <_Tri3D>[];
    for (var i = 0; i + 2 < verts.length; i += 3) {
      out.add(_Tri3D(verts[i], verts[i + 1], verts[i + 2]));
    }
    return out;
  }

  static List<_Tri3D> _parseObj(String text) {
    final verts = <_Vec3>[];
    final tris = <_Tri3D>[];
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.startsWith('v ')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 4) {
          final x = double.tryParse(parts[1]);
          final y = double.tryParse(parts[2]);
          final z = double.tryParse(parts[3]);
          if (x != null && y != null && z != null) {
            verts.add(_Vec3(x, y, z));
          }
        }
      } else if (line.startsWith('f ')) {
        final parts = line.split(RegExp(r'\s+')).skip(1).toList();
        final idx = <int>[];
        for (final p in parts) {
          final rawIdx = int.tryParse(p.split('/').first);
          if (rawIdx == null) continue;
          final resolved = rawIdx > 0 ? rawIdx - 1 : verts.length + rawIdx;
          if (resolved >= 0 && resolved < verts.length) {
            idx.add(resolved);
          }
        }
        for (var i = 1; i + 1 < idx.length; i++) {
          tris.add(_Tri3D(verts[idx[0]], verts[idx[i]], verts[idx[i + 1]]));
        }
      }
    }
    return tris;
  }

  static List<_Tri3D> _parse3mf(Uint8List bytes) {
    final tris = <_Tri3D>[];
    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      return const [];
    }

    final meshBlockReg = RegExp(
      r'<mesh\b[^>]*>([\s\S]*?)</mesh>',
      caseSensitive: false,
    );
    final vertexReg = RegExp(
      r'''<vertex\b[^>]*\bx\s*=\s*["']([^"']+)["'][^>]*\by\s*=\s*["']([^"']+)["'][^>]*\bz\s*=\s*["']([^"']+)["']''',
      caseSensitive: false,
    );
    final triangleReg = RegExp(
      r'''<triangle\b[^>]*\bv1\s*=\s*["'](\d+)["'][^>]*\bv2\s*=\s*["'](\d+)["'][^>]*\bv3\s*=\s*["'](\d+)["']''',
      caseSensitive: false,
    );

    for (final file in archive) {
      if (!file.isFile) continue;
      final lowerName = file.name.toLowerCase();
      if (!lowerName.endsWith('.model')) continue;
      final content = file.content;
      if (content.isEmpty) continue;
      final xmlText = utf8.decode(content, allowMalformed: true);
      for (final meshMatch in meshBlockReg.allMatches(xmlText)) {
        final meshBody = meshMatch.group(1) ?? '';
        final verts = <_Vec3>[];
        for (final vm in vertexReg.allMatches(meshBody)) {
          final x = double.tryParse(vm.group(1) ?? '');
          final y = double.tryParse(vm.group(2) ?? '');
          final z = double.tryParse(vm.group(3) ?? '');
          if (x != null && y != null && z != null) {
            // 3MF uses Z-up; map to Y-up for preview stage.
            verts.add(_Vec3(x, z, -y));
          }
        }
        if (verts.isEmpty) continue;
        for (final tm in triangleReg.allMatches(meshBody)) {
          final v1 = int.tryParse(tm.group(1) ?? '');
          final v2 = int.tryParse(tm.group(2) ?? '');
          final v3 = int.tryParse(tm.group(3) ?? '');
          if (v1 != null &&
              v2 != null &&
              v3 != null &&
              v1 >= 0 &&
              v2 >= 0 &&
              v3 >= 0 &&
              v1 < verts.length &&
              v2 < verts.length &&
              v3 < verts.length) {
            tris.add(_Tri3D(verts[v1], verts[v2], verts[v3]));
          }
        }
      }
    }
    return tris;
  }

  static List<_Tri3D> _parseGlb(Uint8List bytes) {
    if (bytes.length < 20 || !_looksLikeGlb(bytes)) return const [];
    final bd = ByteData.sublistView(bytes);
    final jsonLen = bd.getUint32(12, Endian.little);
    final jsonType = bd.getUint32(16, Endian.little);
    if (jsonType != 0x4E4F534A || 20 + jsonLen > bytes.length) return const [];
    final jsonStr = utf8.decode(
      bytes.sublist(20, 20 + jsonLen),
      allowMalformed: true,
    );
    final dynamic doc = jsonDecode(jsonStr);
    if (doc is! Map<String, dynamic>) return const [];

    final binHeaderOffset = 20 + jsonLen;
    if (binHeaderOffset + 8 > bytes.length) return const [];
    final binLen = bd.getUint32(binHeaderOffset, Endian.little);
    final binType = bd.getUint32(binHeaderOffset + 4, Endian.little);
    if (binType != 0x004E4942) return const [];
    final binStart = binHeaderOffset + 8;
    final binEnd = min(bytes.length, binStart + binLen);
    final binView = ByteData.sublistView(bytes, binStart, binEnd);

    final accessors = (doc['accessors'] as List?) ?? const [];
    final bufferViews = (doc['bufferViews'] as List?) ?? const [];
    final meshes = (doc['meshes'] as List?) ?? const [];
    final tris = <_Tri3D>[];

    List<_Vec3> readPositions(int accessorIdx) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return const [];
      final acc = accessors[accessorIdx] as Map<String, dynamic>;
      final bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) {
        return const [];
      }
      final bv = bufferViews[bvIdx] as Map<String, dynamic>;
      final count = (acc['count'] as int?) ?? 0;
      final baseOffset =
          ((bv['byteOffset'] as int?) ?? 0) +
          ((acc['byteOffset'] as int?) ?? 0);
      final stride = (bv['byteStride'] as int?) ?? 12;
      final out = <_Vec3>[];
      for (var i = 0; i < count; i++) {
        final o = baseOffset + i * stride;
        if (o + 12 > binView.lengthInBytes) break;
        out.add(
          _Vec3(
            binView.getFloat32(o, Endian.little),
            binView.getFloat32(o + 4, Endian.little),
            binView.getFloat32(o + 8, Endian.little),
          ),
        );
      }
      return out;
    }

    List<int> readIndices(int accessorIdx) {
      if (accessorIdx < 0 || accessorIdx >= accessors.length) return const [];
      final acc = accessors[accessorIdx] as Map<String, dynamic>;
      final bvIdx = acc['bufferView'] as int?;
      if (bvIdx == null || bvIdx < 0 || bvIdx >= bufferViews.length) {
        return const [];
      }
      final bv = bufferViews[bvIdx] as Map<String, dynamic>;
      final count = (acc['count'] as int?) ?? 0;
      final compType = (acc['componentType'] as int?) ?? 5123;
      final baseOffset =
          ((bv['byteOffset'] as int?) ?? 0) +
          ((acc['byteOffset'] as int?) ?? 0);
      final out = <int>[];
      for (var i = 0; i < count; i++) {
        if (compType == 5121) {
          final o = baseOffset + i;
          if (o + 1 > binView.lengthInBytes) break;
          out.add(binView.getUint8(o));
        } else if (compType == 5123) {
          final o = baseOffset + i * 2;
          if (o + 2 > binView.lengthInBytes) break;
          out.add(binView.getUint16(o, Endian.little));
        } else if (compType == 5125) {
          final o = baseOffset + i * 4;
          if (o + 4 > binView.lengthInBytes) break;
          out.add(binView.getUint32(o, Endian.little));
        }
      }
      return out;
    }

    for (final mesh in meshes) {
      if (mesh is! Map<String, dynamic>) continue;
      final primitives = (mesh['primitives'] as List?) ?? const [];
      for (final prim in primitives) {
        if (prim is! Map<String, dynamic>) continue;
        final mode = (prim['mode'] as int?) ?? 4;
        if (mode != 4) continue; // TRIANGLES
        final attrs = prim['attributes'] as Map<String, dynamic>?;
        final posIdx = attrs?['POSITION'] as int?;
        if (posIdx == null) continue;
        final positions = readPositions(posIdx);
        if (positions.isEmpty) continue;
        final indicesIdx = prim['indices'] as int?;
        if (indicesIdx != null) {
          final idx = readIndices(indicesIdx);
          for (var i = 0; i + 2 < idx.length; i += 3) {
            final i0 = idx[i], i1 = idx[i + 1], i2 = idx[i + 2];
            if (i0 < positions.length &&
                i1 < positions.length &&
                i2 < positions.length) {
              tris.add(_Tri3D(positions[i0], positions[i1], positions[i2]));
            }
          }
        } else {
          for (var i = 0; i + 2 < positions.length; i += 3) {
            tris.add(_Tri3D(positions[i], positions[i + 1], positions[i + 2]));
          }
        }
      }
    }
    return tris;
  }
}

class _Mesh3DPainter extends CustomPainter {
  _Mesh3DPainter({
    required this.mesh,
    required this.yaw,
    required this.pitch,
    required this.zoom,
    required this.wireframe,
    required this.accentColor,
    required this.isDarkStage,
  });

  final _ParsedMesh3D mesh;
  final double yaw;
  final double pitch;
  final double zoom;
  final bool wireframe;
  final Color accentColor;
  final bool isDarkStage;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = cos(yaw), sy = sin(yaw);
    final cp = cos(pitch), sp = sin(pitch);
    final scale = min(size.width, size.height) * 0.38 * zoom;
    final ox = size.width * 0.5;
    final oy = size.height * 0.5;

    _Vec3 rotate(_Vec3 v) {
      final x1 = v.x * cy - v.z * sy;
      final z1 = v.x * sy + v.z * cy;
      final y2 = v.y * cp - z1 * sp;
      final z2 = v.y * sp + z1 * cp;
      return _Vec3(x1, y2, z2);
    }

    Offset project(_Vec3 v) {
      final depth = 4.2 / (4.2 - v.z).clamp(0.6, 12.0);
      return Offset(ox + v.x * scale * depth, oy - v.y * scale * depth);
    }

    final drawList = <({double z, Path path, double light})>[];
    for (final tri in mesh.triangles) {
      final a = rotate(tri.a);
      final b = rotate(tri.b);
      final c = rotate(tri.c);
      final ux = b.x - a.x, uy = b.y - a.y, uz = b.z - a.z;
      final vx = c.x - a.x, vy = c.y - a.y, vz = c.z - a.z;
      final nx = uy * vz - uz * vy;
      final ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;
      final len = sqrt(nx * nx + ny * ny + nz * nz);
      final light = len > 1e-6
          ? ((nx * 0.35 + ny * 0.65 + nz * 0.68) / len).abs().clamp(0.18, 1.0)
          : 0.5;

      final pa = project(a);
      final pb = project(b);
      final pc = project(c);
      final path = Path()
        ..moveTo(pa.dx, pa.dy)
        ..lineTo(pb.dx, pb.dy)
        ..lineTo(pc.dx, pc.dy)
        ..close();
      drawList.add((z: (a.z + b.z + c.z) / 3.0, path: path, light: light));
    }

    drawList.sort((a, b) => a.z.compareTo(b.z));

    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = wireframe ? 0.9 : 0.45
      ..color = wireframe
          ? accentColor.withValues(alpha: 0.85)
          : (isDarkStage
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.08));

    final baseColor = isDarkStage
        ? const Color(0xFF94A3B8)
        : const Color(0xFF64748B);

    for (final item in drawList) {
      if (!wireframe) {
        fillPaint.color = Color.lerp(
          baseColor.withValues(alpha: 0.35),
          accentColor.withValues(alpha: 0.92),
          item.light * 0.65,
        )!;
        canvas.drawPath(item.path, fillPaint);
      }
      canvas.drawPath(item.path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _Mesh3DPainter oldDelegate) {
    return oldDelegate.mesh != mesh ||
        oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch ||
        oldDelegate.zoom != zoom ||
        oldDelegate.wireframe != wireframe ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.isDarkStage != isDarkStage;
  }
}
