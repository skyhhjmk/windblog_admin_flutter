part of 'package:windblog_admin_flutter/main.dart';

class TaxonomyOption {
  const TaxonomyOption({
    required this.id,
    required this.label,
    this.subtitle,
    this.searchTerms = const <String>[],
    this.count = 0,
    this.depth = 0,
  });

  final int id;
  final String label;
  final String? subtitle;
  final List<String> searchTerms;
  final int count;
  final int depth;

  bool matchesExact(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    if (label.trim().toLowerCase() == normalized) return true;
    for (final term in searchTerms) {
      if (term.trim().toLowerCase() == normalized) return true;
    }
    return false;
  }

  int matchScore(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return 0;
    final lowerLabel = label.trim().toLowerCase();
    if (lowerLabel == normalized) return 4;
    if (lowerLabel.startsWith(normalized)) return 3;
    if (lowerLabel.contains(normalized)) return 2;
    for (final term in searchTerms) {
      final lowerTerm = term.trim().toLowerCase();
      if (lowerTerm == normalized) return 3;
      if (lowerTerm.startsWith(normalized)) return 2;
      if (lowerTerm.contains(normalized)) return 1;
    }
    if (subtitle != null && subtitle!.toLowerCase().contains(normalized)) {
      return 1;
    }
    return -1;
  }
}

/// Inline searchable & creatable multi-select picker.
///
/// Renders its candidate list inside a bounded inline container so it never
/// spawns a floating native dropdown overlay that occludes the editor.
class TaxonomyMultiPicker extends StatefulWidget {
  const TaxonomyMultiPicker({
    super.key,
    required this.options,
    required this.selectedIds,
    required this.searchHint,
    required this.onChanged,
    required this.onCreate,
    this.highlightFirstAsPrimary = false,
    this.sortByCountWhenIdle = false,
    this.itemIcon = Icons.label_outline,
    this.missingLabelBuilder,
  });

  final List<TaxonomyOption> options;
  final List<int> selectedIds;
  final String searchHint;
  final ValueChanged<List<int>> onChanged;
  final Future<TaxonomyOption?> Function(String name) onCreate;
  final bool highlightFirstAsPrimary;
  final bool sortByCountWhenIdle;
  final IconData itemIcon;
  final String Function(int id)? missingLabelBuilder;

  @override
  State<TaxonomyMultiPicker> createState() => _TaxonomyMultiPickerState();
}

