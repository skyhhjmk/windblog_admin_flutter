part of 'package:windblog_admin_flutter/main.dart';

// Regex for markdown image syntax: ![alt](url)
final _imageRegExp = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');
final _textTemplateRegExp = RegExp(
  r'\[\s*text-template\s+[^\]]+\]',
  caseSensitive: false,
);

/// Browsers can render these inline; other `image/*` payloads (PSD, ...)
/// become download links instead of broken images.
const _inlineImageMimeTypes = <String>{
  'image/png',
  'image/jpeg',
  'image/gif',
  'image/webp',
  'image/bmp',
  'image/tiff',
  'image/svg+xml',
  'image/avif',
  'image/heic',
  'image/heif',
};

/// Normalizes a stored media URL to the public `/uploads/...` path so the
/// same markdown works on every region host.
String markdownMediaUrl(MediaItem item, {bool preferWebp = true}) {
  String candidate = item.url;
  if (preferWebp && item.isImage) {
    final webp = item.thumbnailUrl?.trim();
    if (webp != null && webp.isNotEmpty) {
      candidate = webp;
    } else {
      final metaWebp = item.metadata['webpUrl']?.toString().trim();
      if (metaWebp != null && metaWebp.isNotEmpty) {
        candidate = metaWebp;
      }
    }
  }
  final url = candidate.trim();
  final uri = Uri.tryParse(url);
  if (uri == null ||
      (uri.scheme != 'http' && uri.scheme != 'https') ||
      uri.host.isEmpty ||
      !(uri.path == '/uploads' || uri.path.startsWith('/uploads/'))) {
    return url;
  }
  final schemeEnd = url.indexOf('://');
  final pathStart = schemeEnd < 0 ? -1 : url.indexOf('/', schemeEnd + 3);
  return pathStart < 0 ? url : url.substring(pathStart);
}

/// Images stay inline; every other file becomes a download link so archives,
/// office documents and 3D models keep their original file name.
String markdownMediaReference(
  MediaItem item, {
  String fallbackName = '',
  bool preferWebp = true,
}) {
  final url = markdownMediaUrl(item, preferWebp: preferWebp);
  if (url.isEmpty) return '';
  final storedName = item.fileName.trim();
  var name = storedName.isEmpty ? fallbackName.trim() : storedName;
  if (name.isEmpty) {
    final segments = Uri.tryParse(url)?.pathSegments;
    if (segments != null && segments.isNotEmpty) name = segments.last;
  }
  if (name.isEmpty) name = '附件';
  final text = _escapeMarkdownLinkText(name);
  if (_inlineImageMimeTypes.contains(item.mimeType.toLowerCase())) {
    return '![$text]($url)';
  }
  return '[$text]($url)';
}

String _escapeMarkdownLinkText(String text) {
  return text.replaceAll('[', r'\[').replaceAll(']', r'\]');
}

/// How a detected `.cast` terminal recording file should be inserted.
enum CastInsertMode {
  /// Insert as a `::: asciinema-player` block.
  asciinemaBlock,

  /// Open in `asciicast_editor` (NLE) first, then upload and insert as a block.
  editInNleThenBlock,

  /// Insert as a regular Markdown file download link `[name](url)`.
  normalLink,
}

/// Returns `true` when [nameOrUrl] has a `.cast` file extension.
bool isAsciicastFileName(String? nameOrUrl) {
  if (nameOrUrl == null || nameOrUrl.trim().isEmpty) return false;
  var clean = nameOrUrl.trim();
  final hashIdx = clean.indexOf('#');
  if (hashIdx >= 0) clean = clean.substring(0, hashIdx);
  final queryIdx = clean.indexOf('?');
  if (queryIdx >= 0) clean = clean.substring(0, queryIdx);
  return clean.toLowerCase().endsWith('.cast');
}

/// Builds a `::: asciinema-player` Markdown block referencing [src].
String asciinemaBlockMarkdown({
  required String src,
  String fallbackName = '',
  String? title,
  num idleTimeLimit = 2,
  num speed = 1,
  bool pauseOnMarkers = true,
  bool autoPlay = false,
  bool loop = false,
  String? markers,
}) {
  final cleanSrc = src.trim();
  if (cleanSrc.isEmpty) return '';

  var resolvedTitle = (title ?? '').trim();
  if (resolvedTitle.isEmpty) {
    resolvedTitle = fallbackName.trim();
  }
  if (resolvedTitle.isEmpty) {
    final segments = Uri.tryParse(cleanSrc)?.pathSegments;
    if (segments != null && segments.isNotEmpty) {
      resolvedTitle = segments.last;
    }
  }
  if (resolvedTitle.isEmpty) {
    resolvedTitle = 'demo.cast';
  }
  final safeAttrTitle = resolvedTitle.replaceAll('"', r'\"');
  final safeLinkTitle = _escapeMarkdownLinkText(resolvedTitle);

  final attrs = <String>[
    'src="$cleanSrc"',
    'title="$safeAttrTitle"',
    'idleTimeLimit=$idleTimeLimit',
    'pauseOnMarkers=$pauseOnMarkers',
    if (speed != 1) 'speed=$speed',
    if (autoPlay) 'autoPlay=true',
    if (loop) 'loop=true',
    if (markers != null && markers.trim().isNotEmpty)
      'markers="${markers.trim().replaceAll('"', r'\"')}"',
  ];

  return '\n::: asciinema-player {${attrs.join(', ')}}\n[$safeLinkTitle]($cleanSrc)\n::: /asciinema-player\n';
}

/// How a detected 3D model file (`.glb`/`.gltf`/`.obj`/`.stl`) should be inserted.
enum Model3dInsertMode {
  /// Insert as a `::: model-3d` interactive 3D viewer block.
  model3dBlock,

  /// Insert as a regular Markdown file download link `[name](url)`.
  normalLink,
}

const Set<String> _supported3dModelExtensions = {
  'glb',
  'gltf',
  'obj',
  'stl',
  '3mf',
};

/// Returns `true` when [nameOrUrl] has a supported 3D model extension.
bool is3dModelFileName(String? nameOrUrl) {
  if (nameOrUrl == null || nameOrUrl.trim().isEmpty) return false;
  var clean = nameOrUrl.trim();
  final hashIdx = clean.indexOf('#');
  if (hashIdx >= 0) clean = clean.substring(0, hashIdx);
  final queryIdx = clean.indexOf('?');
  if (queryIdx >= 0) clean = clean.substring(0, queryIdx);
  final dotIdx = clean.lastIndexOf('.');
  if (dotIdx < 0 || dotIdx == clean.length - 1) return false;
  return _supported3dModelExtensions.contains(
    clean.substring(dotIdx + 1).toLowerCase(),
  );
}

/// Resolves a standard MIME type for a 3D model filename.
String model3dMimeType(String fileName) {
  final lower = fileName.trim().toLowerCase();
  if (lower.endsWith('.glb')) return 'model/gltf-binary';
  if (lower.endsWith('.gltf')) return 'model/gltf+json';
  if (lower.endsWith('.obj')) return 'model/obj';
  if (lower.endsWith('.stl')) return 'model/stl';
  if (lower.endsWith('.3mf')) return 'model/3mf';
  return 'application/octet-stream';
}

/// Builds a `::: model-3d` Markdown block referencing [src].
String model3dBlockMarkdown({
  required String src,
  String fallbackName = '',
  String? title,
  String? poster,
  int height = 440,
  bool autoRotate = true,
  bool cameraControls = true,
  bool wireframe = false,
  String background = 'auto',
}) {
  final cleanSrc = src.trim();
  if (cleanSrc.isEmpty) return '';

  var resolvedTitle = (title ?? '').trim();
  if (resolvedTitle.isEmpty) {
    resolvedTitle = fallbackName.trim();
  }
  if (resolvedTitle.isEmpty) {
    final segments = Uri.tryParse(cleanSrc)?.pathSegments;
    if (segments != null && segments.isNotEmpty) {
      resolvedTitle = segments.last;
    }
  }
  if (resolvedTitle.isEmpty) {
    resolvedTitle = 'model.glb';
  }
  final safeAttrTitle = resolvedTitle.replaceAll('"', r'\"');
  final safeLinkTitle = _escapeMarkdownLinkText(resolvedTitle);
  final clampedHeight = height.clamp(220, 900);
  final cleanPoster = (poster ?? '').trim();
  final cleanBg = background.trim().isEmpty ? 'auto' : background.trim();

  final attrs = <String>[
    'src="$cleanSrc"',
    'title="$safeAttrTitle"',
    if (cleanPoster.isNotEmpty)
      'poster="${cleanPoster.replaceAll('"', r'\"')}"',
    if (clampedHeight != 440) 'height=$clampedHeight',
    'autoRotate=$autoRotate',
    if (!cameraControls) 'cameraControls=false',
    if (wireframe) 'wireframe=true',
    if (cleanBg.toLowerCase() != 'auto')
      'background="${cleanBg.replaceAll('"', r'\"')}"',
  ];

  return '\n::: model-3d {${attrs.join(', ')}}\n[$safeLinkTitle]($cleanSrc)\n::: /model-3d\n';
}

/// Pure document analysis deliberately kept outside the widget state.  `compute`
/// can run it in a helper isolate on native targets, while the debounce at the
/// call site still prevents a burst of keystrokes from repeatedly parsing the
/// whole document on web.
Map<String, Object?> analyzeMarkdownOutline(String text) {
  final lines = text.split('\n');
  final outline = <String>[];
  final stats = <String, int>{};
  final blocks = <Map<String, Object?>>[];
  final blockPattern = RegExp(r'^:::\s+([a-zA-Z0-9_-]+)(?:\s+\{([^}]+)\})?');
  final attributePattern = RegExp(
    r'([a-zA-Z0-9_-]+)\s*=\s*(?:"([^"]*)"|([^,\s]+))',
  );

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.startsWith('#')) {
      outline.add(line);
      continue;
    }
    if (!trimmed.startsWith('::: ') || trimmed.startsWith('::: /')) {
      continue;
    }
    final match = blockPattern.firstMatch(trimmed);
    if (match == null) continue;

    final level = match.group(1) ?? 'quick';
    // Article references, asciinema players and 3D model viewers are content, not selectable reading levels.
    if (level == 'article' ||
        level == 'asciinema-player' ||
        level == 'asciinema' ||
        level == 'model-3d' ||
        level == '3d-model' ||
        level == 'model3d' ||
        level == '3d') {
      continue;
    }
    String? group;
    String? title;
    var exclude = <String>[];
    final attributes = match.group(2);
    if (attributes != null && attributes.isNotEmpty) {
      for (final attribute in attributePattern.allMatches(attributes)) {
        final key = attribute.group(1)?.toLowerCase();
        final value = attribute.group(2) ?? attribute.group(3) ?? '';
        if (key == 'group') group = value;
        if (key == 'title') title = value;
        if (key == 'exclude') {
          exclude = value.split(',').map((item) => item.trim()).toList();
        }
      }
    }

    var closed = false;
    for (var cursor = i + 1; cursor < lines.length; cursor++) {
      if (lines[cursor].trim() == '::: /$level') {
        closed = true;
        break;
      }
    }
    if (!closed) {
      stats['错误块 (Error)'] = (stats['错误块 (Error)'] ?? 0) + 1;
      continue;
    }
    stats[level] = (stats[level] ?? 0) + 1;
    blocks.add(<String, Object?>{
      'lineIndex': i,
      'level': level,
      'group': group,
      'title': title,
      'exclude': exclude,
      'rawLine': line,
    });
  }
  return <String, Object?>{
    'outline': outline,
    'stats': stats,
    'blocks': blocks,
  };
}

class PendingAnchorReplacement {
  const PendingAnchorReplacement({
    required this.anchor,
    this.fallbackAnchor,
    required this.replacement,
  });

  final String anchor;
  final String? fallbackAnchor;
  final String replacement;
}

class EditorAnchorReplacementQueue {
  EditorAnchorReplacementQueue({
    required TextEditingController controller,
    required bool Function() isFocused,
    this.onChanged,
    this.idleDelay = const Duration(milliseconds: 450),
    DateTime Function()? now,
  }) : _controller = controller,
       _isFocused = isFocused,
       _now = now ?? DateTime.now,
       _lastObservedValue = controller.value;

  TextEditingController _controller;
  final bool Function() _isFocused;
  final VoidCallback? onChanged;
  final Duration idleDelay;
  final DateTime Function() _now;

  final List<PendingAnchorReplacement> _pending = [];
  Timer? _flushTimer;
  DateTime? _lastTypingActivityAt;
  int _typingGeneration = 0;
  bool _isApplying = false;
  bool _disposed = false;
  TextEditingValue _lastObservedValue;

  bool get hasPending => _pending.isNotEmpty;
  bool get isApplying => _isApplying;

  static bool isImeComposing(TextEditingValue value) =>
      value.composing.isValid && !value.composing.isCollapsed;

  static TextEditingValue applyReplacementsToValue(
    TextEditingValue initialValue,
    Iterable<PendingAnchorReplacement> replacements, {
    void Function()? onMatched,
  }) {
    var text = initialValue.text;
    var selection = initialValue.selection;
    var composing = initialValue.composing;
    var matched = false;

    for (final entry in replacements) {
      var index = text.indexOf(entry.anchor);
      var anchorLength = entry.anchor.length;
      if (index < 0 &&
          entry.fallbackAnchor != null &&
          entry.fallbackAnchor!.isNotEmpty) {
        index = text.indexOf(entry.fallbackAnchor!);
        anchorLength = entry.fallbackAnchor!.length;
      }
      if (index < 0) continue;

      matched = true;
      final end = index + anchorLength;
      final replacement = entry.replacement;
      text = text.replaceRange(index, end, replacement);
      final delta = replacement.length - anchorLength;

      int mapOffset(int offset) {
        if (offset <= index) return offset;
        if (offset >= end) return offset + delta;
        return index + replacement.length;
      }

      if (selection.isValid) {
        selection = TextSelection(
          baseOffset: mapOffset(selection.baseOffset).clamp(0, text.length),
          extentOffset: mapOffset(selection.extentOffset).clamp(0, text.length),
          affinity: selection.affinity,
          isDirectional: selection.isDirectional,
        );
      } else {
        selection = TextSelection.collapsed(offset: index + replacement.length);
      }

      if (composing.isValid && !composing.isCollapsed) {
        final overlaps = composing.start < end && composing.end > index;
        if (overlaps) {
          composing = TextRange.empty;
        } else {
          final nextStart = mapOffset(composing.start).clamp(0, text.length);
          final nextEnd = mapOffset(
            composing.end,
          ).clamp(nextStart, text.length);
          composing = nextStart == nextEnd
              ? TextRange.empty
              : TextRange(start: nextStart, end: nextEnd);
        }
      } else {
        composing = TextRange.empty;
      }
    }

    if (!matched) return initialValue;
    onMatched?.call();
    return TextEditingValue(
      text: text,
      selection: selection,
      composing: composing,
    );
  }

