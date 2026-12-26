part of 'package:windblog_admin_flutter/main.dart';

class TextTemplatePreviewCache extends ChangeNotifier {
  TextTemplatePreviewCache._();

  static final Map<String, TextTemplatePreviewCache> _instances =
      <String, TextTemplatePreviewCache>{};

  static TextTemplatePreviewCache forApi(AdminApiClient api) {
    final key = api.normalizeBaseUrl(api.baseUrl);
    return _instances.putIfAbsent(key, TextTemplatePreviewCache._);
  }

  @visibleForTesting
  static void clearAllForTest() {
    for (final cache in _instances.values) {
      cache.dispose();
    }
    _instances.clear();
  }

  final Map<int, TextTemplateItem> _byId = <int, TextTemplateItem>{};
  final Map<String, TextTemplateItem> _bySlug = <String, TextTemplateItem>{};
  bool _loaded = false;
  bool _failed = false;
  Future<void>? _inFlight;

  bool get loaded => _loaded;
  bool get failed => _failed;

  List<TextTemplateItem> get items => _byId.values.toList();

  TextTemplateItem? resolve({int? id, String? slug}) {
    if (id != null && id > 0) {
      return _byId[id];
    }
    if (slug != null && slug.trim().isNotEmpty) {
      return _bySlug[slug.trim().toLowerCase()];
    }
    return null;
  }

  void upsert(TextTemplateItem item) {
    if (item.id <= 0) return;
    _bySlug.removeWhere((_, existing) => existing.id == item.id);
    _byId[item.id] = item;
    if (item.slug.trim().isNotEmpty) {
      _bySlug[item.slug.trim().toLowerCase()] = item;
    }
    _loaded = true;
    _failed = false;
    notifyListeners();
  }

  void replaceAll(Iterable<TextTemplateItem> templates) {
    _byId.clear();
    _bySlug.clear();
    for (final item in templates) {
      if (item.id <= 0) continue;
      _byId[item.id] = item;
      if (item.slug.trim().isNotEmpty) {
        _bySlug[item.slug.trim().toLowerCase()] = item;
      }
    }
    _loaded = true;
    _failed = false;
    notifyListeners();
  }

  void remove(int id) {
    _byId.remove(id);
    _bySlug.removeWhere((_, existing) => existing.id == id);
    notifyListeners();
  }

  Future<void> ensureLoaded(AdminApiClient api) {
    if (_loaded) return Future<void>.value();
    final existing = _inFlight;
    if (existing != null) return existing;
    return refresh(api);
  }

  Future<void> refresh(AdminApiClient api) {
    final existing = _inFlight;
    if (existing != null) return existing;

    final future = () async {
      try {
        final collected = <TextTemplateItem>[];
        var currentPage = 1;
        while (true) {
          final result = await api.listTextTemplates(
            page: currentPage,
            pageSize: 100,
          );
          collected.addAll(result.items);
          if (collected.length >= result.total || result.items.isEmpty) {
            break;
          }
          currentPage++;
          if (currentPage > 20) break;
        }
        replaceAll(collected);
      } catch (_) {
        _failed = true;
        notifyListeners();
      } finally {
        _inFlight = null;
      }
    }();
    _inFlight = future;
    return future;
  }
}

class TextTemplateEditorResult {
  const TextTemplateEditorResult({
    required this.template,
    required this.replaceSelection,
  });

  final TextTemplateItem template;
  final bool replaceSelection;
}

class TextTemplatePickerDialog extends StatefulWidget {
  const TextTemplatePickerDialog({super.key, required this.api});

  final AdminApiClient api;

  @override
  State<TextTemplatePickerDialog> createState() =>
      _TextTemplatePickerDialogState();
}

