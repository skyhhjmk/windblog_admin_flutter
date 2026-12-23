part of 'package:windblog_admin_flutter/main.dart';

class MediaDetailDialog extends StatefulWidget {
  const MediaDetailDialog({
    super.key,
    required this.item,
    required this.api,
    this.onRetry,
    this.onScan,
    this.onVirusScan,
  });

  static Future<void> show(
    BuildContext context, {
    required MediaItem item,
    required AdminApiClient api,
    Future<void> Function(MediaItem)? onRetry,
    Future<void> Function()? onScan,
    Future<MediaItem?> Function(MediaItem)? onVirusScan,
  }) {
    return showDialog(
      context: context,
      builder: (context) => MediaDetailDialog(
        item: item,
        api: api,
        onRetry: onRetry,
        onScan: onScan,
        onVirusScan: onVirusScan,
      ),
    );
  }

  final MediaItem item;
  final AdminApiClient api;
  final Future<void> Function(MediaItem)? onRetry;
  final Future<void> Function()? onScan;
  final Future<MediaItem?> Function(MediaItem)? onVirusScan;

  @override
  State<MediaDetailDialog> createState() => _MediaDetailDialogState();
}

class _MediaDetailDialogState extends State<MediaDetailDialog> {
  bool _loadOriginal = false;
  late MediaItem _item;
  List<RegionRule> _regionRules = [];
  List<StorageClassItem> _storageClasses = [];
  bool _loadingRegions = false;
  bool _loadingStorageClasses = false;
  bool _virusScanning = false;
  List<String> _draftVisibilityRegions = [];
  List<String> _draftHiddenRegions = [];
  bool _savingRegionConstraints = false;

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _draftVisibilityRegions = List<String>.from(_item.visibilityRegions);
    _draftHiddenRegions = List<String>.from(_item.hiddenRegions);
    _loadOriginal = !_item.requiresManualOriginal;
    _loadRegionRules();
    _loadStorageClasses();
  }

  Future<void> _loadRegionRules() async {
    setState(() => _loadingRegions = true);
    try {
      final rules = await widget.api.listRegionRules();
      if (mounted) {
        setState(() {
          _regionRules = rules;
          _loadingRegions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRegions = false);
    }
  }

  Future<void> _loadStorageClasses() async {
    setState(() => _loadingStorageClasses = true);
    try {
      final storageClasses = await widget.api.listStorageClasses();
      if (mounted) {
        setState(() {
          _storageClasses = storageClasses;
          _loadingStorageClasses = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingStorageClasses = false);
    }
  }

  bool _sameRegionSelection(List<String> first, List<String> second) {
    final firstSet = first.toSet();
    final secondSet = second.toSet();
    if (firstSet.length != secondSet.length) return false;
    return firstSet.containsAll(secondSet);
  }

  /// Opens the post editor for a post that references this media item.
  Future<void> _openReferencedPost(MediaReference reference) async {
    if (reference.postId <= 0) return;
    await openPostEditor(
      context: context,
      api: widget.api,
      postId: reference.postId,
      onAuthError: () {
        if (mounted) {
          AdminFeedback.showSnackBar(
            context,
            SnackBar(content: Text(t(context, 'token_expired'))),
          );
        }
      },
    );
  }

  bool get _hasRegionConstraintChanges =>
      !_sameRegionSelection(_draftVisibilityRegions, _item.visibilityRegions) ||
      !_sameRegionSelection(_draftHiddenRegions, _item.hiddenRegions);

  void _toggleDraftRegion({
    required List<String> target,
    required String region,
    required bool selected,
  }) {
    setState(() {
      if (selected) {
        if (!target.contains(region)) {
          target.add(region);
        }
      } else {
        target.remove(region);
      }
    });
  }

  Future<void> _saveRegionConstraints() async {
    if (!_hasRegionConstraintChanges || _savingRegionConstraints) return;
    setState(() => _savingRegionConstraints = true);
    try {
      final updated = await widget.api.updateMedia(
        _item.id,
        visibilityRegions: List<String>.from(_draftVisibilityRegions),
        hiddenRegions: List<String>.from(_draftHiddenRegions),
      );
      if (!mounted) return;
      setState(() {
        _item = updated;
        _draftVisibilityRegions = List<String>.from(updated.visibilityRegions);
        _draftHiddenRegions = List<String>.from(updated.hiddenRegions);
      });
      AdminFeedback.success(
        context,
        t(context, 'region_constraint_update_success', fallback: '区域约束更新成功'),
      );
    } catch (error) {
      if (mounted) {
        AdminFeedback.error(
          context,
          '${t(context, 'region_constraint_update_failed', fallback: '区域约束更新失败')}: $error',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingRegionConstraints = false);
      }
    }
  }

  Future<void> _updateStorageSync({
    List<String>? syncStorageClasses,
    List<String>? skipStorageClasses,
  }) async {
    try {
      final updated = await widget.api.updateMedia(
        _item.id,
        syncStorageClasses: syncStorageClasses,
        skipStorageClasses: skipStorageClasses,
      );
      if (mounted) {
        setState(() {
          _item = updated;
        });
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text(
              t(
                context,
                'storage_class_sync_update_success',
                fallback: '存储类同步策略更新成功',
              ),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text('${t(context, 'update_failed')}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Uint8List? _imageBytes;
  bool _loadingImage = false;

  Future<void> _authorizePreview() async {
    if (_loadingImage) return;
    setState(() => _loadingImage = true);
    try {
      final result = await AdminStepUpAuthorization.runWithStepUp<Uint8List>(
        context,
        widget.api,
        title: t(context, 'authorize_image_preview'),
        proactivelyRequireStepUp: true,
        action: (step) => widget.api.previewProtectedImage(_item.id, step!),
      );
      if (mounted && result.completed) {
        setState(() => _imageBytes = result.value);
      }
    } catch (_) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text(t(context, 'media_image_load_failed'))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingImage = false);
    }
  }

  void _openFullScreen() {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => _MediaFullScreenPreview(
          url: _item.url,
          api: widget.api,
          bytes: _imageBytes,
        ),
      ),
    );
  }

  Future<void> _handleRetry() async {
    if (widget.onRetry == null) return;
    await widget.onRetry!(_item);
    // 重试后关闭弹窗，由页面刷新
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleScan() async {
    if (widget.onScan == null) return;
    await widget.onScan!();
    // 扫描后关闭弹窗，由页面刷新
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleVirusScan() async {
    if (widget.onVirusScan == null || _virusScanning) return;
    setState(() => _virusScanning = true);
    try {
      final updated = await widget.onVirusScan!(_item);
      if (mounted && updated != null) {
        setState(() => _item = updated);
      }
    } finally {
      if (mounted) {
        setState(() => _virusScanning = false);
      }
    }
  }

  String _formatBytes(int? bytes) {
    if (bytes == null) {
      return '-';
    }
    if (bytes < 1024) {
      return '$bytes B';
    }
    double kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(1)} KB';
    }
    double mb = kb / 1024;
    return '${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 1000,
        height: 700,
        color: Theme.of(context).colorScheme.surface,
        child: Row(
          children: [
            // 左侧预览区
            Expanded(flex: 3, child: _buildPreviewArea()),
            // 右侧侧边栏
            const VerticalDivider(width: 1, thickness: 1),
            SizedBox(width: 320, child: _buildSidebar()),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewArea() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      color: isDark
          ? theme.colorScheme.surfaceContainerLow
          : const Color(0xFFF8F9FA),
      child: Stack(
        children: [
          Center(child: _buildMediaWidget()),
          // 全屏按钮悬浮
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.small(
              heroTag: 'full_screen_btn',
              onPressed: _item.needsAuthorizedPreview && _imageBytes == null
                  ? null
                  : _openFullScreen,
              tooltip: t(context, 'full_screen'),
              child: const Icon(Icons.fullscreen),
            ),
          ),
          // 顶部关闭按钮
          Positioned(
            left: 16,
            top: 16,
            child: IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaWidget() {
    if (_item.isImage) {
      if (_item.needsAuthorizedPreview) {
        if (_loadingImage) return const CircularProgressIndicator();
        if (_imageBytes != null) return _privateImage(context, _imageBytes!);
        return FilledButton.icon(
          onPressed: _authorizePreview,
          icon: const Icon(Icons.lock_open_outlined),
          label: Text(t(context, 'authorize_image_preview')),
        );
      }
      if (_loadOriginal) {
        return _FriendlyNetworkImage(
          url: _item.url,
          api: widget.api,
          fit: BoxFit.contain,
        );
      }
      return _ProgressiveImage(
        previewUrl: _item.previewUrl,
        thumbnailUrl: _item.thumbnailUrl,
        fallbackUrl: _item.url,
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.contain,
        api: widget.api,
      );
    }

    if (_item.isVideo) {
      final mutedColor = Theme.of(context).colorScheme.onSurfaceVariant;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.play_circle_outline, size: 80, color: mutedColor),
          const SizedBox(height: 12),
          Text(t(context, 'video_file'), style: TextStyle(color: mutedColor)),
        ],
      );
    }

    if (_item.isAudio) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.audiotrack, size: 64, color: Colors.orange),
          const SizedBox(width: 16),
          Text(
            t(context, 'audio_file'),
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      );
    }

    return const Icon(Icons.insert_drive_file, size: 80, color: Colors.grey);
  }

  Widget _buildSidebar() {
    return Column(
      children: [
        // 侧边栏标题
        Container(
          padding: const EdgeInsets.all(16),
          alignment: Alignment.centerLeft,
          child: Text(
            t(context, 'metadata'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        const Divider(height: 1),
        // 内容滚动区
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoSection(),
                const SizedBox(height: 24),
                _buildVirusScanSection(),
                const SizedBox(height: 24),
                _buildVisibilityRegionsSection(),
                const SizedBox(height: 24),
                _buildHiddenRegionsSection(),
                const SizedBox(height: 12),
                _buildRegionConstraintSaveButton(),
                const SizedBox(height: 24),
                _buildStorageSyncSection(),
                const SizedBox(height: 24),
                _buildImportSection(),
                const SizedBox(height: 24),
                _buildReferencesSection(),
                const SizedBox(height: 24),
                _buildMetadataSection(),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        // 底部操作区
        if (widget.onScan != null)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _handleScan,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(t(context, 'rescan_references')),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildInfoSection() {
    final webpUrl = _getWebpUrl();
    final placeholderUrl = _getPlaceholderUrl();
    final coverUrl = _getCoverUrl();
    final originalSize = _formatBytes(_item.size);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSidebarRow(t(context, 'media_name'), _item.fileName),
        _buildSidebarRow(t(context, 'media_type'), _item.mimeType),
        _buildSidebarRow(t(context, 'media_size'), originalSize),
        const SizedBox(height: 4),
        const Divider(height: 1),
        const SizedBox(height: 12),
        Text(
          t(context, 'resource_urls'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        if (_item.needsAuthorizedPreview)
          Text(t(context, 'protected_image'))
        else if (_item.url.isNotEmpty)
          _buildUrlRow(
            label: t(context, 'original_url'),
            url: _item.url,
            sizeText: originalSize,
            badgeText: _item.isImage ? 'ORIGINAL' : null,
            badgeColor: Colors.blueGrey,
          ),
        if (webpUrl != null && webpUrl.isNotEmpty)
          _buildUrlRow(
            label: t(context, 'webp_variant_url'),
            url: webpUrl,
            sizeText: _getVariantSize('webp'),
            badgeText: 'WEBP',
            badgeColor: Colors.green,
          ),
        if (placeholderUrl != null && placeholderUrl.isNotEmpty)
          _buildUrlRow(
            label: t(context, 'placeholder_variant_url'),
            url: placeholderUrl,
            sizeText: _getVariantSize('placeholder'),
            badgeText: 'PREVIEW',
            badgeColor: Colors.amber.shade800,
          ),
        if (coverUrl != null && coverUrl.isNotEmpty)
          _buildUrlRow(
            label: t(context, 'cover_variant_url'),
            url: coverUrl,
            sizeText: _getVariantSize('cover'),
            badgeText: 'COVER',
            badgeColor: Colors.purple,
          ),
        if (_item.metadata['processingWarning'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                border: Border.all(color: Colors.amber.shade300),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Colors.amber.shade900,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _item.metadata['processingWarning'].toString(),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.amber.shade900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (!_item.needsAuthorizedPreview &&
            _item.requiresManualOriginal &&
            !_loadOriginal)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.tonal(
                onPressed: () => setState(() => _loadOriginal = true),
                child: Text(t(context, 'load_original_file')),
              ),
            ),
          ),
      ],
    );
  }

  String? _getWebpUrl() {
    final thumb = _item.thumbnailUrl?.trim();
    if (thumb != null && thumb.isNotEmpty) return thumb;
    final meta = _item.metadata['webpUrl']?.toString().trim();
    if (meta != null && meta.isNotEmpty) return meta;
    return null;
  }

  String? _getPlaceholderUrl() {
    final preview = _item.previewUrl?.trim();
    if (preview != null && preview.isNotEmpty) return preview;
    final meta = _item.metadata['placeholderUrl']?.toString().trim();
    if (meta != null && meta.isNotEmpty) return meta;
    return null;
  }

  String? _getCoverUrl() {
    final meta = _item.metadata['coverUrl']?.toString().trim();
    if (meta != null && meta.isNotEmpty) return meta;
    return null;
  }

  String? _getVariantSize(String variantKey) {
    for (final provider in _item.storageClasses.values) {
      if (provider is Map) {
        final variantData = provider[variantKey];
        if (variantData is Map) {
          final size = variantData['size'];
          if (size is num) {
            return _formatBytes(size.toInt());
          }
        }
      }
    }
    return null;
  }

  Widget _buildUrlRow({
    required String label,
    required String url,
    String? sizeText,
    String? badgeText,
    Color? badgeColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (sizeText != null && sizeText.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    sizeText,
                    style: TextStyle(
                      fontSize: 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
              if (badgeText != null && badgeText.isNotEmpty) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: (badgeColor ?? Colors.blue).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    badgeText,
                    style: TextStyle(
                      fontSize: 10,
                      color: badgeColor ?? Colors.blue.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: url));
                  AdminFeedback.showSnackBar(
                    context,
                    SnackBar(content: Text(t(context, 'copy_success'))),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.copy_rounded,
                        size: 14,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        t(context, 'copy_url'),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            url,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVirusScanSection() {
    final scannedAt = _item.virusScannedAt;
    final message = _item.virusScanMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'virus_scan_status'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        MediaVirusScanBadge(status: _item.virusScanStatus),
        if (scannedAt != null) ...[
          const SizedBox(height: 6),
          Text(
            '${t(context, 'virus_scan_last_checked')}: ${_formatVirusScanTime(scannedAt)}',
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
        if (message != null && message.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: mediaVirusScanStatusColor(context, _item.virusScanStatus),
            ),
          ),
        ],
        if (widget.onVirusScan != null) ...[
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _virusScanning ? null : _handleVirusScan,
              icon: _virusScanning
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.security, size: 18),
              label: Text(
                _virusScanning
                    ? t(context, 'virus_scan_scanning')
                    : t(context, 'virus_scan_manual'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _formatVirusScanTime(DateTime value) {
    return DateTimeFormatter.formatDateTime(
      context,
      value,
      includeSeconds: true,
    );
  }

  Widget _buildVisibilityRegionsSection() {
    return _buildRegionConstraintSelector(
      title: t(context, 'media_constraint_title', fallback: '可见性区域约束'),
      selectedRegions: _draftVisibilityRegions,
      selectedSummary: t(context, 'selected', fallback: '已选择'),
      emptySummary: t(context, 'visibility_regions_all', fallback: '全部区域可见'),
      clearLabel: t(
        context,
        'clear_all_visibility_restrictions',
        fallback: '清除所有可见限制',
      ),
      description: t(
        context,
        'visibility_regions_desc',
        fallback: '默认所有区域均可访问；选择后仅在匹配所选区域的访问环境下可见',
      ),
      onRegionChanged: (region, selected) => _toggleDraftRegion(
        target: _draftVisibilityRegions,
        region: region,
        selected: selected,
      ),
      onClear: () => setState(() => _draftVisibilityRegions.clear()),
    );
  }

  Widget _buildHiddenRegionsSection() {
    return _buildRegionConstraintSelector(
      title: t(context, 'invisible_regions', fallback: '不可见区域'),
      selectedRegions: _draftHiddenRegions,
      selectedSummary: t(context, 'excluded', fallback: '已排除'),
      emptySummary: t(context, 'no_excluded_regions', fallback: '未排除任何区域'),
      clearLabel: t(
        context,
        'clear_all_invisible_regions',
        fallback: '清除所有排除区域',
      ),
      description: t(
        context,
        'invisible_regions_desc',
        fallback: '不可见区域优先级高于可见区域；可见区域包含 Global 时，表示除不可见区域外均可访问',
      ),
      onRegionChanged: (region, selected) => _toggleDraftRegion(
        target: _draftHiddenRegions,
        region: region,
        selected: selected,
      ),
      onClear: () => setState(() => _draftHiddenRegions.clear()),
    );
  }

  Widget _buildRegionConstraintSelector({
    required String title,
    required List<String> selectedRegions,
    required String selectedSummary,
    required String emptySummary,
    required String clearLabel,
    required String description,
    required void Function(String region, bool selected) onRegionChanged,
    required VoidCallback onClear,
  }) {
    final availableRegions = _availableRegionCodes();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_loadingRegions)
          const LinearProgressIndicator()
        else if (availableRegions.isEmpty)
          Text(
            t(context, 'no_regions_available', fallback: '暂无可用区域'),
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  selectedRegions.isEmpty
                      ? emptySummary
                      : '$selectedSummary ${selectedRegions.length} 个区域',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
              TextButton(
                onPressed: selectedRegions.isEmpty ? null : onClear,
                child: Text(clearLabel),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: availableRegions.map((region) {
              final selected = selectedRegions.contains(region);
              return FilterChip(
                label: Text(BlogRegion.fromCode(region).displayName),
                selected: selected,
                onSelected: (value) => onRegionChanged(region, value),
                visualDensity: VisualDensity.compact,
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          description,
          style: const TextStyle(fontSize: 11, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildRegionConstraintSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: !_hasRegionConstraintChanges || _savingRegionConstraints
            ? null
            : _saveRegionConstraints,
        icon: _savingRegionConstraints
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save, size: 18),
        label: Text(
          _savingRegionConstraints
              ? t(context, 'saving', fallback: '保存中...')
              : t(context, 'save_region_constraints', fallback: '保存区域约束更改'),
        ),
      ),
    );
  }

  Widget _buildStorageSyncSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'storage_class_sync', fallback: '存储类同步'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (_loadingStorageClasses)
          const LinearProgressIndicator()
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(context, 'sync_to', fallback: '同步到'),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              _buildStorageClassChips(
                selectedNames: _item.syncStorageClasses,
                disabledNames: _item.skipStorageClasses,
                emptyText: t(
                  context,
                  'storage_sync_default_desc',
                  fallback: '默认同步所有启用的非主存储类',
                ),
                onChanged: (names) =>
                    _updateStorageSync(syncStorageClasses: names),
              ),
              const SizedBox(height: 12),
              Text(
                t(context, 'do_not_sync_to', fallback: '不同步到'),
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 4),
              _buildStorageClassChips(
                selectedNames: _item.skipStorageClasses,
                disabledNames: const [],
                emptyText: t(
                  context,
                  'no_excluded_storage_classes',
                  fallback: '未排除存储类',
                ),
                onChanged: (names) =>
                    _updateStorageSync(skipStorageClasses: names),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildStorageClassChips({
    required List<String> selectedNames,
    required List<String> disabledNames,
    required String emptyText,
    required Future<void> Function(List<String>) onChanged,
  }) {
    if (_storageClasses.isEmpty) {
      return Text(
        emptyText,
        style: const TextStyle(fontSize: 11, color: Colors.grey),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: _storageClasses.map((storageClass) {
        final selected = selectedNames.contains(storageClass.name);
        final disabled =
            storageClass.isPrimary || disabledNames.contains(storageClass.name);
        return FilterChip(
          label: Text(storageClass.displayName),
          selected: selected,
          onSelected: disabled
              ? null
              : (value) {
                  final newNames = List<String>.from(selectedNames);
                  if (value) {
                    newNames.add(storageClass.name);
                  } else {
                    newNames.remove(storageClass.name);
                  }
                  onChanged(newNames);
                },
        );
      }).toList(),
    );
  }

  List<String> _availableRegionCodes() {
    final regionCodes = <String>[];
    for (final region in BlogRegion.values) {
      regionCodes.add(region.code);
    }
    for (final rule in _regionRules) {
      if (!regionCodes.contains(rule.region)) {
        regionCodes.add(rule.region);
      }
    }
    return regionCodes;
  }

  Widget _buildImportSection() {
    bool isFailed = _isImportFailed();
    if (!isFailed) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'import_info'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        _buildSidebarRow(
          t(context, 'source_url'),
          _getSourceUrl(),
          isSelectable: true,
        ),
        _buildSidebarRow(
          t(context, 'failure_reason'),
          _getImportError(),
          isColorRed: true,
        ),
        _buildSidebarRow(
          t(context, 'last_retry_at'),
          _getMetadataValue('lastRetryAt'),
        ),
        const SizedBox(height: 8),
        if (widget.onRetry != null)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _handleRetry,
              icon: const Icon(Icons.replay),
              label: Text(t(context, 'retry')),
            ),
          ),
      ],
    );
  }

  Widget _buildReferencesSection() {
    if (_item.references.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t(context, 'references'),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            t(context, 'none'),
            style: const TextStyle(color: Colors.black45, fontSize: 13),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'references'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ..._item.references.map(
          (ref) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _openReferencedPost(ref),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.1)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.article_outlined,
                      size: 16,
                      color: Colors.blue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        ref.postTitle,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.blueAccent,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetadataSection() {
    if (_item.metadata.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(context, 'all_metadata'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
                : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Column(
            children: _item.metadata.entries.map((e) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${e.key}: ',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${e.value}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildSidebarRow(
    String label,
    String value, {
    bool isSelectable = false,
    bool isColorRed = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 2),
          if (isSelectable)
            SelectableText(
              value,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            )
          else
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: isColorRed
                    ? Colors.red
                    : Theme.of(context).colorScheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }

  bool _isImportFailed() {
    Object? status = _item.metadata['importStatus'];
    if (status == null) {
      return false;
    }
    return status.toString() == 'failed';
  }

  String _getSourceUrl() {
    Object? sourceUrl = _item.metadata['sourceUrl'];
    if (sourceUrl == null) {
      return _item.url;
    }
    String urlText = sourceUrl.toString();
    if (urlText.isEmpty || urlText == 'null') {
      return _item.url;
    }
    return urlText;
  }

  String _getImportError() {
    Object? error = _item.metadata['importError'];
    if (error == null) {
      return t(context, 'unknown_error');
    }
    String errorText = error.toString();
    if (errorText.isEmpty || errorText == 'null') {
      return t(context, 'unknown_error');
    }
    return errorText;
  }

  String _getMetadataValue(String key) {
    Object? val = _item.metadata[key];
    if (val == null) {
      return '-';
    }
    return val.toString();
  }
}

Widget _privateImage(BuildContext context, Uint8List bytes) => Image.memory(
  bytes,
  fit: BoxFit.contain,
  errorBuilder: (context, error, stack) =>
      _mediaImageError(context, invalidUrl: false),
);

class _MediaFullScreenPreview extends StatelessWidget {
  const _MediaFullScreenPreview({
    required this.url,
    required this.api,
    this.bytes,
  });

  final Uint8List? bytes;

  final String url;
  final AdminApiClient api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.1,
              maxScale: 5.0,
              child: bytes != null
                  ? _privateImage(context, bytes!)
                  : _FriendlyNetworkImage(
                      url: url,
                      api: api,
                      fit: BoxFit.contain,
                      width: double.infinity,
                      height: double.infinity,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                : null,
                            color: Colors.white,
                          ),
                        );
                      },
                    ),
            ),
          ),
          Positioned(
            top: 40,
            right: 20,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.black45,
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