  bool isWithinTypingCooldown() {
    final last = _lastTypingActivityAt;
    if (last == null) return false;
    return _now().difference(last) < idleDelay;
  }

  bool canApplyImmediately({required bool deferWhileTyping}) {
    if (isImeComposing(_controller.value)) return false;
    if (deferWhileTyping && _isFocused() && isWithinTypingCooldown()) {
      return false;
    }
    return true;
  }

  bool enqueueOrApply(
    PendingAnchorReplacement entry, {
    bool deferWhileTyping = true,
  }) {
    if (_disposed) return false;
    if (_pending.isEmpty &&
        canApplyImmediately(deferWhileTyping: deferWhileTyping)) {
      return _applyBatch([entry]);
    }
    final projectedText = resolveText(_controller.value.text);
    final hasPrimary = projectedText.contains(entry.anchor);
    final hasFallback =
        entry.fallbackAnchor != null &&
        entry.fallbackAnchor!.isNotEmpty &&
        projectedText.contains(entry.fallbackAnchor!);
    if (!hasPrimary && !hasFallback) {
      return false;
    }
    _pending.add(entry);
    _scheduleFlushIfReady();
    return true;
  }

  void noteTypingActivity() {
    if (_disposed) return;
    _typingGeneration++;
    _lastTypingActivityAt = _now();
    if (_pending.isNotEmpty) {
      _scheduleFlushIfReady();
    }
  }

  void onControllerValueChanged() {
    if (_disposed) return;
    final current = _controller.value;
    if (_isApplying) {
      _lastObservedValue = current;
      return;
    }
    if (current.text != _lastObservedValue.text ||
        current.composing != _lastObservedValue.composing) {
      _lastObservedValue = current;
      _typingGeneration++;
      _lastTypingActivityAt = _now();
      if (_pending.isNotEmpty) {
        _scheduleFlushIfReady();
      }
      return;
    }
    _lastObservedValue = current;
  }

  void onFocusChanged() {
    if (_disposed) return;
    if (!_isFocused() && _pending.isNotEmpty) {
      _scheduleFlushIfReady();
    }
  }

  void runProgrammaticEdit(VoidCallback action) {
    _isApplying = true;
    try {
      action();
    } finally {
      _isApplying = false;
      if (!_disposed) {
        _lastObservedValue = _controller.value;
      }
    }
  }

  void _scheduleFlushIfReady() {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (_disposed || _pending.isEmpty) return;
    if (isImeComposing(_controller.value)) return;
    if (!_isFocused()) {
      scheduleMicrotask(() {
        if (_disposed || _pending.isEmpty || _isFocused()) return;
        flush(force: false);
      });
      return;
    }
    final last = _lastTypingActivityAt;
    final Duration remaining;
    if (last == null) {
      remaining = idleDelay;
    } else {
      final elapsed = _now().difference(last);
      final diff = idleDelay - elapsed;
      remaining = diff.isNegative ? Duration.zero : diff;
    }
    final expectedGeneration = _typingGeneration;
    _flushTimer = Timer(remaining, () {
      _flushTimer = null;
      if (_disposed || _pending.isEmpty) return;
      if (isImeComposing(_controller.value)) return;
      if (_isFocused() && _typingGeneration != expectedGeneration) {
        _scheduleFlushIfReady();
        return;
      }
      flush(force: false);
    });
  }

  bool flush({bool force = false}) {
    if (_disposed || _pending.isEmpty) return false;
    if (!force && isImeComposing(_controller.value)) return false;
    _flushTimer?.cancel();
    _flushTimer = null;
    final batch = List<PendingAnchorReplacement>.from(_pending);
    _pending.clear();
    return _applyBatch(batch);
  }

  bool _applyBatch(List<PendingAnchorReplacement> batch) {
    var matched = false;
    final currentValue = _controller.value;
    final nextValue = applyReplacementsToValue(
      currentValue,
      batch,
      onMatched: () => matched = true,
    );
    if (matched && nextValue != currentValue) {
      runProgrammaticEdit(() {
        _controller.value = nextValue;
      });
      onChanged?.call();
    }
    return matched;
  }

  String resolveText(String sourceText) {
    var text = sourceText;
    for (final entry in _pending) {
      var index = text.indexOf(entry.anchor);
      var anchorLength = entry.anchor.length;
      if (index < 0 &&
          entry.fallbackAnchor != null &&
          entry.fallbackAnchor!.isNotEmpty) {
        index = text.indexOf(entry.fallbackAnchor!);
        anchorLength = entry.fallbackAnchor!.length;
      }
      if (index < 0) continue;
      text = text.replaceRange(index, index + anchorLength, entry.replacement);
    }
    return text;
  }

  void updateController(TextEditingController nextController) {
    _flushTimer?.cancel();
    _flushTimer = null;
    _pending.clear();
    _controller = nextController;
    _lastObservedValue = nextController.value;
    _lastTypingActivityAt = null;
  }

  void dispose() {
    _disposed = true;
    _flushTimer?.cancel();
    _flushTimer = null;
    _pending.clear();
  }
}

class MarkdownSyntaxController extends TextEditingController {
  MarkdownSyntaxController({super.text});

  bool Function()? _hasPendingReplacementsDelegate;
  bool Function({bool force})? _flushPendingReplacementsDelegate;
  String Function()? _resolveTextWithPendingReplacementsDelegate;

  bool get hasPendingReplacements =>
      _hasPendingReplacementsDelegate?.call() ?? false;

  bool flushPendingReplacements({bool force = true}) =>
      _flushPendingReplacementsDelegate?.call(force: force) ?? false;

  String resolveTextWithPendingReplacements() =>
      _resolveTextWithPendingReplacementsDelegate?.call() ?? text;

  void _attachPendingReplacementDelegate({
    required bool Function() hasPending,
    required bool Function({bool force}) flush,
    required String Function() resolveText,
  }) {
    _hasPendingReplacementsDelegate = hasPending;
    _flushPendingReplacementsDelegate = flush;
    _resolveTextWithPendingReplacementsDelegate = resolveText;
  }

  void _detachPendingReplacementDelegate({
    required bool Function({bool force}) flush,
  }) {
    if (_flushPendingReplacementsDelegate == flush) {
      _hasPendingReplacementsDelegate = null;
      _flushPendingReplacementsDelegate = null;
      _resolveTextWithPendingReplacementsDelegate = null;
    }
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final linkColor = isDark
        ? const Color(0xFF60A5FA)
        : const Color(0xFF1D4ED8);
    final underlineColor = isDark
        ? const Color(0xFF93C5FD)
        : const Color(0xFF3B82F6);
    final templateColor = isDark
        ? const Color(0xFF2DD4BF)
        : const Color(0xFF0F766E);
    final matches = <_SyntaxHighlightMatch>[
      for (final m in _imageRegExp.allMatches(text))
        _SyntaxHighlightMatch(m.start, m.end, m.group(0)!, false),
      for (final m in _textTemplateRegExp.allMatches(text))
        _SyntaxHighlightMatch(m.start, m.end, m.group(0)!, true),
    ]..sort((a, b) => a.start.compareTo(b.start));

    final hasComposing =
        withComposing &&
        value.isComposingRangeValid &&
        !value.composing.isCollapsed;
    final composingStart = hasComposing ? value.composing.start : -1;
    final composingEnd = hasComposing ? value.composing.end : -1;

    final List<InlineSpan> spans = [];

    void addSegment(int start, int end, TextStyle? segmentStyle) {
      if (start >= end) return;
      if (!hasComposing || end <= composingStart || start >= composingEnd) {
        spans.add(
          TextSpan(text: text.substring(start, end), style: segmentStyle),
        );
        return;
      }
      final overlapStart = max(start, composingStart);
      final overlapEnd = min(end, composingEnd);
      if (overlapStart > start) {
        spans.add(
          TextSpan(
            text: text.substring(start, overlapStart),
            style: segmentStyle,
          ),
        );
      }
      spans.add(
        TextSpan(
          text: text.substring(overlapStart, overlapEnd),
          style:
              segmentStyle?.merge(
                const TextStyle(decoration: TextDecoration.underline),
              ) ??
              const TextStyle(decoration: TextDecoration.underline),
        ),
      );
      if (overlapEnd < end) {
        spans.add(
          TextSpan(text: text.substring(overlapEnd, end), style: segmentStyle),
        );
      }
    }

    int lastMatchEnd = 0;

    for (final match in matches) {
      if (match.start < lastMatchEnd) continue;
      if (match.start > lastMatchEnd) {
        addSegment(lastMatchEnd, match.start, style);
      }

      // Style only — no recognizer attached here
      final matchStyle = match.isTemplate
          ? style?.copyWith(
              color: templateColor,
              fontWeight: FontWeight.w600,
              backgroundColor: templateColor.withValues(
                alpha: isDark ? 0.16 : 0.10,
              ),
            )
          : style?.copyWith(
              color: linkColor,
              decoration: TextDecoration.underline,
              decorationColor: underlineColor,
            );
      addSegment(match.start, match.end, matchStyle);

      lastMatchEnd = match.end;
    }

    if (lastMatchEnd < text.length) {
      addSegment(lastMatchEnd, text.length, style);
    }

    return TextSpan(style: style, children: spans);
  }
}

class _SyntaxHighlightMatch {
  const _SyntaxHighlightMatch(this.start, this.end, this.text, this.isTemplate);

  final int start;
  final int end;
  final String text;
  final bool isTemplate;
}

class MarkdownPlusEditor extends StatefulWidget {
  const MarkdownPlusEditor({
    super.key,
    required this.controller,
    required this.api,
    this.isBlockMode = false,
    this.allowTemplateActions = true,
    this.onChanged,
    this.scrollController,
  });

  final TextEditingController controller;
  final AdminApiClient api;
  final bool isBlockMode;
  final bool allowTemplateActions;
  final VoidCallback? onChanged;
  final ScrollController? scrollController;

  @override
  State<MarkdownPlusEditor> createState() => _MarkdownPlusEditorState();
}