class _TextTemplatePickerDialogState extends State<TextTemplatePickerDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<TextTemplateItem> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.api.listTextTemplates(
        page: 1,
        pageSize: 100,
        keyword: _searchCtrl.text.trim(),
      );
      if (!mounted) return;
      final cache = TextTemplatePreviewCache.forApi(widget.api);
      for (final item in result.items) {
        cache.upsert(item);
      }
      setState(() {
        _items = result.items;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _load);
  }

  Future<void> _createTemplate() async {
    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) => TextTemplateEditorDialog(api: widget.api),
    );
    if (!mounted || result == null) return;
    await _load();
  }

  Future<void> _editTemplate(TextTemplateItem item) async {
    TextTemplateItem target = item;
    try {
      target = await widget.api.getTextTemplate(item.id);
    } catch (_) {}
    if (!mounted) return;
    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) =>
          TextTemplateEditorDialog(api: widget.api, template: target),
    );
    if (!mounted || result == null) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 580),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.snippet_folder_outlined,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    t(context, 'text_template_insert', fallback: '插入文本模板'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  FilledButton.tonalIcon(
                    onPressed: _createTemplate,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      t(context, 'text_template_create', fallback: '新建模板'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                onChanged: _onSearchChanged,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: '搜索名称、标识或内容',
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _load();
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                    ? Center(
                        child: Text(
                          _error!,
                          style: TextStyle(color: colorScheme.error),
                        ),
                      )
                    : _items.isEmpty
                    ? Center(
                        child: AdminStatusView.empty(
                          title: t(
                            context,
                            'text_template_empty',
                            fallback: '暂无文本模板',
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final snippet = item.content
                              .replaceAll(RegExp(r'\s+'), ' ')
                              .trim();
                          return Material(
                            color: colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => Navigator.of(context).pop(item),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  item.name,
                                                  style: theme
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: colorScheme
                                                      .surfaceContainerHighest,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  item.slug,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontFamily: 'monospace',
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              _TemplateRefCountBadge(
                                                count: item.referenceCount,
                                              ),
                                            ],
                                          ),
                                          if (snippet.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              snippet,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: t(
                                        context,
                                        'text_template_edit',
                                        fallback: '编辑模板',
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 18,
                                      ),
                                      onPressed: () => _editTemplate(item),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(t(context, 'cancel', fallback: '取消')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TextTemplateEditorDialog extends StatefulWidget {
  const TextTemplateEditorDialog({
    super.key,
    required this.api,
    this.template,
    this.initialContent,
    this.showReplaceOption = false,
  });

  final AdminApiClient api;
  final TextTemplateItem? template;
  final String? initialContent;
  final bool showReplaceOption;

  @override
  State<TextTemplateEditorDialog> createState() =>
      _TextTemplateEditorDialogState();
}

class _TextTemplateEditorDialogState extends State<TextTemplateEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _slugCtrl;
  late final TextEditingController _descCtrl;
  late final MarkdownSyntaxController _contentCtrl;
  bool _replaceSelection = true;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.template != null;

  @override
  void initState() {
    super.initState();
    final tpl = widget.template;
    _nameCtrl = TextEditingController(text: tpl?.name ?? '');
    _slugCtrl = TextEditingController(text: tpl?.slug ?? '');
    _descCtrl = TextEditingController(text: tpl?.description ?? '');
    _contentCtrl = MarkdownSyntaxController(
      text: tpl?.content ?? widget.initialContent ?? '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _descCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final content = _contentCtrl.text;
    if (name.isEmpty) {
      setState(() => _error = '模板名称不能为空');
      return;
    }
    if (content.trim().isEmpty) {
      setState(() => _error = '模板内容不能为空');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final cache = TextTemplatePreviewCache.forApi(widget.api);
      TextTemplateItem saved;
      int affectedPosts = 0;

      if (_isEditing) {
        final result = await widget.api.updateTextTemplate(
          id: widget.template!.id,
          name: name,
          slug: _slugCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          content: content,
        );
        saved = result.template;
        affectedPosts = result.affectedPostCount;
      } else {
        saved = await widget.api.createTextTemplate(
          name: name,
          slug: _slugCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          content: content,
        );
      }

      cache.upsert(saved);
      if (!mounted) return;
      final message = _isEditing && affectedPosts > 0
          ? '已保存，已同步 $affectedPosts 篇引用文章'
          : t(context, 'text_template_saved', fallback: '模板已保存');
      AdminFeedback.success(context, message);
      Navigator.of(context).pop(
        TextTemplateEditorResult(
          template: saved,
          replaceSelection: widget.showReplaceOption && _replaceSelection,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _saving = false;
      });
    }
  }

  Future<void> _openPost(TextTemplateReference ref) async {
    if (ref.postId <= 0) return;
    await openPostEditor(
      context: context,
      api: widget.api,
      postId: ref.postId,
      onAuthError: () {
        if (mounted) {
          AdminFeedback.error(
            context,
            t(context, 'token_expired', fallback: '登录已过期'),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final refs = widget.template?.references ?? const <TextTemplateReference>[];
    final size = MediaQuery.sizeOf(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: min(1040, size.width - 40),
          maxHeight: min(780, size.height - 40),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    _isEditing
                        ? Icons.edit_note_outlined
                        : Icons.bookmark_add_outlined,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isEditing
                        ? t(context, 'text_template_edit', fallback: '编辑模板')
                        : t(context, 'text_template_create', fallback: '新建模板'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        widget.template!.shortcode,
                        style: TextStyle(
                          fontSize: 12,
                          fontFamily: 'monospace',
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: t(
                          context,
                          'text_template_name',
                          fallback: '模板名称',
                        ),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _slugCtrl,
                      decoration: InputDecoration(
                        labelText: t(
                          context,
                          'text_template_slug',
                          fallback: '模板标识 (slug)',
                        ),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: _descCtrl,
                      decoration: InputDecoration(
                        labelText: t(
                          context,
                          'text_template_description',
                          fallback: '描述（可选）',
                        ),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              if (refs.isNotEmpty) ...[
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Icon(
                        Icons.link,
                        size: 16,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${refs.length} 篇引用：',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      for (final ref in refs) ...[
                        const SizedBox(width: 6),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            ref.occurrenceCount > 1
                                ? '${ref.postTitle} ×${ref.occurrenceCount}'
                                : ref.postTitle,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () => _openPost(ref),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: MarkdownPlusEditor(
                      controller: _contentCtrl,
                      api: widget.api,
                      allowTemplateActions: false,
                    ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: colorScheme.error, fontSize: 13),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  if (widget.showReplaceOption)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: _saving
                          ? null
                          : () => setState(
                              () => _replaceSelection = !_replaceSelection,
                            ),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: _replaceSelection,
                              onChanged: _saving
                                  ? null
                                  : (value) => setState(
                                      () => _replaceSelection = value ?? true,
                                    ),
                            ),
                            Text(
                              t(
                                context,
                                'text_template_replace_selection',
                                fallback: '用模板引用替换选中内容',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(t(context, 'cancel', fallback: '取消')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_outlined, size: 18),
                    label: Text(t(context, 'save', fallback: '保存')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TextTemplateReferencesDialog extends StatelessWidget {
  const TextTemplateReferencesDialog({
    super.key,
    required this.api,
    required this.template,
  });

  final AdminApiClient api;
  final TextTemplateItem template;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final refs = template.references;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.link, color: colorScheme.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${template.name} (${refs.length})',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        height: min(400.0, max(120.0, refs.length * 64.0 + 16)),
        child: refs.isEmpty
            ? Center(
                child: Text(
                  t(context, 'text_template_unreferenced', fallback: '未引用'),
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              )
            : ListView.separated(
                itemCount: refs.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final ref = refs[index];
                  return ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text(
                      ref.postTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      ref.postSlug,
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
                            '×${ref.occurrenceCount}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.open_in_new, size: 16),
                      ],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      unawaited(
                        openPostEditor(
                          context: context,
                          api: api,
                          postId: ref.postId,
                          onAuthError: () {
                            if (context.mounted) {
                              AdminFeedback.error(
                                context,
                                t(
                                  context,
                                  'token_expired',
                                  fallback: '登录已过期',
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t(context, 'close', fallback: '关闭')),
        ),
      ],
    );
  }
}

class _TemplateRefCountBadge extends StatelessWidget {
  const _TemplateRefCountBadge({required this.count, this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasRefs = count > 0;
    final bg = hasRefs
        ? colorScheme.primaryContainer
        : colorScheme.surfaceContainerHighest;
    final fg = hasRefs
        ? colorScheme.onPrimaryContainer
        : colorScheme.onSurfaceVariant;
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(hasRefs ? Icons.link : Icons.link_off, size: 12, color: fg),
          const SizedBox(width: 3),
          Text(
            hasRefs ? '$count' : '0',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return badge;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: badge,
    );
  }
}
