part of 'package:windblog_admin_flutter/main.dart';

class TextTemplatesPage extends StatefulWidget {
  const TextTemplatesPage({
    super.key,
    required this.api,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<TextTemplatesPage> createState() => _TextTemplatesPageState();
}

class _TextTemplatesPageState extends State<TextTemplatesPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  String _filter = 'all';
  int _page = 1;
  static const int _pageSize = 24;

  bool _loading = true;
  bool _scanning = false;
  TextTemplateListResult? _result;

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

  Future<void> _load({int? targetPage}) async {
    final requestedPage = targetPage ?? _page;
    setState(() {
      _loading = true;
      _page = requestedPage;
    });
    final res = await AdminRequestRunner.run<TextTemplateListResult>(
      context: context,
      mounted: mounted,
      onAuthError: widget.onAuthError,
      task: () => widget.api.listTextTemplates(
        page: requestedPage,
        pageSize: _pageSize,
        keyword: _searchCtrl.text.trim(),
        filter: _filter,
      ),
      errorMessageBuilder: (error) => '加载失败: $error',
    );
    if (!mounted) return;
    if (res != null) {
      final cache = TextTemplatePreviewCache.forApi(widget.api);
      for (final item in res.items) {
        cache.upsert(item);
      }
    }
    setState(() {
      if (res != null) _result = res;
      _loading = false;
    });
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      _load(targetPage: 1);
    });
  }

  Future<void> _changeFilter(String filter) async {
    if (_filter == filter) return;
    setState(() => _filter = filter);
    await _load(targetPage: 1);
  }

  Future<void> _createTemplate() async {
    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) => TextTemplateEditorDialog(api: widget.api),
    );
    if (!mounted || result == null) return;
    await _load(targetPage: 1);
  }

  Future<void> _editTemplate(TextTemplateItem item) async {
    TextTemplateItem target = item;
    final detail = await AdminRequestRunner.run<TextTemplateItem>(
      context: context,
      mounted: mounted,
      onAuthError: widget.onAuthError,
      task: () => widget.api.getTextTemplate(item.id),
      errorMessageBuilder: (error) => '加载失败: $error',
    );
    if (detail != null) target = detail;
    if (!mounted) return;
    final result = await showDialog<TextTemplateEditorResult>(
      context: context,
      builder: (_) =>
          TextTemplateEditorDialog(api: widget.api, template: target),
    );
    if (!mounted || result == null) return;
    await _load();
  }

  Future<void> _openReferences(TextTemplateItem item) async {
    TextTemplateItem target = item;
    final detail = await AdminRequestRunner.run<TextTemplateItem>(
      context: context,
      mounted: mounted,
      onAuthError: widget.onAuthError,
      task: () => widget.api.getTextTemplate(item.id),
      errorMessageBuilder: (error) => '加载失败: $error',
    );
    if (detail != null) target = detail;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) =>
          TextTemplateReferencesDialog(api: widget.api, template: target),
    );
  }

  Future<void> _deleteTemplate(TextTemplateItem item) async {
    final hasRefs = item.referenceCount > 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          t(dialogContext, 'text_template_delete_confirm', fallback: '确认删除模板'),
        ),
        content: Text(
          hasRefs
              ? '「${item.name}」正被 ${item.referenceCount} 篇文章引用，删除后这些引用处将为空。'
              : '确定删除「${item.name}」？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t(dialogContext, 'cancel', fallback: '取消')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              hasRefs
                  ? t(
                      dialogContext,
                      'text_template_force_delete',
                      fallback: '强制删除',
                    )
                  : t(dialogContext, 'delete', fallback: '删除'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await AdminRequestRunner.runVoid(
      context: context,
      mounted: mounted,
      onAuthError: widget.onAuthError,
      task: () async {
        await widget.api.deleteTextTemplate(item.id, force: hasRefs);
        TextTemplatePreviewCache.forApi(widget.api).remove(item.id);
      },
      errorMessageBuilder: (error) => '删除失败: $error',
    );
    if (!mounted) return;
    AdminFeedback.success(
      context,
      t(context, 'text_template_deleted', fallback: '模板已删除'),
    );
    await _load();
  }

  Future<void> _scanReferences() async {
    setState(() => _scanning = true);
    final scan = await AdminRequestRunner.run<TextTemplateScanResult>(
      context: context,
      mounted: mounted,
      onAuthError: widget.onAuthError,
      task: widget.api.scanTextTemplates,
      errorMessageBuilder: (error) => '重建失败: $error',
    );
    if (!mounted) return;
    setState(() => _scanning = false);
    if (scan != null) {
      AdminFeedback.success(
        context,
        '已扫描 ${scan.postsScanned} 篇文章，建立 ${scan.referencesCreated} 条引用，未引用 ${scan.unreferenced} 个',
      );
      await _load();
    }
  }

  void _copyShortcode(TextTemplateItem item) {
    Clipboard.setData(ClipboardData(text: item.shortcode));
    AdminFeedback.success(
      context,
      t(context, 'text_template_shortcode_copied', fallback: '短代码已复制'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final items = result?.items ?? const <TextTemplateItem>[];
    final total = result?.total ?? 0;
    final totalPages = max(1, (total / _pageSize).ceil());
    final allCount = result?.totalTemplates ?? 0;
    final refCount = result?.referencedTemplates ?? 0;
    final unrefCount = result?.unreferencedTemplates ?? 0;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 18),
                    hintText: '搜索模板名称、标识或内容',
                    isDense: true,
                    border: const OutlineInputBorder(),
                    suffixIcon: _searchCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _load(targetPage: 1);
                            },
                          ),
                  ),
                ),
              ),
              ChoiceChip(
                label: Text(
                  '${t(context, 'text_template_filter_all', fallback: '全部')} ($allCount)',
                ),
                selected: _filter == 'all',
                onSelected: (_) => _changeFilter('all'),
              ),
              ChoiceChip(
                label: Text(
                  '${t(context, 'text_template_filter_referenced', fallback: '已引用')} ($refCount)',
                ),
                selected: _filter == 'referenced',
                onSelected: (_) => _changeFilter('referenced'),
              ),
              ChoiceChip(
                label: Text(
                  '${t(context, 'text_template_filter_unreferenced', fallback: '未引用')} ($unrefCount)',
                ),
                selected: _filter == 'unreferenced',
                onSelected: (_) => _changeFilter('unreferenced'),
              ),
              OutlinedButton.icon(
                onPressed: _scanning ? null : _scanReferences,
                icon: _scanning
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync, size: 18),
                label: Text(
                  t(context, 'text_template_rebuild_refs', fallback: '重建引用统计'),
                ),
              ),
              FilledButton.icon(
                onPressed: _createTemplate,
                icon: const Icon(Icons.add, size: 18),
                label: Text(
                  t(context, 'text_template_create', fallback: '新建模板'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _loading && result == null
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? Center(
                    child: AdminStatusView.empty(
                      title: t(
                        context,
                        'text_template_empty',
                        fallback: '暂无文本模板',
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      var columns = 3;
                      if (constraints.maxWidth < 680) {
                        columns = 1;
                      } else if (constraints.maxWidth < 1100) {
                        columns = 2;
                      }
                      return GridView.builder(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: 196,
                        ),
                        itemCount: items.length,
                        itemBuilder: (context, index) =>
                            _buildCard(context, items[index]),
                      );
                    },
                  ),
          ),
          if (total > _pageSize) ...[
            const SizedBox(height: 12),
            PaginationBar(
              currentPage: _page,
              totalPages: totalPages,
              totalItems: total,
              onPageChanged: (newPage) => _load(targetPage: newPage),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCard(BuildContext context, TextTemplateItem item) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final snippet = item.content.replaceAll(RegExp(r'\s+'), ' ').trim();
    final updatedLabel = item.updatedAt == null
        ? ''
        : DateTimeFormatter.formatDateTime(context, item.updatedAt!);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _editTemplate(item),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _TemplateRefCountBadge(
                    count: item.referenceCount,
                    onTap: () => _openReferences(item),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(4),
                    onTap: () => _copyShortcode(item),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.shortcode,
                            style: TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.copy,
                            size: 11,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      item.slug,
                      style: TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        color: colorScheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  snippet,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ),
              const Divider(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      updatedLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: t(
                      context,
                      'text_template_references',
                      fallback: '引用文章',
                    ),
                    icon: const Icon(Icons.link, size: 17),
                    onPressed: () => _openReferences(item),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: t(context, 'text_template_edit', fallback: '编辑模板'),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    onPressed: () => _editTemplate(item),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: t(context, 'delete', fallback: '删除'),
                    icon: Icon(
                      Icons.delete_outline,
                      size: 17,
                      color: colorScheme.error,
                    ),
                    onPressed: () => _deleteTemplate(item),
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