class _TaxonomyMultiPickerState extends State<TaxonomyMultiPicker> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _listScrollCtrl = ScrollController();
  bool _expanded = false;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    _searchCtrl.dispose();
    _listScrollCtrl.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus && !_expanded && mounted) {
      setState(() => _expanded = true);
    }
  }

  TaxonomyOption? _findById(int id) {
    for (final option in widget.options) {
      if (option.id == id) return option;
    }
    return null;
  }

  TaxonomyOption? _findExactMatch(String query) {
    for (final option in widget.options) {
      if (option.matchesExact(query)) return option;
    }
    return null;
  }

  List<TaxonomyOption> _filteredOptions(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (!widget.sortByCountWhenIdle) {
        return widget.options;
      }
      final sorted = List<TaxonomyOption>.from(widget.options);
      sorted.sort((a, b) {
        final byCount = b.count.compareTo(a.count);
        if (byCount != 0) return byCount;
        return a.label.compareTo(b.label);
      });
      return sorted;
    }

    final scored = <(TaxonomyOption, int)>[];
    for (final option in widget.options) {
      final score = option.matchScore(trimmed);
      if (score >= 0) {
        scored.add((option, score));
      }
    }
    scored.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      if (byScore != 0) return byScore;
      final byCount = b.$1.count.compareTo(a.$1.count);
      if (byCount != 0) return byCount;
      return a.$1.label.compareTo(b.$1.label);
    });
    return scored.map((entry) => entry.$1).toList();
  }

  void _toggleOption(int id) {
    final next = List<int>.from(widget.selectedIds);
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    widget.onChanged(next);
  }

  void _removeOption(int id) {
    if (!widget.selectedIds.contains(id)) return;
    final next = widget.selectedIds.where((item) => item != id).toList();
    widget.onChanged(next);
  }

  Future<void> _handleSubmit(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || _creating) return;

    final exact = _findExactMatch(trimmed);
    if (exact != null) {
      if (!widget.selectedIds.contains(exact.id)) {
        widget.onChanged([...widget.selectedIds, exact.id]);
      }
      _searchCtrl.clear();
      setState(() {});
      _focusNode.requestFocus();
      return;
    }

    await _handleCreate(trimmed);
  }

  Future<void> _handleCreate(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || _creating) return;
    setState(() => _creating = true);
    try {
      final created = await widget.onCreate(trimmed);
      if (!mounted) return;
      if (created != null) {
        _searchCtrl.clear();
        if (!widget.selectedIds.contains(created.id)) {
          widget.onChanged([...widget.selectedIds, created.id]);
        }
        _focusNode.requestFocus();
      }
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final query = _searchCtrl.text;
    final trimmed = query.trim();
    final showPanel = _expanded || trimmed.isNotEmpty;
    final filtered = showPanel
        ? _filteredOptions(trimmed)
        : const <TaxonomyOption>[];
    final showCreateRow =
        showPanel && trimmed.isNotEmpty && _findExactMatch(trimmed) == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.selectedIds.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < widget.selectedIds.length; i++)
                _buildSelectedChip(context, widget.selectedIds[i], i == 0),
            ],
          ),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: _searchCtrl,
          focusNode: _focusNode,
          textInputAction: TextInputAction.done,
          onChanged: (_) {
            if (!_expanded) {
              _expanded = true;
            }
            setState(() {});
          },
          onSubmitted: _handleSubmit,
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.searchHint,
            hintStyle: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 9,
            ),
            prefixIcon: Icon(
              Icons.search,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 34,
              minHeight: 34,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_creating)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                else if (query.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  ),
                IconButton(
                  icon: Icon(
                    showPanel
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    size: 18,
                  ),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 28,
                    minHeight: 28,
                  ),
                  padding: EdgeInsets.zero,
                  onPressed: () {
                    setState(() {
                      _expanded = !showPanel;
                    });
                    if (!_expanded) {
                      _focusNode.unfocus();
                    }
                  },
                ),
              ],
            ),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 32,
              minHeight: 32,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !showPanel
              ? const SizedBox.shrink()
              : Container(
                  margin: const EdgeInsets.only(top: 6),
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLowest,
                    border: Border.all(color: colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Scrollbar(
                    controller: _listScrollCtrl,
                    thumbVisibility: filtered.length > 5,
                    child: ListView(
                      controller: _listScrollCtrl,
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      children: [
                        if (showCreateRow)
                          _buildCreateRow(context, trimmed),
                        if (filtered.isEmpty && !showCreateRow)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Text(
                              t(
                                context,
                                'no_matching_items',
                                fallback: '无匹配项',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        for (final option in filtered)
                          _buildOptionRow(context, option),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildSelectedChip(BuildContext context, int id, bool isFirst) {
    final colorScheme = Theme.of(context).colorScheme;
    final option = _findById(id);
    final label =
        option?.label ??
        widget.missingLabelBuilder?.call(id) ??
        '#$id';
    final isPrimary =
        widget.highlightFirstAsPrimary &&
        isFirst &&
        widget.selectedIds.length > 1;

    return Container(
      padding: const EdgeInsets.only(left: 8, right: 4, top: 3, bottom: 3),
      decoration: BoxDecoration(
        color: isPrimary
            ? colorScheme.primaryContainer
            : colorScheme.secondaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
        border: isPrimary
            ? Border.all(color: colorScheme.primary.withValues(alpha: 0.35))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isPrimary) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                t(context, 'primary_category_badge', fallback: '主'),
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onPrimary,
                ),
              ),
            ),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                color: isPrimary
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSecondaryContainer,
              ),
            ),
          ),
          const SizedBox(width: 2),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _removeOption(id),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.close,
                size: 13,
                color: isPrimary
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateRow(BuildContext context, String name) {
    final colorScheme = Theme.of(context).colorScheme;
    final createLabel = t(context, 'create_item_action', fallback: '创建');
    return InkWell(
      onTap: _creating ? null : () => _handleCreate(name),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: colorScheme.primaryContainer.withValues(alpha: 0.25),
        child: Row(
          children: [
            _creating
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    Icons.add_circle_outline,
                    size: 16,
                    color: colorScheme.primary,
                  ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$createLabel「$name」',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'Enter',
                style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'monospace',
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionRow(BuildContext context, TaxonomyOption option) {
    final colorScheme = Theme.of(context).colorScheme;
    final selected = widget.selectedIds.contains(option.id);
    final indent = (option.depth.clamp(0, 6)) * 12.0;

    return InkWell(
      onTap: () => _toggleOption(option.id),
      child: Container(
        padding: EdgeInsets.only(
          left: 10 + indent,
          right: 10,
          top: 7,
          bottom: 7,
        ),
        color: selected
            ? colorScheme.primaryContainer.withValues(alpha: 0.35)
            : null,
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.check_box
                  : Icons.check_box_outline_blank,
              size: 16,
              color: selected
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.normal,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (option.subtitle != null &&
                      option.subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        option.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (option.count > 0) ...[
              const SizedBox(width: 6),
              Text(
                '${option.count}',
                style: TextStyle(
                  fontSize: 11,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