class _MarkdownPlusEditorState extends State<MarkdownPlusEditor>
    implements TextSelectionGestureDetectorBuilderDelegate {
  bool isPreviewVisible = true;
  bool isFullScreen = false;
  bool isOutlineVisible = false;
  int _mobileEditorMode = 0;
  final FocusNode _focusNode = FocusNode();
  final GlobalKey<EditableTextState> _editableTextKey =
      GlobalKey<EditableTextState>();
  late final TextSelectionGestureDetectorBuilder
  _selectionGestureDetectorBuilder;
  late final EditorAnchorReplacementQueue _anchorReplacer;
  ScrollController? _internalScrollController;
  final ScrollController _previewScrollController = SmoothScrollController();
  final GlobalKey _previewListKey = GlobalKey();
  dynamic _pasteSubscription;
  int _pasteMarkerSequence = 0;

  ScrollController get _editorScrollController =>
      widget.scrollController ?? _internalScrollController!;

  List<String> _outline = [];
  Map<String, int> _blockStats = {};
  List<_BlockOutlineInfo> _customBlocks = [];
  List<MarkdownBlock> _previewBlocks = [];
  int _lastSyncedLine = -1;
  int _cursorLine = 1;
  int _activeHighlightIndex = -1;
  Timer? _highlightTimer;
  Timer? _editorScrollSyncTimer;
  Timer? _cursorLineRefreshTimer;
  Timer? _documentAnalysisTimer;
  int _documentAnalysisGeneration = 0;
  String _lastText = '';
  bool _isPointerDown = false;
  bool _fileDragActive = false;

  @override
  void initState() {
    super.initState();
    _focusNode.onKeyEvent = _handleEditorKeyEvent;
    _selectionGestureDetectorBuilder = TextSelectionGestureDetectorBuilder(
      delegate: this,
    );
    if (widget.scrollController == null) {
      _internalScrollController = SmoothScrollController();
    }
    _lastText = widget.controller.text;
    final selection = widget.controller.selection;
    if (selection.isValid) {
      _cursorLine = _lineForOffset(_lastText, selection.baseOffset);
    }
    _previewBlocks = _splitMarkdownBlocks(_lastText);
    _editorScrollController.addListener(_onEditorScroll);
    _anchorReplacer = EditorAnchorReplacementQueue(
      controller: widget.controller,
      isFocused: () => _focusNode.hasFocus,
      onChanged: () => widget.onChanged?.call(),
    );
    widget.controller.addListener(_anchorReplacer.onControllerValueChanged);
    _focusNode.addListener(_anchorReplacer.onFocusChanged);
    _attachAnchorDelegate(widget.controller);
    widget.controller.addListener(_scheduleDocumentAnalysis);
    widget.controller.addListener(_onSelectionChanged);
    _scheduleDocumentAnalysis(immediate: true);
    if (kIsWeb) {
      web_helper.disableBrowserContextMenu();
      _pasteSubscription = web_helper.listenToNativePaste((
        bytes,
        fileName,
        mimeType,
      ) {
        unawaited(_uploadPastedFile(bytes, fileName, mimeType));
      });
    }
  }

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableTextKey;

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => true;

  Future<void> _handleMarkdownLinkTap(String rawUrl) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    AdminLinkItem? link;
    List<LinkReferenceItem> references = [];
    try {
      link = await widget.api.findArticleLink(rawUrl);
      if (link != null) {
        references = await widget.api.listLinkReferences(link.id);
      }
    } catch (_) {
      link = null;
      references = [];
    }

    if (!mounted) return;
    Navigator.pop(context);

    await _showMarkdownLinkDialog(rawUrl, link, references);
  }

  Future<void> _showMarkdownLinkDialog(
    String rawUrl,
    AdminLinkItem? link,
    List<LinkReferenceItem> references,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) {
        final title = link?.name ?? '未登记文章外链';
        final description =
            link?.description ?? '保存文章后，系统会自动把这个 Markdown 链接登记到“文章外链”。';
        final hasNoReference = link != null && link.referencedPostCount == 0;
        return AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.link_outlined, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title)),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText(rawUrl),
                const SizedBox(height: 12),
                Text(description),
                if (link != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(label: Text('ID: ${link.id}')),
                      Chip(label: Text(link.status == 1 ? '启用' : '停用')),
                      const Chip(label: Text('文章外链')),
                      Chip(label: Text('引用文章 ${link.referencedPostCount}')),
                      Chip(label: Text('总引用 ${link.referenceCount}')),
                    ],
                  ),
                  if (hasNoReference) ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (context) {
                        final isDark =
                            Theme.of(context).brightness == Brightness.dark;
                        return Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(
                                    0xFF78350F,
                                  ).withValues(alpha: 0.35)
                                : Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark
                                  ? Colors.orange.shade800.withValues(
                                      alpha: 0.5,
                                    )
                                  : Colors.orange.shade200,
                            ),
                          ),
                          child: Text(
                            '当前没有文章引用这个链接，可以删除。',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.orange.shade200
                                  : Colors.orange.shade900,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  if (references.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text(
                      '引用文章',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 160,
                      child: ListView.separated(
                        itemCount: references.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final reference = references[index];
                          final postTitle = reference.postTitle.isEmpty
                              ? reference.postSlug
                              : reference.postTitle;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(postTitle),
                            subtitle: Text(
                              reference.anchorText ?? reference.normalizedUrl,
                            ),
                            trailing: Text('x${reference.referenceCount}'),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
          actions: [
            if (link != null && link.referencedPostCount == 0)
              TextButton(
                onPressed: () async {
                  final shouldDelete = await showDialog<bool>(
                    context: context,
                    builder: (confirmContext) {
                      return AlertDialog(
                        title: const Text('删除文章外链'),
                        content: const Text('这个链接当前没有文章引用，确定删除吗？'),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(confirmContext, false),
                            child: const Text('取消'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pop(confirmContext, true),
                            child: const Text('删除'),
                          ),
                        ],
                      );
                    },
                  );
                  if (shouldDelete != true) {
                    return;
                  }

                  await widget.api.deleteLink(link.id);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  AdminFeedback.showSnackBar(
                    context,
                    const SnackBar(content: Text('已删除无引用文章外链')),
                  );
                },
                child: Text(
                  '删除',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (link != null)
              TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _editMarkdownLink(link);
                },
                child: const Text('编辑'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editMarkdownLink(AdminLinkItem link) async {
    final nameController = TextEditingController(text: link.name);
    final urlController = TextEditingController(text: link.url);
    final descriptionController = TextEditingController(
      text: link.description ?? '',
    );
    final iconController = TextEditingController(text: link.icon ?? '');
    bool enabled = link.status == 1;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('编辑文章外链'),
              content: SizedBox(
                width: 560,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: '名称',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: urlController,
                      decoration: const InputDecoration(
                        labelText: 'URL',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: '描述',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: iconController,
                      decoration: const InputDecoration(
                        labelText: '图标 URL',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: enabled,
                      title: const Text('启用'),
                      onChanged: (value) {
                        setDialogState(() => enabled = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) {
      return;
    }

    final request = LinkCreateRequest(
      name: nameController.text.trim(),
      url: urlController.text.trim(),
      description: descriptionController.text.trim().isEmpty
          ? null
          : descriptionController.text.trim(),
      icon: iconController.text.trim().isEmpty
          ? null
          : iconController.text.trim(),
      image: link.image,
      sortOrder: link.sortOrder,
      status: enabled ? 1 : 0,
      target: link.target,
      redirectType: link.redirectType,
      showUrl: link.showUrl,
      email: link.email,
      note: link.note,
      seoTitle: link.seoTitle,
      seoKeywords: link.seoKeywords,
      seoDescription: link.seoDescription,
      type: link.type ?? 3,
    );

    await widget.api.updateLink(link.id, request);
    if (!mounted) return;
    AdminFeedback.showSnackBar(
      context,
      const SnackBar(content: Text('文章外链已更新')),
    );
  }

  Future<void> _handleImageTap(String rawUrl) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    // 获取规范化前的 URL 供 API 查找
    // 后端会处理解码和路径匹配
    MediaItem? foundItem;
    try {
      foundItem = await widget.api.findMedia(rawUrl);
    } catch (_) {
      // API 报错通常说明库中没有该文件（例如外部链接）
    }

    if (!mounted) return;
    Navigator.pop(context); // 关闭加载框

    if (foundItem != null) {
      MediaDetailDialog.show(context, item: foundItem, api: widget.api);
    } else {
      // 降级逻辑：处理外部链接或未收录的媒体
      final url = widget.api.normalizeUrl(rawUrl);
      final fileName = url.split('/').last.split('?').first;
      final mimeType = lookupMimeType(fileName) ?? 'image/jpeg';
      final fallbackItem = MediaItem(
        id: 0,
        storageKey: '',
        url: url,
        requiresManualOriginal: false,
        fileName: fileName,
        mimeType: mimeType,
        size: 0,
        mediaType: 0,
        createdAt: DateTime.now(),
        referenced: false,
        references: [],
      );
      MediaDetailDialog.show(context, item: fallbackItem, api: widget.api);
    }
  }

  Future<CastInsertMode?> _promptCastInsertMode(String fileName) {
    return showDialog<CastInsertMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.terminal, color: Colors.cyan, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('检测到 .cast 录屏文件：$fileName')),
          ],
        ),
        content: const SizedBox(
          width: 460,
          child: Text(
            '检测到插入了 Asciinema (.cast) 格式的终端录屏文件。\n是否将其作为交互式 Asciinema 播放器块插入？',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, CastInsertMode.normalLink),
            child: const Text('作为普通链接插入'),
          ),
          FilledButton.tonalIcon(
            onPressed: () =>
                Navigator.pop(ctx, CastInsertMode.editInNleThenBlock),
            icon: const Icon(Icons.video_settings_outlined, size: 16),
            label: const Text('剪辑后作为 Asciinema 插入'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, CastInsertMode.asciinemaBlock),
            icon: const Icon(Icons.terminal, size: 16),
            label: const Text('作为 Asciinema 块插入'),
          ),
        ],
      ),
    );
  }

  Future<Model3dInsertMode?> _promptModel3dInsertMode(String fileName) {
    return showDialog<Model3dInsertMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.view_in_ar, color: Colors.indigoAccent, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('检测到 3D 模型文件：$fileName')),
          ],
        ),
        content: const Text(
          '检测到插入了 3D 模型文件（GLB / GLTF / OBJ / STL / 3MF）。\n是否将其作为交互式 3D 模型块插入文章？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, Model3dInsertMode.normalLink),
            child: const Text('作为普通链接插入'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, Model3dInsertMode.model3dBlock),
            icon: const Icon(Icons.view_in_ar, size: 16),
            label: const Text('作为 3D 模型块插入'),
          ),
        ],
      ),
    );
  }

  Future<void> _uploadPastedFile(
    Uint8List bytes,
    String fileName,
    String mimeType, {
    String? marker,
    CastInsertMode? forcedCastMode,
    Model3dInsertMode? forcedModel3dMode,
  }) async {
    if (!mounted) return;

    var uploadBytes = bytes;
    var uploadName = fileName;
    var resolvedMimeType = mimeType;
    num? editedIdleTimeLimit;
    var insertAsAsciinema = false;
    var insertAsModel3d = false;

    if (isAsciicastFileName(uploadName)) {
      final mode = forcedCastMode ?? await _promptCastInsertMode(uploadName);
      if (!mounted) return;
      if (mode == null) {
        if (marker != null) {
          _replacePasteAnchor(marker, '', deferWhileTyping: false);
        }
        return;
      }
      if (mode == CastInsertMode.editInNleThenBlock) {
        final rawText = utf8.decode(uploadBytes, allowMalformed: true);
        final edited = await AsciicastEditorDialog.show(
          context,
          initialCastContent: rawText,
          initialFileName: uploadName,
          exportButtonLabel: '上传并作为 Asciinema 块插入',
        );
        if (!mounted || edited == null) {
          if (marker != null) {
            _replacePasteAnchor(marker, '', deferWhileTyping: false);
          }
          return;
        }
        uploadBytes = Uint8List.fromList(utf8.encode(edited.castContent));
        uploadName = edited.fileName;
        editedIdleTimeLimit = edited.header.idleTimeLimit ?? 2;
        insertAsAsciinema = true;
      } else if (mode == CastInsertMode.asciinemaBlock) {
        insertAsAsciinema = true;
      }
    } else if (is3dModelFileName(uploadName)) {
      final mode =
          forcedModel3dMode ?? await _promptModel3dInsertMode(uploadName);
      if (!mounted) return;
      if (mode == null) {
        if (marker != null) {
          _replacePasteAnchor(marker, '', deferWhileTyping: false);
        }
        return;
      }
      if (mode == Model3dInsertMode.model3dBlock) {
        insertAsModel3d = true;
      }
      if (resolvedMimeType.trim().isEmpty ||
          resolvedMimeType == 'application/octet-stream') {
        resolvedMimeType = model3dMimeType(uploadName);
      }
    }

    final isImage = resolvedMimeType.toLowerCase().startsWith('image/');
    final placeholder = isImage
        ? '（图片上传处理中：$uploadName）'
        : '（文件上传处理中：$uploadName）';
    final pasteMarker = marker ?? _newPasteMarker();
    final uploadToken = '$pasteMarker$placeholder';
    final uploadAnchor = '$uploadToken\n';
    if (marker == null) {
      _replaceCurrentSelection(uploadAnchor);
    } else if (!_replacePasteAnchor(
      marker,
      uploadAnchor,
      deferWhileTyping: false,
    )) {
      return;
    }

    try {
      final notifications = AdminNotificationScope.of(context);
      await notifications.uploadMediaWithNotification(
        api: widget.api,
        fileName: uploadName,
        bytes: uploadBytes,
        mimeType: resolvedMimeType,
        onMediaCompleted: (item) {
          if (!mounted) return;
          final reference = insertAsAsciinema
              ? asciinemaBlockMarkdown(
                  src: markdownMediaUrl(item, preferWebp: false),
                  fallbackName: uploadName,
                  idleTimeLimit: editedIdleTimeLimit ?? 2,
                )
              : insertAsModel3d
              ? model3dBlockMarkdown(
                  src: markdownMediaUrl(item, preferWebp: false),
                  fallbackName: uploadName,
                )
              : _markdownReferenceForMedia(item, fallbackName: uploadName);
          if (item.processingStatus == 'COMPLETED' && reference.isNotEmpty) {
            if (reference.endsWith('\n')) {
              _replacePasteAnchor(
                uploadAnchor,
                reference,
                fallbackAnchor: uploadToken,
              );
            } else {
              _replacePasteAnchor(uploadToken, reference);
            }
          } else {
            _replacePasteAnchor(uploadAnchor, '', fallbackAnchor: uploadToken);
          }
        },
      );
    } catch (e) {
      if (mounted) {
        _replacePasteAnchor(uploadAnchor, '', fallbackAnchor: uploadToken);
      }
    }
  }

  String _markdownReferenceForMedia(
    MediaItem item, {
    required String fallbackName,
  }) {
    return markdownMediaReference(item, fallbackName: fallbackName);
  }

  static final Set<LogicalKeyboardKey> _nonTypingKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.numLock,
    LogicalKeyboardKey.scrollLock,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.escape,
    LogicalKeyboardKey.printScreen,
    LogicalKeyboardKey.insert,
    LogicalKeyboardKey.fn,
    LogicalKeyboardKey.superKey,
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  };

  static bool _isTypingKeyEvent(KeyEvent event, HardwareKeyboard keyboard) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return false;
    }
    return !_nonTypingKeys.contains(event.logicalKey);
  }

  void _attachAnchorDelegate(TextEditingController controller) {
    if (controller is MarkdownSyntaxController) {
      controller._attachPendingReplacementDelegate(
        hasPending: () => _anchorReplacer.hasPending,
        flush: _anchorReplacer.flush,
        resolveText: () => _anchorReplacer.resolveText(controller.text),
      );
    }
  }

  void _detachAnchorDelegate(TextEditingController controller) {
    if (controller is MarkdownSyntaxController) {
      controller._detachPendingReplacementDelegate(
        flush: _anchorReplacer.flush,
      );
    }
  }

  KeyEventResult _handleEditorKeyEvent(FocusNode node, KeyEvent event) {
    if (!_focusNode.hasFocus) {
      return KeyEventResult.ignored;
    }

    final keyboard = HardwareKeyboard.instance;
    if (_isTypingKeyEvent(event, keyboard)) {
      _anchorReplacer.noteTypingActivity();
    }

    if (kIsWeb || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    final isPasteShortcut =
        event.logicalKey == LogicalKeyboardKey.keyV &&
        (keyboard.isControlPressed || keyboard.isMetaPressed);
    if (!isPasteShortcut) return KeyEventResult.ignored;

    unawaited(_pasteFromNativeClipboard());
    return KeyEventResult.handled;
  }

  Future<void> _pasteFromNativeClipboard() async {
    if (kIsWeb) return;

    final currentValue = widget.controller.value;
    final selection = currentValue.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, currentValue.text.length)
        : currentValue.text.length;
    final end = selection.isValid
        ? selection.end.clamp(start, currentValue.text.length)
        : start;
    final selectedText = currentValue.text.substring(start, end);
    final marker = _newPasteMarker();
    _replaceCurrentSelection(marker);

    ClipboardPasteData? clipboardData;
    try {
      clipboardData = await readNativeClipboardData();
    } catch (_) {
      // Fall back to Flutter's built-in plain-text clipboard below.
    }
    if (!mounted) return;

    final bytes = clipboardData?.bytes;
    if (bytes != null) {
      final mimeType = clipboardData?.mimeType ?? 'application/octet-stream';
      final fileName = _clipboardFileName(clipboardData?.fileName, mimeType);
      unawaited(_uploadPastedFile(bytes, fileName, mimeType, marker: marker));
      return;
    }

    String? text = clipboardData?.text;
    if (text == null) {
      try {
        text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      } catch (_) {
        // An unavailable clipboard leaves the original selection unchanged.
      }
    }
    if (mounted) {
      _replacePasteAnchor(
        marker,
        text ?? selectedText,
        deferWhileTyping: false,
      );
    }
  }

  String _clipboardFileName(String? fileName, String mimeType) {
    final leaf = fileName?.split(RegExp(r'[/\\]')).last.trim();
    if (leaf != null && leaf.isNotEmpty) {
      // Keep Unicode names (Chinese document names are common); only strip
      // characters that would break a markdown link or the upload path.
      return leaf.replaceAll(RegExp(r'[/\\\x00-\x1F]'), '_');
    }
    final extension = extensionFromMime(mimeType);
    final suffix = (extension == null || extension.isEmpty) ? 'bin' : extension;
    return 'pasted_file_${DateTime.now().millisecondsSinceEpoch}.$suffix';
  }

  String _newPasteMarker() {
    final sequence = (++_pasteMarkerSequence).toRadixString(2);
    final invisibleId = sequence
        .split('')
        .map((bit) => bit == '0' ? '\u200B' : '\u200C')
        .join();
    return '\u2063$invisibleId\u2063';
  }

  void _replaceCurrentSelection(String replacement) {
    _anchorReplacer.runProgrammaticEdit(() {
      final value = widget.controller.value;
      final text = value.text;
      final selection = value.selection;
      final start = selection.isValid
          ? selection.start.clamp(0, text.length)
          : text.length;
      final end = selection.isValid
          ? selection.end.clamp(start, text.length)
          : start;
      final newText = text.replaceRange(start, end, replacement);
      widget.controller.value = value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(offset: start + replacement.length),
        composing: TextRange.empty,
      );
    });
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  bool _replacePasteAnchor(
    String anchor,
    String replacement, {
    String? fallbackAnchor,
    bool deferWhileTyping = true,
  }) {
    return _anchorReplacer.enqueueOrApply(
      PendingAnchorReplacement(
        anchor: anchor,
        fallbackAnchor: fallbackAnchor,
        replacement: replacement,
      ),
      deferWhileTyping: deferWhileTyping,
    );
  }

  Widget _buildEditorContextMenu(
    BuildContext context,
    EditableTextState editableTextState,
  ) {
    final items = editableTextState.contextMenuButtonItems;
    ContextMenuButtonItem? pasteItem;
    for (final item in items) {
      if (item.type == ContextMenuButtonType.paste) {
        pasteItem = item;
        break;
      }
    }
    void onPaste() {
      editableTextState.hideToolbar();
      unawaited(_pasteFromNativeClipboard());
    }

    final selection = widget.controller.selection;
    final hasSelection =
        selection.isValid &&
        !selection.isCollapsed &&
        widget.controller.text.isNotEmpty;
    final buttonItems = <ContextMenuButtonItem>[
      for (final item in items)
        if (item.type != ContextMenuButtonType.paste) item,
      pasteItem?.copyWith(onPressed: onPaste) ??
          ContextMenuButtonItem(
            type: ContextMenuButtonType.paste,
            onPressed: onPaste,
          ),
      if (widget.allowTemplateActions && hasSelection)
        ContextMenuButtonItem(
          label: '存为文本模板',
          onPressed: () {
            editableTextState.hideToolbar();
            unawaited(_saveSelectionAsTemplate());
          },
        ),
    ];
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: buttonItems,
    );
  }

  void _onSelectionChanged() {
    if (!isPreviewVisible || !mounted) return;

    final text = widget.controller.text;
    // Text edits are handled by the debounced analysis pipeline.  Cursor-only
    // events may synchronize scrolling, but must not scan a long document for
    // every character typed.
    if (text != _lastText) {
      _lastText = text;
      _scheduleCursorLineRefresh();
      return;
    }

    final selection = widget.controller.selection;
    if (!selection.isValid) return;

    final currentLine = _lineForOffset(text, selection.baseOffset);
    final lineChanged = currentLine != _cursorLine;
    _cursorLine = currentLine;
    _syncPreviewForCurrentViewport(shouldHighlight: _isPointerDown);
    if (lineChanged) _autoScrollEditor(currentLine);
  }

  int _lineForOffset(String text, int offset) {
    final end = offset.clamp(0, text.length);
    var line = 1;
    for (var index = 0; index < end; index++) {
      if (text.codeUnitAt(index) == 10) line++;
    }
    return line;
  }

  void _scheduleCursorLineRefresh() {
    _cursorLineRefreshTimer?.cancel();
    _cursorLineRefreshTimer = Timer(const Duration(milliseconds: 100), () {
      if (!mounted || !isPreviewVisible) return;
      final selection = widget.controller.selection;
      if (!selection.isValid) return;

      final currentLine = _lineForOffset(
        widget.controller.text,
        selection.baseOffset,
      );
      final lineChanged = currentLine != _cursorLine;
      _cursorLine = currentLine;
      _syncPreviewForCurrentViewport();
      if (lineChanged) _autoScrollEditor(currentLine);
    });
  }

  void _onEditorScroll() {
    if (!isPreviewVisible || !mounted) return;
    _editorScrollSyncTimer?.cancel();
    _editorScrollSyncTimer = Timer(const Duration(milliseconds: 40), () {
      if (mounted && isPreviewVisible) {
        _syncPreviewForCurrentViewport(shouldHighlight: false);
      }
    });
  }

  int _previewFollowLine() {
    if (!_editorScrollController.hasClients) return _cursorLine;

    const double lineHeight = 24.0;
    const double topPadding = 24.0;
    final position = _editorScrollController.position;
    final cursorY = topPadding + (_cursorLine - 1) * lineHeight;
    final viewportTop = position.pixels;
    final viewportBottom = viewportTop + position.viewportDimension;

    if (cursorY >= viewportTop && cursorY < viewportBottom) {
      return _cursorLine;
    }

    final virtualCursorY = viewportTop + position.viewportDimension * 0.3;
    final virtualLine =
        ((virtualCursorY - topPadding) / lineHeight).floor() + 1;
    return virtualLine
        .clamp(1, widget.controller.text.split('\n').length)
        .toInt();
  }

  void _syncPreviewForCurrentViewport({bool shouldHighlight = true}) {
    _syncPreview(line: _previewFollowLine(), shouldHighlight: shouldHighlight);
  }

  void _autoScrollEditor(int currentLine) {
    if (!_editorScrollController.hasClients) return;

    const double lineHeight = 24.0;
    const double topPadding = 24.0;
    final cursorY = topPadding + (currentLine - 1) * lineHeight;

    final offset = _editorScrollController.offset;
    final viewport = _editorScrollController.position.viewportDimension;
    final bottomBoundary = offset + viewport * 0.8; // 1/5th from bottom

    if (cursorY > bottomBoundary) {
      final targetOffset = cursorY - viewport * 0.8;
      // Use microtask to avoid fighting TextField's internal scroll
      Future.microtask(() {
        if (mounted && _editorScrollController.hasClients) {
          _editorScrollController.animateTo(
            targetOffset.clamp(
              0.0,
              _editorScrollController.position.maxScrollExtent,
            ),
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  /// Scrolls the editor so that the outline heading [headingLine] is visible,
  /// matching the fixed line metrics used elsewhere in this widget.
  void _scrollEditorToHeading(String headingLine) {
    if (!_editorScrollController.hasClients) return;
    final lines = widget.controller.text.split('\n');
    var index = lines.indexOf(headingLine);
    if (index < 0) {
      final stripped = headingLine.replaceFirst(RegExp(r'^#+\s*'), '');
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].trim().replaceFirst(RegExp(r'^#+\s*'), '') == stripped) {
          index = i;
          break;
        }
      }
    }
    if (index < 0) return;

    const double lineHeight = 24.0;
    const double topPadding = 24.0;
    final targetOffset = (topPadding + index * lineHeight).clamp(
      0.0,
      _editorScrollController.position.maxScrollExtent,
    );
    Future.microtask(() {
      if (mounted && _editorScrollController.hasClients) {
        _editorScrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  int _targetBlockIndexForLine(int line) {
    for (int i = 0; i < _previewBlocks.length; i++) {
      final block = _previewBlocks[i];
      final nextStart = (i + 1 < _previewBlocks.length)
          ? _previewBlocks[i + 1].startLine
          : 1000000;
      if (line >= block.startLine && line < nextStart) {
        return i;
      }
    }
    return -1;
  }

  bool _isBlockInPreviewViewport(int blockIndex) {
    if (!_previewScrollController.hasClients) return false;
    if (blockIndex < 0 || blockIndex >= _previewBlocks.length) return false;

    final block = _previewBlocks[blockIndex];
    final blockContext = block.key.currentContext;
    if (blockContext == null) return false;

    final blockBox = blockContext.findRenderObject() as RenderBox?;
    if (blockBox == null || !blockBox.attached) return false;

    final viewportBox =
        _previewListKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.attached) return false;

    final topLeft = blockBox.localToGlobal(Offset.zero, ancestor: viewportBox);
    final blockTop = topLeft.dy;
    final blockBottom = blockTop + blockBox.size.height;
    final viewportHeight = viewportBox.size.height;

    final overlapTop = max(0.0, blockTop);
    final overlapBottom = min(viewportHeight, blockBottom);
    final visibleHeight = max(0.0, overlapBottom - overlapTop);

    if (blockBox.size.height <= viewportHeight) {
      return visibleHeight >= blockBox.size.height - 2.0;
    } else {
      return visibleHeight >= viewportHeight * 0.5;
    }
  }

  void _syncPreview({required int line, bool shouldHighlight = true}) {
    if (!_previewScrollController.hasClients) return;

    final targetIndex = _targetBlockIndexForLine(line);
    if (targetIndex != -1 && _isBlockInPreviewViewport(targetIndex)) {
      _lastSyncedLine = line;
      return;
    }

    final text = widget.controller.text;
    final lines = text.split('\n');
    final totalLines = lines.length;
    if (totalLines <= 1) return;
    if (line == _lastSyncedLine) return;
    _lastSyncedLine = line;

    // Keep the preview position proportional to the effective source line.
    double ratio = (line - 1) / (totalLines - 1);
    // Clamp ratio between 0 and 1
    ratio = ratio.clamp(0.0, 1.0);

    final target = ratio * _previewScrollController.position.maxScrollExtent;

    if (targetIndex != -1 &&
        targetIndex < _previewBlocks.length &&
        _previewBlocks[targetIndex].key.currentContext != null) {
      Scrollable.ensureVisible(
        _previewBlocks[targetIndex].key.currentContext!,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: 0.3,
      );
    } else {
      _previewScrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
      );
    }

    // Identify and highlight the current block only if it was a navigation action
    if (shouldHighlight) {
      _highlightCurrentBlock(line);
    }
  }

  void _highlightCurrentBlock(int line) {
    final targetIndex = _targetBlockIndexForLine(line);

    if (targetIndex != -1 && targetIndex != _activeHighlightIndex) {
      _highlightTimer?.cancel();
      setState(() => _activeHighlightIndex = targetIndex);
      _highlightTimer = Timer(const Duration(milliseconds: 1500), () {
        if (mounted) {
          setState(() => _activeHighlightIndex = -1);
        }
      });
    }
  }

  @override
  void didUpdateWidget(MarkdownPlusEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scrollController != oldWidget.scrollController) {
      final oldEditorScrollController =
          oldWidget.scrollController ?? _internalScrollController!;
      oldEditorScrollController.removeListener(_onEditorScroll);
      if (oldWidget.scrollController == null &&
          _internalScrollController != null) {
        _internalScrollController!.dispose();
        _internalScrollController = null;
      }
      if (widget.scrollController == null) {
        _internalScrollController = SmoothScrollController();
      }
      _editorScrollController.addListener(_onEditorScroll);
    }
    if (widget.controller != oldWidget.controller) {
      _detachAnchorDelegate(oldWidget.controller);
      oldWidget.controller.removeListener(
        _anchorReplacer.onControllerValueChanged,
      );
      oldWidget.controller.removeListener(_scheduleDocumentAnalysis);
      oldWidget.controller.removeListener(_onSelectionChanged);
      _anchorReplacer.updateController(widget.controller);
      widget.controller.addListener(_anchorReplacer.onControllerValueChanged);
      _attachAnchorDelegate(widget.controller);
      widget.controller.addListener(_scheduleDocumentAnalysis);
      widget.controller.addListener(_onSelectionChanged);
      _lastText = widget.controller.text;
      final selection = widget.controller.selection;
      _cursorLine = selection.isValid
          ? _lineForOffset(_lastText, selection.baseOffset)
          : 1;
      _lastSyncedLine = -1;
      _scheduleDocumentAnalysis(immediate: true);
    }
  }

  @override
  void dispose() {
    _detachAnchorDelegate(widget.controller);
    widget.controller.removeListener(_anchorReplacer.onControllerValueChanged);
    widget.controller.removeListener(_scheduleDocumentAnalysis);
    widget.controller.removeListener(_onSelectionChanged);
    _focusNode.removeListener(_anchorReplacer.onFocusChanged);
    _anchorReplacer.dispose();
    _editorScrollController.removeListener(_onEditorScroll);
    _internalScrollController?.dispose();
    _focusNode.dispose();
    _previewScrollController.dispose();
    _highlightTimer?.cancel();
    _editorScrollSyncTimer?.cancel();
    _cursorLineRefreshTimer?.cancel();
    _documentAnalysisTimer?.cancel();
    _pasteSubscription?.cancel();
    if (kIsWeb) {
      web_helper.enableBrowserContextMenu();
    }
    super.dispose();
  }

  void _scheduleDocumentAnalysis({bool immediate = false}) {
    _documentAnalysisTimer?.cancel();
    final generation = ++_documentAnalysisGeneration;
    final snapshot = widget.controller.text;
    _documentAnalysisTimer = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 220),
      () => _analyzeDocument(snapshot, generation),
    );
  }

  Future<void> _analyzeDocument(String snapshot, int generation) async {
    if (!mounted) return;
    final result = await compute(analyzeMarkdownOutline, snapshot);
    if (!mounted || generation != _documentAnalysisGeneration) return;

    final rawBlocks = (result['blocks'] as List<Object?>? ?? const []);
    final analyzedBlocks = rawBlocks
        .whereType<Map<Object?, Object?>>()
        .map(
          (item) => _BlockOutlineInfo(
            item['lineIndex'] as int,
            item['level'] as String,
            item['group'] as String?,
            item['title'] as String?,
            List<String>.from(item['exclude'] as List<Object?>? ?? const []),
            item['rawLine'] as String,
          ),
        )
        .toList();
    final analyzedOutline = List<String>.from(
      result['outline'] as List<Object?>? ?? const [],
    );
    final analyzedStats = Map<String, int>.from(
      result['stats'] as Map<Object?, Object?>? ?? const {},
    );

    // Widget construction is intentionally kept on the UI isolate.  The
    // expensive, pure document scan above is not.  Updating this snapshot in
    // one state change prevents stale intermediate previews from being built.
    setState(() {
      _outline = analyzedOutline;
      _blockStats = analyzedStats;
      _customBlocks = analyzedBlocks;
      _previewBlocks = _splitMarkdownBlocks(snapshot);
    });
  }

  void _insertText(String prefix, [String suffix = '']) {
    final selection = widget.controller.selection;
    final text = widget.controller.text;

    if (selection.isValid) {
      final selectedText = text.substring(selection.start, selection.end);
      final newText = text.replaceRange(
        selection.start,
        selection.end,
        '$prefix$selectedText$suffix',
      );
      widget.controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset:
              selection.start +
              prefix.length +
              selectedText.length +
              suffix.length,
        ),
      );
    } else {
      final newText = '$text$prefix$suffix';
      widget.controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
    }
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  Future<void> _pickImage() async {
    final items = await showDialog<List<MediaItem>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('从媒体库选择'),
        content: SizedBox(
          width: 800,
          height: 600,
          child: MediaLibraryPicker(api: widget.api),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );

    if (items != null && items.isNotEmpty) {
      for (final item in items) {
        if (!mounted) return;
        if (isAsciicastFileName(item.fileName) ||
            isAsciicastFileName(item.url)) {
          final mode = await _promptCastInsertMode(
            item.fileName.isNotEmpty ? item.fileName : item.url,
          );
          if (!mounted || mode == null) continue;
          if (mode == CastInsertMode.asciinemaBlock) {
            final block = asciinemaBlockMarkdown(
              src: markdownMediaUrl(item, preferWebp: false),
              fallbackName: item.fileName,
            );
            if (block.isNotEmpty) _insertText(block, '\n');
            continue;
          } else if (mode == CastInsertMode.editInNleThenBlock) {
            String initialCast = '';
            try {
              initialCast = await widget.api.fetchTextResource(item.url);
            } catch (_) {}
            if (!mounted) return;
            final edited = await AsciicastEditorDialog.show(
              context,
              initialCastContent: initialCast,
              initialFileName: item.fileName.isNotEmpty
                  ? item.fileName
                  : 'edited.cast',
              exportButtonLabel: '上传剪辑版本并插入',
            );
            if (!mounted || edited == null) continue;
            final editedBytes = Uint8List.fromList(
              utf8.encode(edited.castContent),
            );
            unawaited(
              _uploadPastedFile(
                editedBytes,
                edited.fileName,
                'application/x-asciicast',
                forcedCastMode: CastInsertMode.asciinemaBlock,
              ),
            );
            continue;
          }
        }
        if (is3dModelFileName(item.fileName) || is3dModelFileName(item.url)) {
          final mode = await _promptModel3dInsertMode(
            item.fileName.isNotEmpty ? item.fileName : item.url,
          );
          if (!mounted || mode == null) continue;
          if (mode == Model3dInsertMode.model3dBlock) {
            final block = model3dBlockMarkdown(
              src: markdownMediaUrl(item, preferWebp: false),
              fallbackName: item.fileName,
            );
            if (block.isNotEmpty) _insertText(block, '\n');
            continue;
          }
        }
        final reference = markdownMediaReference(
          item,
          fallbackName: item.fileName,
        );
        if (reference.isNotEmpty) _insertText(reference, '\n');
      }
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      withData: true,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;
    for (final file in result.files) {
      final bytes = file.bytes;
      if (bytes == null) continue;
      unawaited(_uploadPastedFile(bytes, file.name, _resolveMimeType(file)));
    }
  }

  Future<void> _pickArticleReference() async {
    final snapshot = widget.controller.text;
    final selection = widget.controller.selection;
    final article = await showDialog<PostItem>(
      context: context,
      builder: (_) => ArticleReferencePicker(api: widget.api),
    );
    if (!mounted || article == null) return;
    final text = widget.controller.text;
    final range = text == snapshot ? selection : widget.controller.selection;
    final start = range.isValid
        ? range.start.clamp(0, text.length)
        : text.length;
    final end = range.isValid ? range.end.clamp(start, text.length) : start;
    final block = articleReferenceMarkdown(article);
    widget.controller.value = TextEditingValue(
      text: text.replaceRange(start, end, block),
      selection: TextSelection.collapsed(offset: start + block.length),
    );
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  Future<void> _pickStoreItem() async {
    final item = await showDialog<StoreItem>(
      context: context,
      builder: (context) => _StoreItemPickerDialog(api: widget.api),
    );

    if (item != null) {
      _insertText('\n[store-item id=${item.id}]\n');
    }
  }

  Future<void> _pickTextTemplate() async {
    final snapshot = widget.controller.text;
    final selection = widget.controller.selection;
    final item = await showDialog<TextTemplateItem>(
      context: context,
      builder: (_) => TextTemplatePickerDialog(api: widget.api),
    );
    if (!mounted || item == null) return;
    final text = widget.controller.text;
    final range = text == snapshot ? selection : widget.controller.selection;
    final start = range.isValid
        ? range.start.clamp(0, text.length)
        : text.length;
    final end = range.isValid ? range.end.clamp(start, text.length) : start;
    final shortcode = '\n${item.shortcode}\n';
    widget.controller.value = TextEditingValue(
      text: text.replaceRange(start, end, shortcode),
      selection: TextSelection.collapsed(offset: start + shortcode.length),
    );
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  Future<void> _saveSelectionAsTemplate() async {
    final snapshot = widget.controller.text;
    final selection = widget.controller.selection;
    final hasSelection = selection.isValid && !selection.isCollapsed;
    final start = hasSelection ? selection.start.clamp(0, snapshot.length) : 0;
    final end = hasSelection ? selection.end.clamp(start, snapshot.length) : 0;
    final selectedText = hasSelection ? snapshot.substring(start, end) : '';

    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) => TextTemplateEditorDialog(
        api: widget.api,
        initialContent: selectedText,
        showReplaceOption: hasSelection,
      ),
    );
    if (!mounted ||
        result == null ||
        !result.replaceSelection ||
        !hasSelection) {
      return;
    }
    final text = widget.controller.text;
    final targetRange = text == snapshot
        ? TextRange(start: start, end: end)
        : widget.controller.selection;
    if (!targetRange.isValid) return;
    final rStart = targetRange.start.clamp(0, text.length);
    final rEnd = targetRange.end.clamp(rStart, text.length);
    final shortcode = result.template.shortcode;
    widget.controller.value = TextEditingValue(
      text: text.replaceRange(rStart, rEnd, shortcode),
      selection: TextSelection.collapsed(offset: rStart + shortcode.length),
    );
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  Future<void> _insertHideContent(String type) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) {
        final priceCtrl = TextEditingController(text: '0');
        final showCtrl = TextEditingController();
        return AlertDialog(
          title: Text(type == 'hide-text' ? '插入隐藏文本' : '插入付费附件'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceCtrl,
                decoration: const InputDecoration(
                  labelText: '购买价格 (0表示跟随文章买断价格)',
                  suffixText: '积分',
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: showCtrl,
                decoration: const InputDecoration(
                  labelText: '显示文本 (可选)',
                  hintText: '例如：付费后解锁',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, {
                'price': priceCtrl.text.trim(),
                'show': showCtrl.text.trim(),
              }),
              child: const Text('确定'),
            ),
          ],
        );
      },
    );
    if (result == null) return;

    final priceStr = result['price'] ?? '0';
    final showText = result['show'] ?? '';

    final price = int.tryParse(priceStr) ?? 0;
    String attributes = '';
    if (price > 0) attributes += ' price=$price';
    if (showText.isNotEmpty) attributes += ' show="$showText"';

    _insertText('\n[$type$attributes]\n隐藏内容写在这里\n[/$type]\n');
  }

  Future<void> _insertOrEditCustomBlock() async {
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    if (!selection.isValid) return;

    final cursorOffset = selection.baseOffset;
    int lineStart = cursorOffset;
    while (lineStart > 0 && text[lineStart - 1] != '\n') {
      lineStart--;
    }
    int lineEnd = cursorOffset;
    while (lineEnd < text.length && text[lineEnd] != '\n') {
      lineEnd++;
    }
    final currentLine = text.substring(lineStart, lineEnd);
    final isEditMode =
        currentLine.trim().startsWith('::: ') &&
        !currentLine.trim().startsWith('::: /');

    String levelVal = 'quick';
    String groupVal = '';
    String titleVal = '';
    List<String> excludeList = [];

    if (isEditMode) {
      final regExp = RegExp(r'^:::\s+([a-zA-Z0-9_-]+)(?:\s+\{([^}]+)\})?');
      final match = regExp.firstMatch(currentLine.trim());
      if (match != null) {
        levelVal = match.group(1) ?? 'quick';
        final attrStr = match.group(2);
        if (attrStr != null && attrStr.isNotEmpty) {
          final attrReg = RegExp(
            r'([a-zA-Z0-9_-]+)\s*=\s*(?:"([^"]*)"|([^,\s]+))',
          );
          for (final m in attrReg.allMatches(attrStr)) {
            final key = m.group(1)?.toLowerCase();
            final val = m.group(2) ?? m.group(3) ?? '';
            if (key == 'group') groupVal = val;
            if (key == 'title') titleVal = val;
            if (key == 'exclude') {
              excludeList = val
                  .split(',')
                  .map((e) => e.trim().toLowerCase())
                  .toList();
            }
          }
        }
      }
    }

    final levelCtrl = TextEditingController(text: levelVal);
    final groupCtrl = TextEditingController(text: groupVal);
    final titleCtrl = TextEditingController(text: titleVal);

    final Map<String, String> regionOptions = {
      'cn': '中国 (CN)',
      'us': '美国 (US)',
      'eu': '欧洲 (EU)',
      'jp': '日本 (JP)',
      'hk': '中国香港 (HK)',
      'tw': '中国台湾 (TW)',
    };

    final selectedRegions = List<String>.from(excludeList);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: Text(isEditMode ? '编辑区块属性' : '插入内容区块'),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue:
                            [
                              'quick',
                              'basic',
                              'detailed',
                            ].contains(levelCtrl.text)
                            ? levelCtrl.text
                            : null,
                        decoration: const InputDecoration(
                          labelText: '信息级别 (Level)',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'quick',
                            child: Text('快速实现 (quick)'),
                          ),
                          DropdownMenuItem(
                            value: 'basic',
                            child: Text('基本模式 (basic)'),
                          ),
                          DropdownMenuItem(
                            value: 'detailed',
                            child: Text('详细思路 (detailed)'),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) levelCtrl.text = val;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: groupCtrl,
                        decoration: const InputDecoration(
                          labelText: '分组名 (Group - 可选)',
                          hintText: '用于关联多个不相邻的区块进行一键开关',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: '区块标题 (Title - 可选)',
                          hintText: '用于侧边栏大纲展示的可读名称',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '排除区域 (这些区域下不显示此区块内容)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: regionOptions.entries.map((entry) {
                            final code = entry.key;
                            final name = entry.value;
                            final isChecked = selectedRegions.contains(code);
                            return CheckboxListTile(
                              dense: true,
                              title: Text(name),
                              value: isChecked,
                              onChanged: (val) {
                                setStateDialog(() {
                                  if (val == true) {
                                    if (!selectedRegions.contains(code)) {
                                      selectedRegions.add(code);
                                    }
                                  } else {
                                    selectedRegions.remove(code);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) return;

    List<String> attrs = [];
    if (groupCtrl.text.trim().isNotEmpty) {
      attrs.add('group=${groupCtrl.text.trim()}');
    }
    if (selectedRegions.isNotEmpty) {
      attrs.add('exclude="${selectedRegions.join(',')}"');
    }
    if (titleCtrl.text.trim().isNotEmpty) {
      attrs.add('title="${titleCtrl.text.trim()}"');
    }

    final attrPart = attrs.isNotEmpty ? ' {${attrs.join(', ')}}' : '';
    final newLevel = levelCtrl.text.trim().isEmpty
        ? 'quick'
        : levelCtrl.text.trim();
    final newHeaderLine = '::: $newLevel$attrPart';

    if (isEditMode) {
      final newText = text.replaceRange(lineStart, lineEnd, newHeaderLine);
      widget.controller.value = widget.controller.value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(
          offset: lineStart + newHeaderLine.length,
        ),
      );
    } else {
      final selectedText = text.substring(selection.start, selection.end);
      final insertText = '\n$newHeaderLine\n$selectedText\n::: /$newLevel\n';

      final newText = text.replaceRange(
        selection.start,
        selection.end,
        insertText,
      );
      widget.controller.value = widget.controller.value.copyWith(
        text: newText,
        selection: TextSelection.collapsed(
          offset:
              selection.start + newHeaderLine.length + 2 + selectedText.length,
        ),
      );
    }
    _focusNode.requestFocus();
    widget.onChanged?.call();
  }

  Future<void> _openStandaloneAsciicastEditor() async {
    final result = await AsciicastEditorDialog.show(
      context,
      initialFileName: 'terminal_demo.cast',
      exportButtonLabel: '上传并作为 Asciinema 块插入',
    );
    if (!mounted || result == null) return;
    final bytes = Uint8List.fromList(utf8.encode(result.castContent));
    unawaited(
      _uploadPastedFile(
        bytes,
        result.fileName,
        'application/x-asciicast',
        forcedCastMode: CastInsertMode.asciinemaBlock,
      ),
    );
  }

  Future<void> _insertOrEditAsciinemaBlock() async {
    final srcCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final idleCtrl = TextEditingController(text: '2');
    final speedCtrl = TextEditingController(text: '1');
    final markersCtrl = TextEditingController();
    var pauseOnMarkers = true;
    var autoPlay = false;
    var loop = false;
    var uploading = false;

    final notifications = AdminNotificationScope.of(context);
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> handleUploadLocalCast() async {
              final picked = await FilePicker.pickFiles(
                withData: true,
                type: FileType.custom,
                allowedExtensions: const ['cast'],
              );
              if (picked == null || picked.files.isEmpty) return;
              final file = picked.files.first;
              final bytes = file.bytes;
              if (bytes == null) return;
              setDialogState(() => uploading = true);
              try {
                await notifications.uploadMediaWithNotification(
                  api: widget.api,
                  fileName: file.name,
                  bytes: bytes,
                  mimeType: 'application/x-asciicast',
                  onMediaCompleted: (item) {
                    if (!context.mounted) return;
                    setDialogState(() {
                      srcCtrl.text = markdownMediaUrl(item, preferWebp: false);
                      if (titleCtrl.text.trim().isEmpty) {
                        titleCtrl.text = file.name;
                      }
                      uploading = false;
                    });
                  },
                );
              } catch (_) {
                if (context.mounted) {
                  setDialogState(() => uploading = false);
                }
              }
            }

            Future<void> handleOpenNle() async {
              String? initialCast;
              if (srcCtrl.text.trim().isNotEmpty) {
                try {
                  initialCast = await widget.api.fetchTextResource(
                    srcCtrl.text.trim(),
                  );
                } catch (_) {}
              }
              if (!context.mounted) return;
              final edited = await AsciicastEditorDialog.show(
                context,
                initialCastContent: initialCast,
                initialFileName: titleCtrl.text.trim().isNotEmpty
                    ? titleCtrl.text.trim()
                    : 'demo.cast',
                exportButtonLabel: '上传剪辑版本并填入',
              );
              if (!context.mounted || edited == null) return;
              setDialogState(() => uploading = true);
              try {
                final bytes = Uint8List.fromList(
                  utf8.encode(edited.castContent),
                );
                await notifications.uploadMediaWithNotification(
                  api: widget.api,
                  fileName: edited.fileName,
                  bytes: bytes,
                  mimeType: 'application/x-asciicast',
                  onMediaCompleted: (item) {
                    if (!context.mounted) return;
                    setDialogState(() {
                      srcCtrl.text = markdownMediaUrl(item, preferWebp: false);
                      if (titleCtrl.text.trim().isEmpty) {
                        titleCtrl.text = edited.fileName;
                      }
                      idleCtrl.text = '${edited.header.idleTimeLimit ?? 2}';
                      uploading = false;
                    });
                  },
                );
              } catch (_) {
                if (context.mounted) {
                  setDialogState(() => uploading = false);
                }
              }
            }

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.terminal, color: Colors.cyan, size: 22),
                  SizedBox(width: 8),
                  Text('插入 Asciinema 终端录屏块'),
                ],
              ),
              content: SizedBox(
                width: 540,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: uploading ? null : handleUploadLocalCast,
                            icon: uploading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.upload_file, size: 16),
                            label: Text(uploading ? '上传处理中...' : '上传本地 .cast'),
                          ),
                          OutlinedButton.icon(
                            onPressed: uploading ? null : handleOpenNle,
                            icon: const Icon(
                              Icons.video_settings_outlined,
                              size: 16,
                            ),
                            label: const Text('使用 Asciicast 编辑器剪辑/制作'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: srcCtrl,
                        decoration: const InputDecoration(
                          labelText: '.cast 文件路径或 URL *',
                          hintText: '/uploads/xxx.cast 或 /assets/demo.cast',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: '标题 (Title - 可选)',
                          hintText: '例如：Quarkus 原生镜像编译演示',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: idleCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'idleTimeLimit (空闲上限秒)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: speedCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: '默认播放倍速 (speed)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: markersCtrl,
                        decoration: const InputDecoration(
                          labelText: '附加标记 (Markers - 可选)',
                          hintText: '格式：3.0:安装依赖;8.5:启动服务',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('播放到标记处自动暂停 (pauseOnMarkers)'),
                        subtitle: const Text('方便读者在关键命令处暂停并框选复制'),
                        value: pauseOnMarkers,
                        onChanged: (v) =>
                            setDialogState(() => pauseOnMarkers = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('自动播放 (autoPlay)'),
                        value: autoPlay,
                        onChanged: (v) => setDialogState(() => autoPlay = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('循环播放 (loop)'),
                        value: loop,
                        onChanged: (v) => setDialogState(() => loop = v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: uploading
                      ? null
                      : () => Navigator.pop(context, true),
                  child: const Text('插入 Asciinema 块'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true || !mounted) return;
    final src = srcCtrl.text.trim().isEmpty
        ? '/assets/demo.cast'
        : srcCtrl.text.trim();
    final idle = num.tryParse(idleCtrl.text.trim()) ?? 2;
    final spd = num.tryParse(speedCtrl.text.trim()) ?? 1;
    final block = asciinemaBlockMarkdown(
      src: src,
      title: titleCtrl.text.trim(),
      idleTimeLimit: idle,
      speed: spd,
      pauseOnMarkers: pauseOnMarkers,
      autoPlay: autoPlay,
      loop: loop,
      markers: markersCtrl.text.trim(),
    );
    if (block.isNotEmpty) {
      _insertText(block);
    }
  }

  Future<void> _insertOrEditModel3dBlock() async {
    final srcCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final posterCtrl = TextEditingController();
    final heightCtrl = TextEditingController(text: '440');
    final customBgCtrl = TextEditingController();
    var bgPreset = 'auto';
    var autoRotate = true;
    var cameraControls = true;
    var wireframe = false;
    var uploading = false;

    final notifications = AdminNotificationScope.of(context);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> handleUploadLocalModel() async {
              final picked = await FilePicker.pickFiles(
                withData: true,
                type: FileType.custom,
                allowedExtensions: const ['glb', 'gltf', 'obj', 'stl', '3mf'],
              );
              if (picked == null || picked.files.isEmpty) return;
              final file = picked.files.first;
              final bytes = file.bytes;
              if (bytes == null) return;
              setDialogState(() => uploading = true);
              try {
                await notifications.uploadMediaWithNotification(
                  api: widget.api,
                  fileName: file.name,
                  bytes: bytes,
                  mimeType: model3dMimeType(file.name),
                  onMediaCompleted: (item) {
                    if (!dialogContext.mounted) return;
                    setDialogState(() {
                      srcCtrl.text = markdownMediaUrl(item, preferWebp: false);
                      if (titleCtrl.text.trim().isEmpty) {
                        titleCtrl.text = file.name;
                      }
                      uploading = false;
                    });
                  },
                );
              } catch (_) {
                if (dialogContext.mounted) {
                  setDialogState(() => uploading = false);
                }
              }
            }

            Future<void> handlePickModelFromLibrary() async {
              final items = await showDialog<List<MediaItem>>(
                context: dialogContext,
                builder: (pickerCtx) => AlertDialog(
                  title: const Text('从媒体库选择 3D 模型'),
                  content: SizedBox(
                    width: 680,
                    height: 460,
                    child: MediaLibraryPicker(
                      api: widget.api,
                      multiSelect: false,
                      imageOnly: false,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(pickerCtx),
                      child: const Text('取消'),
                    ),
                  ],
                ),
              );
              if (!dialogContext.mounted || items == null || items.isEmpty) {
                return;
              }
              final item = items.first;
              setDialogState(() {
                srcCtrl.text = markdownMediaUrl(item, preferWebp: false);
                if (titleCtrl.text.trim().isEmpty &&
                    item.fileName.trim().isNotEmpty) {
                  titleCtrl.text = item.fileName;
                }
              });
            }

            Future<void> handlePickPosterFromLibrary() async {
              final items = await showDialog<List<MediaItem>>(
                context: dialogContext,
                builder: (pickerCtx) => AlertDialog(
                  title: const Text('选择 3D 模型封面图 (Poster)'),
                  content: SizedBox(
                    width: 680,
                    height: 460,
                    child: MediaLibraryPicker(
                      api: widget.api,
                      multiSelect: false,
                      imageOnly: true,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(pickerCtx),
                      child: const Text('取消'),
                    ),
                  ],
                ),
              );
              if (!dialogContext.mounted || items == null || items.isEmpty) {
                return;
              }
              setDialogState(() {
                posterCtrl.text = markdownMediaUrl(items.first);
              });
            }

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.view_in_ar, color: Colors.indigoAccent, size: 22),
                  SizedBox(width: 8),
                  Text('插入 3D 模型块'),
                ],
              ),
              content: SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: uploading
                                ? null
                                : handleUploadLocalModel,
                            icon: uploading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.upload_file, size: 16),
                            label: Text(
                              uploading
                                  ? '上传处理中...'
                                  : '上传本地 3D 模型 (.glb/.gltf/.obj/.stl/.3mf)',
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: uploading
                                ? null
                                : handlePickModelFromLibrary,
                            icon: const Icon(
                              Icons.perm_media_outlined,
                              size: 16,
                            ),
                            label: const Text('从媒体库选择'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: srcCtrl,
                        decoration: const InputDecoration(
                          labelText: '3D 模型路径或 URL *',
                          hintText:
                              '/uploads/robot.glb（支持 .glb / .gltf / .obj / .stl / .3mf）',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: titleCtrl,
                        decoration: const InputDecoration(
                          labelText: '标题 (Title - 可选)',
                          hintText: '例如：机械臂装配模型',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: posterCtrl,
                              decoration: const InputDecoration(
                                labelText: '封面预览图 (Poster - 可选，点击后按需加载)',
                                hintText: '/uploads/model-poster.webp',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: uploading
                                ? null
                                : handlePickPosterFromLibrary,
                            icon: const Icon(Icons.image_outlined, size: 16),
                            label: const Text('选图'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: heightCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: '视口高度 (px, 220-900)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: bgPreset,
                              decoration: const InputDecoration(
                                labelText: '舞台背景 (background)',
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'auto',
                                  child: Text('自动跟随主题 (auto)'),
                                ),
                                DropdownMenuItem(
                                  value: 'transparent',
                                  child: Text('透明背景 (transparent)'),
                                ),
                                DropdownMenuItem(
                                  value: '#0f172a',
                                  child: Text('深邃灰蓝 (#0f172a)'),
                                ),
                                DropdownMenuItem(
                                  value: '#111827',
                                  child: Text('炭黑 (#111827)'),
                                ),
                                DropdownMenuItem(
                                  value: '#f8fafc',
                                  child: Text('浅灰白 (#f8fafc)'),
                                ),
                                DropdownMenuItem(
                                  value: 'custom',
                                  child: Text('自定义十六进制色值'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) {
                                  setDialogState(() => bgPreset = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      if (bgPreset == 'custom') ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: customBgCtrl,
                          decoration: const InputDecoration(
                            labelText: '自定义背景色 (#RRGGBB)',
                            hintText: '#1e293b',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('自动旋转展示 (autoRotate)'),
                        value: autoRotate,
                        onChanged: (v) => setDialogState(() => autoRotate = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('允许拖拽缩放旋转 (cameraControls)'),
                        value: cameraControls,
                        onChanged: (v) =>
                            setDialogState(() => cameraControls = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('默认开启线框模式 (wireframe)'),
                        value: wireframe,
                        onChanged: (v) => setDialogState(() => wireframe = v),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: uploading
                      ? null
                      : () => Navigator.pop(dialogContext, true),
                  child: const Text('插入 3D 模型块'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true || !mounted) return;
    final src = srcCtrl.text.trim();
    if (src.isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('请先填写或上传 3D 模型地址')),
      );
      return;
    }
    final parsedHeight = int.tryParse(heightCtrl.text.trim()) ?? 440;
    final resolvedBg = bgPreset == 'custom'
        ? (customBgCtrl.text.trim().isEmpty ? 'auto' : customBgCtrl.text.trim())
        : bgPreset;
    final block = model3dBlockMarkdown(
      src: src,
      title: titleCtrl.text.trim(),
      poster: posterCtrl.text.trim(),
      height: parsedHeight,
      autoRotate: autoRotate,
      cameraControls: cameraControls,
      wireframe: wireframe,
      background: resolvedBg,
    );
    if (block.isNotEmpty) {
      _insertText(block);
    }
  }

  void _showSyntaxHints() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Markdown 扩展语法提示'),
        content: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHintItem(
                  '自定义容器',
                  '::: info\n内容\n::: /info\n(支持 info, warning, danger, success, tip 等)',
                ),
                _buildHintItem(
                  '信息级别内容区块',
                  '::: quick {group=组名, exclude="cn,tw", title="描述"}\n内容\n::: /quick\n(支持 quick, basic, detailed 级别，属性可选，支持按区域屏蔽与再次编辑)',
                ),
                _buildHintItem(
                  '提示框 (Callouts)',
                  '>! 警告内容\n>i 信息内容\n>? 疑问内容\n>!! 危险内容',
                ),
                _buildHintItem(
                  '文章引用卡片',
                  '::: article\n[文章标题](/post/article-slug)\n::: /article\n可通过工具栏“引用文章”搜索插入。',
                ),
                _buildHintItem(
                  'Asciinema 终端录屏块',
                  '::: asciinema-player {src="/uploads/demo.cast", title="演示", idleTimeLimit=2, pauseOnMarkers=true}\n[演示](/uploads/demo.cast)\n::: /asciinema-player\n支持自动适配深浅色主题、标记自动暂停、倍速控制及一键查看最终结果。',
                ),
                _buildHintItem(
                  '3D 模型交互块',
                  '::: model-3d {src="/uploads/robot.glb", title="机械臂模型", height=440, autoRotate=true}\n[机械臂模型](/uploads/robot.glb)\n::: /model-3d\n支持 GLB / GLTF / OBJ / STL / 3MF，自动适配主题背景，支持旋转缩放、动画播放、线框模式与全屏查看。',
                ),
                _buildHintItem(
                  '文本模板引用',
                  '[text-template id=1] 或 [text-template slug="footer-note"]\n模板编辑后所有引用文章同步更新，可通过工具栏插入或选中文本存为模板。',
                ),
                _buildHintItem('文本高亮', '==被高亮的文字=='),
                _buildHintItem('键盘按键', '[[Ctrl]] + [[C]]'),
                _buildHintItem('进度条', '[% 85 %]'),
                _buildHintItem('状态标签', '[!! p | 已发布 ] (p: 成功, w: 警告, e: 错误)'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Widget _buildHintItem(String title, String syntax) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isDark
                  ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.5)
                  : colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: colorScheme.outlineVariant),
            ),
            child: SelectableText(
              syntax,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = AdminBreakpoints.isPhone(context);
    Widget editor = Column(
      children: [
        _buildToolbar(),
        const Divider(height: 1),
        if (isPhone) _buildMobileModeBar(),
        Expanded(child: isPhone ? _buildMobileBody() : _buildDesktopBody()),
      ],
    );

    if (isFullScreen) {
      editor = Scaffold(body: SafeArea(child: editor));
    }

    // Disable dropping while a dialog or another page is in front of the
    // editor; the plugin otherwise keeps receiving drops for hidden widgets.
    final dropEnabled = ModalRoute.of(context)?.isCurrent ?? true;
    if (!dropEnabled && _fileDragActive) {
      // The plugin resets its drag state when disabled without reporting an
      // exit, so clear our overlay after this build.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fileDragActive) {
          setState(() => _fileDragActive = false);
        }
      });
    }
    return DropTarget(
      enable: dropEnabled,
      onDragEntered: (_) {
        if (_fileDragActive) return;
        setState(() => _fileDragActive = true);
      },
      onDragExited: (_) {
        if (!_fileDragActive) return;
        setState(() => _fileDragActive = false);
      },
      onDragDone: (details) {
        if (_fileDragActive) setState(() => _fileDragActive = false);
        unawaited(_handleDroppedFiles(details.files));
      },
      child: Stack(
        children: [
          editor,
          if (_fileDragActive && dropEnabled)
            Positioned.fill(
              child: IgnorePointer(child: _buildFileDropOverlay()),
            ),
        ],
      ),
    );
  }

  Future<void> _handleDroppedFiles(List<DropItem> items) async {
    final files = <DropItem>[];
    void collect(DropItem item) {
      if (item is DropItemDirectory) {
        for (final child in item.children) {
          collect(child);
        }
        return;
      }
      files.add(item);
    }

    for (final item in items) {
      collect(item);
    }
    if (files.isEmpty) return;

    for (final item in files) {
      if (!mounted) return;
      try {
        final bytes = await item.readAsBytes();
        if (bytes.isEmpty) continue;
        final name = _droppedFileName(item);
        final mimeType = _droppedMimeType(item, name);
        if (!mounted) return;
        unawaited(_uploadPastedFile(bytes, name, mimeType));
      } catch (error) {
        if (!mounted) return;
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('读取 ${item.name} 失败：$error')),
        );
      }
    }
  }

  String _droppedFileName(DropItem item) {
    final name = item.name.trim();
    if (name.isNotEmpty) return name;
    final extension = extensionFromMime(item.mimeType ?? '');
    final suffix = (extension == null || extension.isEmpty) ? 'bin' : extension;
    return 'dropped_file_${DateTime.now().millisecondsSinceEpoch}.$suffix';
  }

  String _droppedMimeType(DropItem item, String fileName) {
    final declared = item.mimeType?.trim().toLowerCase() ?? '';
    final detected = lookupMimeType(fileName);
    if (detected != null && declared.isEmpty) return detected;
    if (declared.isNotEmpty && declared != 'application/octet-stream') {
      return declared;
    }
    return detected ?? 'application/octet-stream';
  }

  Widget _buildFileDropOverlay() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final color = colorScheme.primary;
    final surfaceBg = (theme.cardTheme.color ?? colorScheme.surface).withValues(
      alpha: 0.96,
    );
    return Container(
      color: color.withValues(alpha: 0.1),
      alignment: Alignment.center,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        decoration: BoxDecoration(
          color: surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: theme.brightness == Brightness.dark ? 0.35 : 0.12,
              ),
              blurRadius: 18,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.upload_file, size: 42, color: color),
            const SizedBox(height: 10),
            Text(
              '松开即可上传文件',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '图片会直接插入，其他文件会以链接形式插入',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isOutlineVisible || widget.isBlockMode)
          ExcludeSemantics(child: _buildOutlineSidebar()),
        if (isOutlineVisible || widget.isBlockMode)
          const VerticalDivider(width: 1),
        Expanded(child: _buildEditorSurface()),
        if (isPreviewVisible) const VerticalDivider(width: 1),
        if (isPreviewVisible)
          Expanded(child: ExcludeSemantics(child: _buildPreviewSurface())),
      ],
    );
  }

  Widget _buildMobileBody() {
    if (_mobileEditorMode == 1) {
      return ExcludeSemantics(child: _buildPreviewSurface());
    }
    if (_mobileEditorMode == 2) {
      return ExcludeSemantics(child: _buildOutlineSidebar(expanded: true));
    }
    return _buildEditorSurface();
  }

  Widget _buildMobileModeBar() {
    final theme = Theme.of(context);
    return Container(
      color: theme.cardTheme.color ?? theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 0,
              icon: Icon(Icons.edit_outlined, size: 16),
              label: Text('编辑'),
            ),
            ButtonSegment(
              value: 1,
              icon: Icon(Icons.visibility_outlined, size: 16),
              label: Text('预览'),
            ),
            ButtonSegment(
              value: 2,
              icon: Icon(Icons.toc_outlined, size: 16),
              label: Text('大纲'),
            ),
          ],
          selected: {_mobileEditorMode},
          onSelectionChanged: (selection) {
            setState(() {
              _mobileEditorMode = selection.first;
            });
          },
        ),
      ),
    );
  }

  Widget _buildEditorSurface() {
    final bool isPhone = AdminBreakpoints.isPhone(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final editorBg = theme.cardTheme.color ?? colorScheme.surface;
    return Container(
      color: editorBg,
      child: Listener(
        onPointerDown: (_) {
          _isPointerDown = true;
        },
        // The source editor is for caret placement and text selection.
        // Link and image dialogs are handled by the rendered preview below.
        onPointerUp: (_) {
          Future.delayed(const Duration(milliseconds: 100), () {
            if (mounted) {
              _isPointerDown = false;
            }
          });
        },
        onPointerCancel: (PointerCancelEvent _) {
          _isPointerDown = false;
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isPhone ? 12 : 20,
            vertical: isPhone ? 12 : 18,
          ),
          child: AnimatedBuilder(
            animation: widget.controller,
            builder: (BuildContext context, Widget? _) {
              bool isEmpty = widget.controller.text.isEmpty;
              return Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: isEmpty ? 1.0 : 0.0,
                          child: Text(
                            '开始你的创作...',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant.withValues(
                                alpha: 0.7,
                              ),
                              fontFamily: 'monospace',
                              fontSize: isPhone ? 14 : 15,
                              height: 1.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: _selectionGestureDetectorBuilder
                        .buildGestureDetector(
                          behavior: HitTestBehavior.translucent,
                          child: EditableText(
                            key: _editableTextKey,
                            controller: widget.controller,
                            focusNode: _focusNode,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: isPhone ? 14 : 15,
                              height: 1.6,
                              color: colorScheme.onSurface,
                            ),
                            cursorColor: colorScheme.primary,
                            cursorOpacityAnimates: true,
                            selectionColor: colorScheme.primary.withValues(
                              alpha: 0.28,
                            ),
                            backgroundCursorColor: colorScheme.outline,
                            maxLines: null,
                            expands: true,
                            scrollController: _editorScrollController,
                            keyboardType: TextInputType.multiline,
                            onChanged: (_) {
                              widget.onChanged?.call();
                            },
                            rendererIgnoresPointer: true,
                            selectionControls: materialTextSelectionControls,
                            contextMenuBuilder: kIsWeb
                                ? null
                                : _buildEditorContextMenu,
                          ),
                        ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  bool? _previewDark;

  Widget _buildPreviewSurface() {
    final isPhone = AdminBreakpoints.isPhone(context);
    final currentTheme = Theme.of(context);
    final dark = _previewDark ?? currentTheme.brightness == Brightness.dark;
    final colors = ArticlePreviewPalette(dark);
    final targetBrightness = dark ? Brightness.dark : Brightness.light;
    final previewTheme = currentTheme.brightness == targetBrightness
        ? currentTheme
        : (dark ? AdminTheme.dark() : AdminTheme.light());
    return Theme(
      data: previewTheme,
      child: ColoredBox(
        color: colors.background,
        child: Column(
          children: [
            SizedBox(
              height: 36,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      '正文预览',
                      style: TextStyle(fontSize: 12, color: colors.body),
                    ),
                  ),
                  IconButton(
                    tooltip: dark ? '切换浅色预览' : '切换深色预览',
                    iconSize: 18,
                    color: colors.body,
                    icon: Icon(
                      dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                    onPressed: () => setState(() => _previewDark = !dark),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SelectionArea(
                child: ListView.builder(
                  key: _previewListKey,
                  controller: _previewScrollController,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(800),
                  padding: EdgeInsets.fromLTRB(
                    isPhone ? 16 : 32,
                    0,
                    isPhone ? 16 : 32,
                    120,
                  ),
                  itemCount: _previewBlocks.length,
                  itemBuilder: (context, index) => Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1000),
                      child: SizedBox(
                        width: double.infinity,
                        child: _buildPreviewBlock(_previewBlocks[index], index),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar() {
    final theme = Theme.of(context);
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      color: theme.cardTheme.color ?? theme.colorScheme.surface,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _ToolbarButton(
            icon: Icons.title,
            tooltip: 'H1',
            onPressed: () => _insertText('# ', '\n'),
          ),
          _ToolbarButton(
            icon: Icons.format_bold,
            tooltip: '粗体',
            onPressed: () => _insertText('**', '**'),
          ),
          _ToolbarButton(
            icon: Icons.format_italic,
            tooltip: '斜体',
            onPressed: () => _insertText('*', '*'),
          ),
          _ToolbarButton(
            icon: Icons.format_strikethrough,
            tooltip: '删除线',
            onPressed: () => _insertText('~~', '~~'),
          ),
          const VerticalDivider(width: 16, indent: 12, endIndent: 12),
          _ToolbarButton(
            icon: Icons.format_list_bulleted,
            tooltip: '无序列表',
            onPressed: () => _insertText('- '),
          ),
          _ToolbarButton(
            icon: Icons.format_list_numbered,
            tooltip: '有序列表',
            onPressed: () => _insertText('1. '),
          ),
          _ToolbarButton(
            icon: Icons.format_quote,
            tooltip: '引用',
            onPressed: () => _insertText('> '),
          ),
          const VerticalDivider(width: 16, indent: 12, endIndent: 12),
          _ToolbarButton(
            icon: Icons.article_outlined,
            tooltip: '引用文章',
            onPressed: _pickArticleReference,
          ),
          _ToolbarButton(
            icon: Icons.link,
            tooltip: '链接',
            onPressed: () => _insertText('[', '](url)'),
          ),
          _ToolbarButton(
            icon: Icons.image,
            tooltip: '从媒体库插入',
            onPressed: _pickImage,
          ),
          _ToolbarButton(
            icon: Icons.upload_file,
            tooltip: '上传文件（也可粘贴或拖入）',
            onPressed: _pickFile,
          ),
          _ToolbarButton(
            icon: Icons.terminal,
            tooltip: '插入 Asciinema 终端录屏块',
            onPressed: _insertOrEditAsciinemaBlock,
          ),
          _ToolbarButton(
            icon: Icons.video_settings_outlined,
            tooltip: '打开 Asciicast 非线性编辑器 (NLE)',
            onPressed: _openStandaloneAsciicastEditor,
          ),
          _ToolbarButton(
            icon: Icons.view_in_ar,
            tooltip: '插入 3D 模型块',
            onPressed: _insertOrEditModel3dBlock,
          ),
          _ToolbarButton(
            icon: Icons.storefront,
            tooltip: '插入商店物品短代码',
            onPressed: _pickStoreItem,
          ),
          if (widget.allowTemplateActions) ...[
            _ToolbarButton(
              icon: Icons.snippet_folder_outlined,
              tooltip: '插入文本模板',
              onPressed: _pickTextTemplate,
            ),
            _ToolbarButton(
              icon: Icons.bookmark_add_outlined,
              tooltip: '存为文本模板',
              onPressed: _saveSelectionAsTemplate,
            ),
          ],
          _ToolbarButton(
            icon: Icons.lock_outline,
            tooltip: '插入隐藏文本区块',
            onPressed: () => _insertHideContent('hide-text'),
          ),
          _ToolbarButton(
            icon: Icons.view_headline,
            tooltip: '插入或编辑内容区块',
            onPressed: _insertOrEditCustomBlock,
          ),
          _ToolbarButton(
            icon: Icons.attachment,
            tooltip: '插入付费附件区块',
            onPressed: () => _insertHideContent('hide-attachment'),
          ),
          _ToolbarButton(
            icon: Icons.code,
            tooltip: '代码块',
            onPressed: () => _insertText('```\n', '\n```'),
          ),
          _ToolbarButton(
            icon: Icons.table_chart_outlined,
            tooltip: '表格',
            onPressed: () =>
                _insertText('\n| 标题 | 标题 |\n| --- | --- |\n| 内容 | 内容 |\n'),
          ),
          const VerticalDivider(width: 16, indent: 12, endIndent: 12),
          _ToolbarButton(
            icon: isOutlineVisible ? Icons.toc : Icons.toc_outlined,
            tooltip: '大纲',
            onPressed: () =>
                setState(() => isOutlineVisible = !isOutlineVisible),
          ),
          _ToolbarButton(
            icon: isPreviewVisible ? Icons.visibility : Icons.visibility_off,
            tooltip: '预览',
            onPressed: () =>
                setState(() => isPreviewVisible = !isPreviewVisible),
          ),
          _ToolbarButton(
            icon: isFullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
            tooltip: '全屏',
            onPressed: () => setState(() => isFullScreen = !isFullScreen),
          ),
          _ToolbarButton(
            icon: Icons.help_outline,
            tooltip: '语法提示',
            onPressed: _showSyntaxHints,
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewBlock(MarkdownBlock block, int index) {
    return MarkdownBlockWrapper(
      key: block.key,
      block: block,
      isHighlighted: _activeHighlightIndex == index,
      onJumpToSource: () => _jumpToEditorLine(block.startLine),
      onImageTap: (url) => _handleImageTap(url),
      onLinkTap: (url) => _handleMarkdownLinkTap(url),
      onCopyHtml: (styled) => _copyBlockAsHtml(block.content, styled),
      onCopyMarkdown: () => _copyBlockAsMarkdown(block.content),
      api: widget.api,
    );
  }

  List<MarkdownBlock> _splitMarkdownBlocks(String text) {
    final lines = text.split('\n');
    final blocks = <MarkdownBlock>[];

    if (lines.isEmpty) return [];

    // Link references and footnote definitions are document-scoped in the
    // Markdown parser. Keep such documents together so a definition after a
    // blank line can still resolve references in an earlier paragraph.
    if (RegExp(r'^\s*\[[^\]]+\]:', multiLine: true).hasMatch(text)) {
      return [MarkdownBlock(1, text)];
    }

    List<String> currentBlockLines = [];
    int blockStartLine = 1;
    String? codeFenceMarker;
    bool inCustomBlock = false;
    String customBlockName = '';
    bool inHideBlock = false;
    String hideBlockType = '';

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();

      // Keep both CommonMark fence forms (``` and ~~~) intact. The Markdown
      // package supports both, so the preview splitter must too.
      final fenceMatch = RegExp(r'^(`{3,}|~{3,})').firstMatch(trimmed);
      if (fenceMatch != null) {
        final marker = fenceMatch.group(1)!;
        final openingMarker = codeFenceMarker;
        final closesFence =
            openingMarker != null &&
            marker[0] == openingMarker[0] &&
            marker.length >= openingMarker.length;
        if (codeFenceMarker == null && currentBlockLines.isNotEmpty) {
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
          blockStartLine = i + 1;
        }
        currentBlockLines.add(line);
        if (codeFenceMarker == null) {
          codeFenceMarker = marker;
        } else if (closesFence) {
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
          blockStartLine = i + 2;
          codeFenceMarker = null;
        }
        continue;
      }

      if (codeFenceMarker != null) {
        currentBlockLines.add(line);
        continue;
      }

      // Handle custom block boundaries
      final customHeader = RegExp(
        r'^:::\s+([a-zA-Z0-9_-]+)(?:\s+\{[^}]*\})?\s*$',
      ).firstMatch(trimmed);
      if (customHeader != null || trimmed.startsWith('::: /')) {
        if (!inCustomBlock && !trimmed.startsWith('::: /')) {
          final name = customHeader?.group(1) ?? '';
          if (name.isNotEmpty) {
            if (currentBlockLines.isNotEmpty) {
              blocks.add(
                MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
              );
              currentBlockLines = [];
            }
            inCustomBlock = true;
            customBlockName = name;
            blockStartLine = i + 1;
            currentBlockLines.add(line);
            continue;
          }
        } else if (inCustomBlock && trimmed == '::: /$customBlockName') {
          currentBlockLines.add(line);
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
          blockStartLine = i + 2;
          inCustomBlock = false;
          customBlockName = '';
          continue;
        }
      }

      if (inCustomBlock) {
        currentBlockLines.add(line);
        continue;
      }

      // Handle hide block boundaries. Opening and closing tags may share a line
      // with the body (server-side HIDDEN_BLOCK_PATTERN is non-greedy and
      // DOTALL), so a single line can be a complete block. Treating every
      // opening tag as the start of a multi-line block swallowed everything
      // after it because the closing tag never stood alone on a line.
      final hideOpen = RegExp(
        r'^\[(hide-text|hide-attachment)\b(.*?)\]',
        caseSensitive: false,
      ).firstMatch(trimmed);
      if (hideOpen != null && !inHideBlock) {
        final type = hideOpen.group(1)!.toLowerCase();
        final closedOnSameLine = RegExp(
          '\\[\\s*/\\s*$type\\s*\\]',
          caseSensitive: false,
        ).hasMatch(trimmed.substring(hideOpen.end));

        if (currentBlockLines.isNotEmpty) {
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
        }
        blockStartLine = i + 1;
        currentBlockLines.add(line);

        if (closedOnSameLine) {
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
          blockStartLine = i + 2;
        } else {
          inHideBlock = true;
          hideBlockType = type;
        }
        continue;
      }

      if (inHideBlock) {
        currentBlockLines.add(line);
        if (RegExp(
          '\\[\\s*/\\s*$hideBlockType\\s*\\]',
          caseSensitive: false,
        ).hasMatch(trimmed)) {
          blocks.add(
            MarkdownBlock(blockStartLine, currentBlockLines.join('\n')),
          );
          currentBlockLines = [];
          blockStartLine = i + 2;
          inHideBlock = false;
          hideBlockType = '';
        }
        continue;
      }

      if (trimmed.isEmpty) {
        if (_blankLineBelongsToList(currentBlockLines, lines, i)) {
          currentBlockLines.add(line);
          continue;
        }
        if (currentBlockLines.isNotEmpty) {
          blocks.add(
            MarkdownBlock(
              blockStartLine,
              currentBlockLines.join('\n'),
              trailingEmptyLines: 1,
            ),
          );
          currentBlockLines = [];
        } else if (blocks.isNotEmpty) {
          final last = blocks.last;
          blocks[blocks.length - 1] = MarkdownBlock(
            last.startLine,
            last.content,
            trailingEmptyLines: last.trailingEmptyLines + 1,
            key: last.key,
          );
        }
        blockStartLine = i + 2;
      } else {
        if (currentBlockLines.isEmpty) blockStartLine = i + 1;
        currentBlockLines.add(line);
      }
    }

    if (currentBlockLines.isNotEmpty) {
      blocks.add(MarkdownBlock(blockStartLine, currentBlockLines.join('\n')));
    }

    return blocks;
  }

  bool _blankLineBelongsToList(
    List<String> currentBlockLines,
    List<String> lines,
    int blankLineIndex,
  ) {
    if (currentBlockLines.isEmpty || blankLineIndex + 1 >= lines.length) {
      return false;
    }
    final listMarker = RegExp(r'^(?:[-+*]|\d+[.)])\s+');
    if (!currentBlockLines.any(
      (line) => listMarker.hasMatch(line.trimLeft()),
    )) {
      return false;
    }

    final next = lines[blankLineIndex + 1];
    final nextTrimmed = next.trimLeft();
    return listMarker.hasMatch(nextTrimmed) ||
        next.startsWith('  ') ||
        next.startsWith('\t');
  }

  void _jumpToEditorLine(int line) {
    if (!_focusNode.hasFocus) _focusNode.requestFocus();

    const double lineHeight = 24.0; // font size 15 * 1.6 height
    final targetOffset = (line - 1) * lineHeight;

    _editorScrollController.animateTo(
      targetOffset.clamp(0.0, _editorScrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );

    final text = widget.controller.text;
    final lines = text.split('\n');
    int offset = 0;
    for (int i = 0; i < line - 1 && i < lines.length; i++) {
      offset += lines[i].length + 1;
    }

    widget.controller.selection = TextSelection.collapsed(offset: offset);
  }

  void _copyBlockAsHtml(String markdown, bool styled) {
    final htmlContent = md.markdownToHtml(
      markdown,
      extensionSet: markdownEditorExtensionSet(),
    );
    final finalHtml = styled
        ? '<div style="font-family: sans-serif; line-height: 1.6;">$htmlContent</div>'
        : htmlContent;

    Clipboard.setData(ClipboardData(text: finalHtml));
    AdminFeedback.showSnackBar(
      context,
      SnackBar(content: Text(styled ? '已复制带样式 HTML' : '已复制原始 HTML')),
    );
  }

  void _copyBlockAsMarkdown(String markdown) {
    Clipboard.setData(ClipboardData(text: markdown));
    AdminFeedback.showSnackBar(
      context,
      const SnackBar(content: Text('已复制 Markdown 源码')),
    );
  }

  Widget _buildOutlineSidebar({bool expanded = false}) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final sidebarBg = isDark
        ? theme.scaffoldBackgroundColor
        : const Color(0xFFF1F5F9);
    return Container(
      width: expanded ? double.infinity : 200,
      color: sidebarBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '文档大纲',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _outline.length,
              itemBuilder: (context, index) {
                final item = _outline[index];
                final level = !item.contains(' ')
                    ? item.length
                    : item.split(' ')[0].length;
                final text = item.replaceFirst(RegExp(r'^#+\s*'), '');
                return InkWell(
                  onTap: () => _scrollEditorToHeading(item),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      12 + (level - 1) * 12,
                      8,
                      12,
                      8,
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 13,
                        color: colorScheme.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                );
              },
            ),
          ),
          if (_blockStats.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '块统计 (Block Stats)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
              ).copyWith(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _blockStats.entries.map((e) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          e.key,
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${e.value}',
                            style: TextStyle(
                              fontSize: 11,
                              color: colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (_customBlocks.isNotEmpty) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                '内容区块配置',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _customBlocks.length,
                itemBuilder: (context, index) {
                  final block = _customBlocks[index];
                  final displayTitle =
                      block.title != null && block.title!.isNotEmpty
                      ? block.title!
                      : '区块 #${block.lineIndex + 1}';
                  Color badgeColor = isDark
                      ? const Color(0xFF60A5FA)
                      : const Color(0xFF1D4ED8);
                  if (block.level == 'quick') {
                    badgeColor = isDark
                        ? const Color(0xFF34D399)
                        : const Color(0xFF15803D);
                  }
                  if (block.level == 'detailed') {
                    badgeColor = isDark
                        ? const Color(0xFFC084FC)
                        : const Color(0xFF7E22CE);
                  }

                  return InkWell(
                    onTap: () => _editBlockAtLine(block.lineIndex),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: badgeColor.withValues(
                                          alpha: isDark ? 0.16 : 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: badgeColor.withValues(
                                            alpha: isDark ? 0.45 : 0.3,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        block.level,
                                        style: TextStyle(
                                          fontSize: 9,
                                          color: badgeColor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (block.group != null &&
                                        block.group!.isNotEmpty) ...[
                                      const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          block.group!,
                                          style: TextStyle(
                                            fontSize: 9,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  displayTitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: colorScheme.onSurface,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (block.exclude.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '屏蔽区域: ${block.exclude.join(',')}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: colorScheme.error,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.edit_outlined,
                            size: 14,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _editBlockAtLine(int lineIndex) {
    final text = widget.controller.text;
    final lines = text.split('\n');
    int offset = 0;
    for (int i = 0; i < lineIndex; i++) {
      if (i < lines.length) {
        offset += lines[i].length + 1;
      }
    }
    widget.controller.selection = TextSelection.collapsed(offset: offset);
    _insertOrEditCustomBlock();
  }
}

bool _isBlockquote(String content) {
  final trimmed = content.trim();
  if (trimmed.startsWith('>')) return true;
  final lines = content.trimRight().split('\n');
  return lines.isNotEmpty && lines.last.trimLeft().startsWith('>');
}

class MarkdownBlock {
  final int startLine;
  final String content;
  final int trailingEmptyLines;
  final GlobalKey key;

  MarkdownBlock(
    this.startLine,
    this.content, {
    this.trailingEmptyLines = 0,
    GlobalKey? key,
  }) : key = key ?? GlobalKey();
}

class MarkdownBlockWrapper extends StatefulWidget {
  final MarkdownBlock block;
  final bool isHighlighted;
  final VoidCallback onJumpToSource;
  final Function(String) onImageTap;
  final Function(String) onLinkTap;
  final Function(bool) onCopyHtml;
  final VoidCallback onCopyMarkdown;
  final AdminApiClient api;

  const MarkdownBlockWrapper({
    super.key,
    required this.block,
    required this.isHighlighted,
    required this.onJumpToSource,
    required this.onImageTap,
    required this.onLinkTap,
    required this.onCopyHtml,
    required this.onCopyMarkdown,
    required this.api,
  });

  @override
  State<MarkdownBlockWrapper> createState() => _MarkdownBlockWrapperState();
}

class _MarkdownBlockWrapperState extends State<MarkdownBlockWrapper>
    with SingleTickerProviderStateMixin {
  bool _isHovered = false;
  late AnimationController _flashController;
  late Animation<Color?> _flashAnimation;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _flashAnimation =
        ColorTween(
          begin: Colors.transparent,
          end: Colors.blue.withAlpha(80),
        ).animate(
          CurvedAnimation(parent: _flashController, curve: Curves.easeInOut),
        );

    if (widget.isHighlighted) {
      _flashController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(MarkdownBlockWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isHighlighted && !oldWidget.isHighlighted) {
      _flashController.repeat(reverse: true);
    } else if (!widget.isHighlighted && oldWidget.isHighlighted) {
      _flashController.stop();
      _flashController.animateTo(0);
    }
  }

  @override
  void dispose() {
    _flashController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onSecondaryTapDown: (details) =>
            _showContextMenu(context, details.globalPosition),
        child: AnimatedBuilder(
          animation: _flashAnimation,
          builder: (context, child) {
            final hoverColor = _isHovered
                ? Colors.blue.withAlpha(15)
                : Colors.transparent;
            final color = widget.isHighlighted
                ? _flashAnimation.value
                : hoverColor;

            final bool isBlockquote = _isBlockquote(widget.block.content);
            double bottomMargin = 0.0;
            if (isBlockquote) {
              if (widget.block.trailingEmptyLines > 0) {
                bottomMargin =
                    16.0 + (widget.block.trailingEmptyLines - 1) * 24.0;
              } else {
                bottomMargin = 16.0;
              }
            } else if (widget.block.trailingEmptyLines > 1) {
              bottomMargin = (widget.block.trailingEmptyLines - 1) * 24.0;
            }

            return Container(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
              margin: EdgeInsets.only(bottom: bottomMargin),
              padding: EdgeInsets.zero,
              child: child,
            );
          },
          child: MarkdownBody(
            data: widget.block.content,
            selectable: false,
            extensionSet: markdownEditorExtensionSet(),
            styleSheet: articlePreviewStyle(context),
            imageBuilder: (uri, title, alt) {
              final url = uri.toString();
              return GestureDetector(
                onTap: () => widget.onImageTap(url),
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 32),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 20,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _FriendlyNetworkImage(
                      url: url,
                      api: widget.api,
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          height: 200,
                          color: ArticlePreviewPalette.of(context).input,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                        loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
            onTapLink: (text, href, title) {
              if (href == null || href.isEmpty) {
                return;
              }
              widget.onLinkTap(href);
            },
            builders: markdownEditorBuilders(
              api: widget.api,
              onLinkTap: widget.onLinkTap,
              onImageTap: widget.onImageTap,
            ),
            paddingBuilders: markdownEditorPaddingBuilders(),
          ),
        ),
      ),
    );
  }

  void _showContextMenu(BuildContext context, Offset position) {
    final RenderBox overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(position.dx, position.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: <PopupMenuEntry<dynamic>>[
        PopupMenuItem(
          onTap: widget.onJumpToSource,
          child: Row(
            children: [
              Icon(
                Icons.code,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 12),
              const Text('跳转到源码行'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          onTap: () => widget.onCopyHtml(false),
          child: const Row(
            children: [
              Icon(Icons.html, size: 18),
              SizedBox(width: 12),
              Text('复制为 HTML'),
            ],
          ),
        ),
        PopupMenuItem(
          onTap: () => widget.onCopyHtml(true),
          child: const Row(
            children: [
              Icon(Icons.style, size: 18),
              SizedBox(width: 12),
              Text('复制为带样式 HTML'),
            ],
          ),
        ),
        PopupMenuItem(
          onTap: widget.onCopyMarkdown,
          child: const Row(
            children: [
              Icon(Icons.article_outlined, size: 18),
              SizedBox(width: 12),
              Text('复制为 Markdown 源码'),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  const _ToolbarButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
    );
  }
}

bool listEquals<T>(List<T>? a, List<T>? b) {
  if (a == null) return b == null;
  if (b == null || a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _StoreItemPickerDialog extends StatefulWidget {
  const _StoreItemPickerDialog({required this.api});

  final AdminApiClient api;

  @override
  State<_StoreItemPickerDialog> createState() => _StoreItemPickerDialogState();
}

class _StoreItemPickerDialogState extends State<_StoreItemPickerDialog> {
  List<StoreItem> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await widget.api.getStoreItems(page: 1, pageSize: 100);
      if (mounted) {
        setState(() {
          items = res.items;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => loading = false);
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('加载失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('选择商店物品'),
      content: SizedBox(
        width: 600,
        height: 400,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
            ? const Center(child: Text('无可用物品'))
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: const Icon(Icons.inventory_2),
                    title: Text(item.name),
                    subtitle: Text(
                      '${item.price} 积分 | 类型: ${item.type ?? "未知"}',
                    ),
                    onTap: () => Navigator.pop(context, item),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
      ],
    );
  }
}

class _BlockOutlineInfo {
  final int lineIndex;
  final String level;
  final String? group;
  final String? title;
  final List<String> exclude;
  final String rawLine;

  _BlockOutlineInfo(
    this.lineIndex,
    this.level,
    this.group,
    this.title,
    this.exclude,
    this.rawLine,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _BlockOutlineInfo &&
          runtimeType == other.runtimeType &&
          lineIndex == other.lineIndex &&
          level == other.level &&
          group == other.group &&
          title == other.title &&
          rawLine == other.rawLine &&
          listEquals(exclude, other.exclude);

  @override
  int get hashCode =>
      lineIndex.hashCode ^
      level.hashCode ^
      group.hashCode ^
      title.hashCode ^
      exclude.hashCode ^
      rawLine.hashCode;
}
