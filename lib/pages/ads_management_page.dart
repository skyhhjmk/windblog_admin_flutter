part of 'package:windblog_admin_flutter/main.dart';

class AdsManagementPage extends StatefulWidget {
  const AdsManagementPage({
    super.key,
    required this.api,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<AdsManagementPage> createState() => _AdsManagementPageState();
}

class _AdsManagementPageState extends State<AdsManagementPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  bool _loading = true;
  String? _error;

  List<AdItem> _ads = const [];
  List<AdPlacement> _placements = const [];
  SystemSetting? _adsenseSetting;

  String _keyword = '';
  String _creativeFilter = 'ALL';
  final _searchController = TextEditingController();

  String? _selectedSlotKey;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.listAds(
          keyword: _keyword.isEmpty ? null : _keyword,
          creativeType: _creativeFilter == 'ALL' ? null : _creativeFilter,
        ),
        widget.api.listAdPlacements(),
        widget.api.listSystemSettings(),
      ]);
      if (!mounted) return;
      final ads = results[0] as List<AdItem>;
      final placements = results[1] as List<AdPlacement>;
      final settings = results[2] as List<SystemSetting>;
      SystemSetting? adsense;
      for (final s in settings) {
        if (s.configKey == 'google_adsense') {
          adsense = s;
          break;
        }
      }
      setState(() {
        _ads = ads;
        _placements = placements;
        _adsenseSetting = adsense;
        if (_selectedSlotKey == null && placements.isNotEmpty) {
          _selectedSlotKey = placements.first.slotKey;
        }
        _loading = false;
      });
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Map<String, int> _computeAdSenseSlotCounts() {
    final map = <String, int>{};
    final raw = _adsenseSetting?.configValue['blocks'];
    try {
      final decoded = raw is String
          ? jsonDecode(raw.isEmpty ? '[]' : raw)
          : raw;
      if (decoded is List) {
        for (final item in decoded) {
          if (item is Map && item['enabled'] != false) {
            final placement = item['placement']?.toString() ?? 'content_top';
            map[placement] = (map[placement] ?? 0) + 1;
          }
        }
      }
    } catch (_) {}
    return map;
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    AdminFeedback.showSnackBar(
      context,
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  Future<void> _openQuickAddDialog() async {
    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _QuickAddAdDialog(api: widget.api),
    );
    if (created == true && mounted) {
      _notify('已通过一键推广解析创建广告素材');
      await _loadAll();
    }
  }

  Future<void> _openAdEditorDialog({AdItem? existing}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          _AdCreativeDialog(api: widget.api, existing: existing),
    );
    if (saved == true && mounted) {
      _notify(existing == null ? '广告素材已创建' : '广告素材已更新');
      await _loadAll();
    }
  }

  Future<void> _toggleAdEnabled(AdItem ad, bool enabled) async {
    try {
      await widget.api.updateAd(ad.id, {
        'title': ad.title,
        'description': ad.description,
        'creativeType': ad.creativeType,
        'imageUrl': ad.imageUrl,
        'mediaId': ad.mediaId,
        'targetUrl': ad.targetUrl,
        'badgeText': ad.badgeText,
        'ctaText': ad.ctaText,
        'openInNewTab': ad.openInNewTab,
        'enabled': enabled,
        'startsAt': ad.startsAt?.toUtc().toIso8601String(),
        'endsAt': ad.endsAt?.toUtc().toIso8601String(),
        'rawPromoText': ad.rawPromoText,
      });
      await _loadAll();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      _notify('切换状态失败: $e', isError: true);
    }
  }

  Future<void> _deleteAd(AdItem ad) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除广告素材'),
        content: Text('确定删除广告「${ad.title}」吗？它也将从已绑定的广告位中移除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.api.deleteAd(ad.id);
      if (!mounted) return;
      _notify('已删除广告素材');
      await _loadAll();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      _notify('删除失败: $e', isError: true);
    }
  }

  Future<void> _saveAdSenseDelivery(Map<String, dynamic> updatedValues) async {
    final setting = _adsenseSetting;
    if (setting == null) return;
    try {
      final outcome =
          await AdminStepUpAuthorization.runWithStepUp<SystemSetting>(
            context,
            widget.api,
            title: '确认更新 Google AdSense 投放配置',
            proactivelyRequireStepUp: false,
            action: (stepUpToken) => widget.api.updateSystemSetting(
              setting.configKey,
              updatedValues,
              reason: '在广告管理模块更新 Google AdSense 投放配置',
              stepUpToken: stepUpToken,
            ),
          );
      if (!outcome.completed || !mounted) return;
      _notify('Google AdSense 投放配置已保存');
      await _loadAll();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      _notify('保存失败: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdminPageScaffold(
      title: '广告管理',
      actions: [
        FilledButton.tonalIcon(
          onPressed: _openQuickAddDialog,
          icon: const Icon(Icons.auto_awesome_outlined, size: 18),
          label: const Text('一键添加广告'),
        ),
        FilledButton.icon(
          onPressed: () => _openAdEditorDialog(),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('新建广告'),
        ),
        IconButton(
          tooltip: '刷新',
          onPressed: _loadAll,
          icon: const Icon(Icons.refresh),
        ),
      ],
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            child: TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  icon: const Icon(Icons.campaign_outlined, size: 18),
                  text: '广告素材 (${_ads.length})',
                ),
                Tab(
                  icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
                  text: '投放位置 (${_placements.length})',
                ),
                const Tab(
                  icon: Icon(Icons.ads_click_outlined, size: 18),
                  text: 'Google AdSense 投放',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const AdminStatusView.loading(message: '正在加载广告模块...')
                : _error != null
                ? AdminStatusView.error(
                    title: '加载广告模块失败',
                    message: _error!,
                    action: FilledButton.icon(
                      onPressed: _loadAll,
                      icon: const Icon(Icons.refresh),
                      label: const Text('重试'),
                    ),
                  )
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildCreativesTab(theme),
                      _buildPlacementsTab(theme),
                      _buildAdSenseTab(theme),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreativesTab(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 280,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 18),
                  hintText: '搜索广告标题、描述或链接...',
                  border: const OutlineInputBorder(),
                  suffixIcon: _keyword.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 16),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _keyword = '');
                            _loadAll();
                          },
                        )
                      : null,
                ),
                onSubmitted: (v) {
                  setState(() => _keyword = v.trim());
                  _loadAll();
                },
              ),
            ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'ALL', label: Text('全部')),
                ButtonSegment(value: 'IMAGE', label: Text('海报图')),
                ButtonSegment(value: 'HYBRID', label: Text('图文混合')),
                ButtonSegment(value: 'TEXT_CARD', label: Text('文字卡片')),
              ],
              selected: {_creativeFilter},
              onSelectionChanged: (s) {
                setState(() => _creativeFilter = s.first);
                _loadAll();
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _ads.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.campaign_outlined,
                        size: 48,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(height: 10),
                      const Text('暂无广告素材，试试「一键添加广告」粘贴推广文案或 HTML 代码'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _openQuickAddDialog,
                            icon: const Icon(Icons.auto_awesome_outlined),
                            label: const Text('一键添加广告'),
                          ),
                          FilledButton.icon(
                            onPressed: () => _openAdEditorDialog(),
                            icon: const Icon(Icons.add),
                            label: const Text('新建广告'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  itemCount: _ads.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _buildAdCard(theme, _ads[index]),
                ),
        ),
      ],
    );
  }

  Widget _buildAdCard(ThemeData theme, AdItem ad) {
    final typeLabel = switch (ad.creativeType) {
      'IMAGE' => '海报图',
      'HYBRID' => '图文混合',
      _ => '文字卡片',
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 120,
                height: 76,
                color: theme.colorScheme.surfaceContainerHighest,
                child: ad.imageUrl != null && ad.imageUrl!.isNotEmpty
                    ? Image.network(
                        widget.api.normalizeUrl(ad.imageUrl!),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Center(
                          child: Icon(Icons.broken_image_outlined),
                        ),
                      )
                    : Center(
                        child: Icon(
                          Icons.text_snippet_outlined,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ad.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Chip(
                        label: Text(typeLabel, style: const TextStyle(fontSize: 11)),
                        visualDensity: VisualDensity.compact,
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        value: ad.enabled,
                        onChanged: (v) => _toggleAdEnabled(ad, v),
                      ),
                    ],
                  ),
                  if (ad.description != null && ad.description!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      ad.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        ad.targetUrl,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Text(
                        '点击 ${ad.clickCount}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (ad.boundSlots.isNotEmpty)
                        Text(
                          '已投放 ${ad.boundSlots.length} 个位置',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        Text(
                          '未分配投放位',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                IconButton(
                  tooltip: '编辑素材',
                  onPressed: () => _openAdEditorDialog(existing: ad),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: '删除素材',
                  onPressed: () => _deleteAd(ad),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlacementsTab(ThemeData theme) {
    final selectedPlacement = _placements.isEmpty
        ? null
        : _placements.firstWhere(
            (p) => p.slotKey == _selectedSlotKey,
            orElse: () => _placements.first,
          );
    final isWide = MediaQuery.of(context).size.width >= 1060;
    final adsenseCounts = _computeAdSenseSlotCounts();

    final visualizer = AdPlacementVisualizer(
      placements: _placements,
      selectedSlotKey: selectedPlacement?.slotKey,
      adsenseSlotCounts: adsenseCounts,
      onSelectSlot: (slotKey) => setState(() => _selectedSlotKey = slotKey),
    );

    final inspector = selectedPlacement == null
        ? const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('暂无可用广告位'),
            ),
          )
        : _PlacementConfigPanel(
            key: ValueKey(selectedPlacement.slotKey),
            api: widget.api,
            placement: selectedPlacement,
            allAds: _ads,
            onSaved: () async {
              _notify('已保存「${selectedPlacement.name}」投放配置');
              await _loadAll();
            },
            onAuthError: widget.onAuthError,
          );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: SingleChildScrollView(child: visualizer),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(child: inspector),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          visualizer,
          const SizedBox(height: 14),
          inspector,
        ],
      ),
    );
  }

  Widget _buildAdSenseTab(ThemeData theme) {
    final setting = _adsenseSetting;
    if (setting == null) {
      return const AdminStatusView.empty(
        title: '未找到 Google AdSense 配置',
        message: '未找到 google_adsense 系统配置，请先初始化系统设置',
      );
    }
    return SingleChildScrollView(
      child: GoogleAdSenseDeliveryEditor(
        initialValues: setting.configValue,
        isFrozen: setting.isFrozen,
        onSave: _saveAdSenseDelivery,
      ),
    );
  }
}

class _PlacementConfigPanel extends StatefulWidget {
  const _PlacementConfigPanel({
    super.key,
    required this.api,
    required this.placement,
    required this.allAds,
    required this.onSaved,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final AdPlacement placement;
  final List<AdItem> allAds;
  final Future<void> Function() onSaved;
  final VoidCallback onAuthError;

  @override
  State<_PlacementConfigPanel> createState() => _PlacementConfigPanelState();
}

class _PlacementConfigPanelState extends State<_PlacementConfigPanel> {
  late bool _enabled;
  late String _rotationMode;
  late int _autoplayIntervalMs;
  late bool _showIndicators;
  late bool _showControls;
  late int _maxHeight;
  late String _device;
  late int _inFeedStartIndex;
  late int _inFeedInterval;
  late int _inFeedMaxCount;
  late List<AdPlacementItem> _items;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  void _syncFromWidget() {
    final p = widget.placement;
    _enabled = p.enabled;
    _rotationMode = p.rotationMode;
    _autoplayIntervalMs = p.autoplayIntervalMs;
    _showIndicators = p.showIndicators;
    _showControls = p.showControls;
    _maxHeight = p.maxHeight;
    _device = p.device;
    _inFeedStartIndex = p.inFeedStartIndex;
    _inFeedInterval = p.inFeedInterval;
    _inFeedMaxCount = p.inFeedMaxCount;
    _items = List<AdPlacementItem>.from(p.items);
  }

  Future<void> _addAdBinding() async {
    final boundIds = _items.map((e) => e.adId).toSet();
    final candidates = widget.allAds
        .where((ad) => !boundIds.contains(ad.id))
        .toList();
    if (candidates.isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('所有广告素材都已添加到该位置，请先创建更多广告素材')),
      );
      return;
    }
    final picked = await showDialog<AdItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('选择要投放到「${widget.placement.name}」的广告'),
        content: SizedBox(
          width: 480,
          height: 360,
          child: ListView.separated(
            itemCount: candidates.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, idx) {
              final ad = candidates[idx];
              return ListTile(
                leading: ad.imageUrl != null && ad.imageUrl!.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.network(
                          widget.api.normalizeUrl(ad.imageUrl!),
                          width: 48,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.image_outlined),
                        ),
                      )
                    : const Icon(Icons.text_snippet_outlined),
                title: Text(ad.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  ad.targetUrl,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(context).pop(ad),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (picked == null) return;
    setState(() {
      _items.add(
        AdPlacementItem(
          id: 0,
          adId: picked.id,
          sortOrder: _items.length,
          enabled: true,
          adTitle: picked.title,
          adCreativeType: picked.creativeType,
          adImageUrl: picked.imageUrl,
          adTargetUrl: picked.targetUrl,
          adEnabled: picked.enabled,
        ),
      );
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.api.updateAdPlacement(widget.placement.slotKey, {
        'enabled': _enabled,
        'rotationMode': _rotationMode,
        'autoplayIntervalMs': _autoplayIntervalMs,
        'showIndicators': _showIndicators,
        'showControls': _showControls,
        'maxHeight': _maxHeight,
        'device': _device,
        'inFeedStartIndex': _inFeedStartIndex,
        'inFeedInterval': _inFeedInterval,
        'inFeedMaxCount': _inFeedMaxCount,
        'items': _items.asMap().entries.map((entry) {
          return {
            'adId': entry.value.adId,
            'sortOrder': entry.key,
            'enabled': entry.value.enabled,
          };
        }).toList(),
      });
      await widget.onSaved();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        SnackBar(
          content: Text('保存投放配置失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isInFeed = widget.placement.slotKey == 'feed_in_stream';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.placement.name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.placement.slotKey,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
            if (widget.placement.description != null) ...[
              const SizedBox(height: 6),
              Text(
                widget.placement.description!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _rotationMode,
                    decoration: const InputDecoration(
                      labelText: '展示模式',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'CAROUSEL', child: Text('轮播图')),
                      DropdownMenuItem(value: 'SINGLE', child: Text('单条展示')),
                      DropdownMenuItem(value: 'STACK', child: Text('纵向堆叠')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _rotationMode = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _device,
                    decoration: const InputDecoration(
                      labelText: '投放设备',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('全部设备')),
                      DropdownMenuItem(value: 'desktop', child: Text('仅桌面端')),
                      DropdownMenuItem(value: 'mobile', child: Text('仅移动端')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _device = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: (_autoplayIntervalMs / 1000).round().toString(),
                    decoration: const InputDecoration(
                      labelText: '轮播间隔 (秒)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final sec = int.tryParse(v.trim());
                      if (sec != null && sec >= 2 && sec <= 60) {
                        _autoplayIntervalMs = sec * 1000;
                      }
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    initialValue: _maxHeight.toString(),
                    decoration: const InputDecoration(
                      labelText: '最大高度 (px)',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final h = int.tryParse(v.trim());
                      if (h != null && h >= 60 && h <= 800) {
                        _maxHeight = h;
                      }
                    },
                  ),
                ),
              ],
            ),
            if (_rotationMode == 'CAROUSEL') ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: [
                  FilterChip(
                    label: const Text('显示指示点'),
                    selected: _showIndicators,
                    onSelected: (v) => setState(() => _showIndicators = v),
                  ),
                  FilterChip(
                    label: const Text('显示左右切换箭头'),
                    selected: _showControls,
                    onSelected: (v) => setState(() => _showControls = v),
                  ),
                ],
              ),
            ],
            if (isInFeed) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '信息流插入规则',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            initialValue: _inFeedStartIndex.toString(),
                            decoration: const InputDecoration(
                              labelText: '第几篇后首插',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) {
                              final n = int.tryParse(v.trim());
                              if (n != null && n >= 1 && n <= 20) {
                                _inFeedStartIndex = n;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            initialValue: _inFeedInterval.toString(),
                            decoration: const InputDecoration(
                              labelText: '每间隔几篇',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) {
                              final n = int.tryParse(v.trim());
                              if (n != null && n >= 1 && n <= 20) {
                                _inFeedInterval = n;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextFormField(
                            initialValue: _inFeedMaxCount.toString(),
                            decoration: const InputDecoration(
                              labelText: '单页上限',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) {
                              final n = int.tryParse(v.trim());
                              if (n != null && n >= 1 && n <= 10) {
                                _inFeedMaxCount = n;
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '已绑定广告 (${_items.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _addAdBinding,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('添加广告'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_items.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: const Text(
                  '该广告位尚未绑定广告素材，点击右上角「添加广告」可绑定多个广告组成轮播图。',
                  style: TextStyle(fontSize: 12),
                ),
              )
            else
              ..._items.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  elevation: 0,
                  color: theme.colorScheme.surfaceContainerLow,
                  child: ListTile(
                    dense: true,
                    leading: CircleAvatar(
                      radius: 13,
                      child: Text('${idx + 1}', style: const TextStyle(fontSize: 11)),
                    ),
                    title: Text(
                      item.adTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      item.adEnabled ? item.adCreativeType : '${item.adCreativeType} · 素材已停用',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (idx > 0)
                          IconButton(
                            tooltip: '上移',
                            icon: const Icon(Icons.arrow_upward, size: 16),
                            onPressed: () {
                              setState(() {
                                final moved = _items.removeAt(idx);
                                _items.insert(idx - 1, moved);
                              });
                            },
                          ),
                        if (idx < _items.length - 1)
                          IconButton(
                            tooltip: '下移',
                            icon: const Icon(Icons.arrow_downward, size: 16),
                            onPressed: () {
                              setState(() {
                                final moved = _items.removeAt(idx);
                                _items.insert(idx + 1, moved);
                              });
                            },
                          ),
                        IconButton(
                          tooltip: '移出广告位',
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => setState(() => _items.removeAt(idx)),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? '保存中...' : '保存该位置配置'),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddAdDialog extends StatefulWidget {
  const _QuickAddAdDialog({required this.api});

  final AdminApiClient api;

  @override
  State<_QuickAddAdDialog> createState() => _QuickAddAdDialogState();
}

class _QuickAddAdDialogState extends State<_QuickAddAdDialog> {
  final _rawController = TextEditingController();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _targetUrlController = TextEditingController();
  final _ctaController = TextEditingController(text: '立即查看');
  final _badgeController = TextEditingController(text: '推广');

  String _creativeType = 'TEXT_CARD';
  String? _imageUrl;
  int? _mediaId;
  bool _isLocalized = false;

  bool _working = false;
  double _uploadProgress = 0;
  String? _statusMessage;
  String? _errorMessage;

  @override
  void dispose() {
    _rawController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _targetUrlController.dispose();
    _ctaController.dispose();
    _badgeController.dispose();
    super.dispose();
  }

  void _parsePromo() {
    final parsed = AdPromoParser.parse(_rawController.text);
    setState(() {
      _titleController.text = parsed.title;
      _descController.text = parsed.description;
      _targetUrlController.text = parsed.targetUrl;
      _creativeType = parsed.creativeType;
      _ctaController.text = parsed.ctaText;
      if (parsed.imageUrl.isNotEmpty) {
        _imageUrl = parsed.imageUrl;
        _mediaId = null;
        _isLocalized = false;
      }
      _errorMessage = null;
      _statusMessage = parsed.imageUrl.isNotEmpty
          ? '已解析出外链图片，将通过客户端下载并分片上传本地化至媒体库'
          : '已解析推广内容，可直接一键创建或补充海报图';
    });
  }

  Future<bool> _localizeExternalImageIfNeeded() async {
    final current = _imageUrl?.trim() ?? '';
    if (current.isEmpty || _isLocalized) return true;
    final isExternal =
        current.startsWith('http://') || current.startsWith('https://');
    if (!isExternal || current.startsWith(widget.api.baseUrl)) {
      _isLocalized = true;
      return true;
    }

    setState(() {
      _statusMessage = '步骤 1/2：正在通过客户端下载外链图片...';
      _uploadProgress = 0.05;
      _errorMessage = null;
    });
    final downloaded = await widget.api.downloadExternalImage(current);
    if (!mounted) return false;

    setState(() {
      _statusMessage = '步骤 2/2：正在分片上传图片至媒体库...';
      _uploadProgress = 0.15;
    });
    final media = await widget.api.uploadMediaResumable(
      fileName: downloaded.fileName,
      bytes: downloaded.bytes,
      mimeType: downloaded.mimeType,
      onProgress: (p) {
        if (!mounted) return;
        setState(() {
          _uploadProgress = 0.15 + p * 0.85;
          _statusMessage = '步骤 2/2：分片上传中 ${(p * 100).round()}%';
        });
      },
    );
    if (!mounted) return false;
    setState(() {
      _imageUrl = media.url;
      _mediaId = media.id;
      _isLocalized = true;
      _uploadProgress = 1;
      _statusMessage = '外链图片已本地化到媒体库 (${media.fileName})';
    });
    return true;
  }

  Future<void> _submit() async {
    if (_titleController.text.trim().isEmpty &&
        _targetUrlController.text.trim().isEmpty &&
        _rawController.text.trim().isNotEmpty) {
      _parsePromo();
    }
    final title = _titleController.text.trim();
    final targetUrl = _targetUrlController.text.trim();
    if (title.isEmpty || targetUrl.isEmpty) {
      setState(() => _errorMessage = '请先粘贴推广内容并确认已解析出标题和跳转链接');
      return;
    }

    setState(() {
      _working = true;
      _errorMessage = null;
    });
    try {
      await _localizeExternalImageIfNeeded();
      await widget.api.createAd({
        'title': title,
        'description': _descController.text.trim(),
        'creativeType': _creativeType,
        'imageUrl': _imageUrl,
        'mediaId': _mediaId,
        'targetUrl': targetUrl,
        'badgeText': _badgeController.text.trim().isEmpty
            ? '推广'
            : _badgeController.text.trim(),
        'ctaText': _ctaController.text.trim(),
        'openInNewTab': true,
        'enabled': true,
        'rawPromoText': _rawController.text.trim(),
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _working = false;
        _errorMessage = '一键添加失败: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.auto_awesome_outlined),
          SizedBox(width: 8),
          Text('一键添加广告'),
        ],
      ),
      content: SizedBox(
        width: 660,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '直接粘贴推广文案、HTML 代码（如 <a href="..."><img src="..."></a>）或带链接的推广语，自动识别标题、文案、链接与图片；外链图片将优先由客户端下载并分片上传本地化至媒体库。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _rawController,
                maxLines: 4,
                minLines: 3,
                enabled: !_working,
                decoration: const InputDecoration(
                  labelText: '粘贴推广内容',
                  border: OutlineInputBorder(),
                  hintText:
                      '例如：<a href="https://z-pay.cn/?uid=22048"><img src="https://z-pay.cn/member/images/banner1.png"></a>',
                ),
                onChanged: (_) => _parsePromo(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      enabled: !_working,
                      decoration: const InputDecoration(
                        labelText: '广告标题 *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 150,
                    child: DropdownButtonFormField<String>(
                      initialValue: _creativeType,
                      decoration: const InputDecoration(
                        labelText: '素材类型',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'IMAGE', child: Text('海报图')),
                        DropdownMenuItem(value: 'HYBRID', child: Text('图文混合')),
                        DropdownMenuItem(value: 'TEXT_CARD', child: Text('文字卡片')),
                      ],
                      onChanged: _working
                          ? null
                          : (v) {
                              if (v != null) setState(() => _creativeType = v);
                            },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _targetUrlController,
                enabled: !_working,
                decoration: const InputDecoration(
                  labelText: '目标推广链接 *',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descController,
                maxLines: 2,
                enabled: !_working,
                decoration: const InputDecoration(
                  labelText: '推广文案 / 描述',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              AdPosterUploader(
                api: widget.api,
                imageUrl: _imageUrl,
                mediaId: _mediaId,
                onChanged: (url, mediaId) {
                  setState(() {
                    _imageUrl = url;
                    _mediaId = mediaId;
                    _isLocalized = mediaId != null;
                    if (url != null && url.isNotEmpty && _creativeType == 'TEXT_CARD') {
                      _creativeType = _descController.text.trim().isEmpty
                          ? 'IMAGE'
                          : 'HYBRID';
                    }
                  });
                },
              ),
              if (_working) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                ),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _statusMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _working ? null : _submit,
          icon: const Icon(Icons.bolt),
          label: Text(_working ? '处理中...' : '一键本地化并创建'),
        ),
      ],
    );
  }
}

class _AdCreativeDialog extends StatefulWidget {
  const _AdCreativeDialog({required this.api, this.existing});

  final AdminApiClient api;
  final AdItem? existing;

  @override
  State<_AdCreativeDialog> createState() => _AdCreativeDialogState();
}

class _AdCreativeDialogState extends State<_AdCreativeDialog> {
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _targetUrlController = TextEditingController();
  final _badgeController = TextEditingController();
  final _ctaController = TextEditingController();

  String _creativeType = 'IMAGE';
  String? _imageUrl;
  int? _mediaId;
  bool _openInNewTab = true;
  bool _enabled = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _titleController.text = e.title;
      _descController.text = e.description ?? '';
      _targetUrlController.text = e.targetUrl;
      _badgeController.text = e.badgeText ?? '推广';
      _ctaController.text = e.ctaText ?? '立即查看';
      _creativeType = e.creativeType;
      _imageUrl = e.imageUrl;
      _mediaId = e.mediaId;
      _openInNewTab = e.openInNewTab;
      _enabled = e.enabled;
    } else {
      _badgeController.text = '推广';
      _ctaController.text = '立即查看';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _targetUrlController.dispose();
    _badgeController.dispose();
    _ctaController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final targetUrl = _targetUrlController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = '请填写广告标题');
      return;
    }
    if (targetUrl.isEmpty) {
      setState(() => _error = '请填写推广跳转链接');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = {
      'title': title,
      'description': _descController.text.trim(),
      'creativeType': _creativeType,
      'imageUrl': _imageUrl,
      'mediaId': _mediaId,
      'targetUrl': targetUrl,
      'badgeText': _badgeController.text.trim().isEmpty
          ? '推广'
          : _badgeController.text.trim(),
      'ctaText': _ctaController.text.trim(),
      'openInNewTab': _openInNewTab,
      'enabled': _enabled,
    };
    try {
      if (widget.existing == null) {
        await widget.api.createAd(payload);
      } else {
        await widget.api.updateAd(widget.existing!.id, payload);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '保存失败: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? '新建广告素材' : '编辑广告素材'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: '广告标题 *',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 150,
                    child: DropdownButtonFormField<String>(
                      initialValue: _creativeType,
                      decoration: const InputDecoration(
                        labelText: '素材类型',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'IMAGE', child: Text('海报图')),
                        DropdownMenuItem(value: 'HYBRID', child: Text('图文混合')),
                        DropdownMenuItem(value: 'TEXT_CARD', child: Text('文字卡片')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _creativeType = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _targetUrlController,
                decoration: const InputDecoration(
                  labelText: '目标推广链接 *',
                  isDense: true,
                  border: OutlineInputBorder(),
                  hintText: 'https://...',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _descController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: '推广文案 / 描述',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _badgeController,
                      decoration: const InputDecoration(
                        labelText: '角标文字',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _ctaController,
                      decoration: const InputDecoration(
                        labelText: '按钮文案 (CTA)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AdPosterUploader(
                api: widget.api,
                imageUrl: _imageUrl,
                mediaId: _mediaId,
                onChanged: (url, mediaId) {
                  setState(() {
                    _imageUrl = url;
                    _mediaId = mediaId;
                  });
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                children: [
                  FilterChip(
                    label: const Text('新窗口打开链接'),
                    selected: _openInNewTab,
                    onSelected: (v) => setState(() => _openInNewTab = v),
                  ),
                  FilterChip(
                    label: const Text('立即启用'),
                    selected: _enabled,
                    onSelected: (v) => setState(() => _enabled = v),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '保存中...' : '保存'),
        ),
      ],
    );
  }
}
