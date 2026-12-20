part of 'package:windblog_admin_flutter/main.dart';

class AdPlacementVisualizer extends StatefulWidget {
  const AdPlacementVisualizer({
    super.key,
    required this.placements,
    required this.selectedSlotKey,
    required this.adsenseSlotCounts,
    required this.onSelectSlot,
  });

  final List<AdPlacement> placements;
  final String? selectedSlotKey;
  final Map<String, int> adsenseSlotCounts;
  final ValueChanged<String> onSelectSlot;

  @override
  State<AdPlacementVisualizer> createState() => _AdPlacementVisualizerState();
}

class _AdPlacementVisualizerState extends State<AdPlacementVisualizer> {
  String _pageView = 'list'; // 'list' | 'post'
  bool _mobilePreview = false;

  AdPlacement? _slot(String key) {
    for (final p in widget.placements) {
      if (p.slotKey == key) return p;
    }
    return null;
  }

  int _adsenseCount(String key) {
    if (key == 'sidebar_top') {
      return (widget.adsenseSlotCounts['sidebar_top'] ?? 0) +
          (widget.adsenseSlotCounts['sidebar'] ?? 0);
    }
    return widget.adsenseSlotCounts[key] ?? 0;
  }

  Widget _slotTile(
    BuildContext context,
    String slotKey, {
    required String fallbackTitle,
    IconData icon = Icons.view_carousel_outlined,
    bool highlightInFeed = false,
  }) {
    final theme = Theme.of(context);
    final placement = _slot(slotKey);
    final isSelected = widget.selectedSlotKey == slotKey;
    final activeItems = placement == null
        ? 0
        : placement.items.where((i) => i.enabled && i.adEnabled).length;
    final adsenseCount = _adsenseCount(slotKey);
    final isEnabled = placement?.enabled ?? false;
    final hasContent = (isEnabled && activeItems > 0) || adsenseCount > 0;

    final Color borderColor = isSelected
        ? theme.colorScheme.primary
        : hasContent
        ? (highlightInFeed
              ? Colors.amber.shade700
              : theme.colorScheme.secondary)
        : theme.colorScheme.outlineVariant;

    final Color bgColor = isSelected
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.55)
        : hasContent
        ? (highlightInFeed
              ? Colors.amber.withValues(alpha: 0.14)
              : theme.colorScheme.secondaryContainer.withValues(alpha: 0.35))
        : theme.colorScheme.surfaceContainerLow;

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => widget.onSelectSlot(slotKey),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? theme.colorScheme.primary
                    : hasContent
                    ? (highlightInFeed
                          ? Colors.amber.shade800
                          : theme.colorScheme.secondary)
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      placement?.name ?? fallbackTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                    Text(
                      slotKey,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                        fontFamily: 'monospace',
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isEnabled && placement != null)
                _miniBadge(theme, '停用', theme.colorScheme.outline)
              else if (activeItems > 0)
                _miniBadge(
                  theme,
                  placement?.rotationMode == 'CAROUSEL' && activeItems > 1
                      ? '轮播 $activeItems'
                      : '$activeItems 条',
                  theme.colorScheme.primary,
                ),
              if (adsenseCount > 0) ...[
                const SizedBox(width: 4),
                _miniBadge(theme, 'AdSense $adsenseCount', Colors.teal),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniBadge(ThemeData theme, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _mockBlock(ThemeData theme, String label, {double height = 34}) {
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontSize: 11,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isList = _pageView == 'list';

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _slotTile(
          context,
          'content_top',
          fallbackTitle: '主内容区顶部',
          icon: Icons.vertical_align_top,
        ),
        const SizedBox(height: 8),
        if (isList) ...[
          _mockBlock(theme, '文章卡片 #1（封面 + 标题 + 摘要）', height: 42),
          const SizedBox(height: 6),
          _mockBlock(theme, '文章卡片 #2（封面 + 标题 + 摘要）', height: 42),
          const SizedBox(height: 6),
          _slotTile(
            context,
            'feed_in_stream',
            fallbackTitle: '文章列表信息流',
            icon: Icons.dynamic_feed_outlined,
            highlightInFeed: true,
          ),
          const SizedBox(height: 6),
          _mockBlock(theme, '文章卡片 #3 ~ #5 ...（按间隔循环插入信息流）', height: 42),
          const SizedBox(height: 6),
          _mockBlock(theme, '分页导航栏', height: 28),
        ] else ...[
          _mockBlock(theme, '文章标题 / 作者元信息 / AI 摘要', height: 40),
          const SizedBox(height: 6),
          _slotTile(
            context,
            'post_top',
            fallbackTitle: '文章正文顶部',
            icon: Icons.article_outlined,
          ),
          const SizedBox(height: 6),
          _mockBlock(theme, '文章正文前半段...', height: 34),
          const SizedBox(height: 6),
          _slotTile(
            context,
            'post_mid',
            fallbackTitle: '文章正文中段',
            icon: Icons.horizontal_split_outlined,
          ),
          const SizedBox(height: 6),
          _mockBlock(theme, '文章正文后半段...', height: 34),
          const SizedBox(height: 6),
          _slotTile(
            context,
            'post_bottom',
            fallbackTitle: '文章正文底部',
            icon: Icons.vertical_align_bottom,
          ),
          const SizedBox(height: 6),
          _slotTile(
            context,
            'comments_top',
            fallbackTitle: '评论区上方',
            icon: Icons.comment_outlined,
          ),
          const SizedBox(height: 6),
          _mockBlock(theme, '文章评论区', height: 34),
        ],
        const SizedBox(height: 8),
        _slotTile(
          context,
          'content_bottom',
          fallbackTitle: '主内容区底部',
          icon: Icons.border_bottom_outlined,
        ),
      ],
    );

    final sidebarColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _slotTile(
          context,
          'sidebar_top',
          fallbackTitle: '侧边栏顶部',
          icon: Icons.view_sidebar_outlined,
        ),
        const SizedBox(height: 6),
        _mockBlock(theme, '侧栏组件（站长卡片 / 热门）', height: 36),
        const SizedBox(height: 6),
        _slotTile(
          context,
          'sidebar_mid',
          fallbackTitle: '侧边栏中段',
          icon: Icons.view_stream_outlined,
        ),
        const SizedBox(height: 6),
        _mockBlock(theme, '侧栏组件（分类 / 标签云）', height: 36),
        const SizedBox(height: 6),
        _slotTile(
          context,
          'sidebar_bottom',
          fallbackTitle: '侧边栏底部',
          icon: Icons.dock_outlined,
        ),
      ],
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.dashboard_customize_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '全站广告位可视化预览',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'list', label: Text('首页 / 列表页')),
                        ButtonSegment(value: 'post', label: Text('文章详情页')),
                      ],
                      selected: {_pageView},
                      onSelectionChanged: (s) =>
                          setState(() => _pageView = s.first),
                    ),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: false,
                          icon: Icon(Icons.desktop_windows_outlined, size: 16),
                        ),
                        ButtonSegment(
                          value: true,
                          icon: Icon(Icons.phone_android_outlined, size: 16),
                        ),
                      ],
                      selected: {_mobilePreview},
                      onSelectionChanged: (s) =>
                          setState(() => _mobilePreview = s.first),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '点击下方任意可视化广告位即可配置该位置的轮播策略、信息流间隔和绑定广告素材。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: _mobilePreview ? 360 : double.infinity,
                ),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                    color: theme.colorScheme.surface,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Mock Browser Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.public, size: 14),
                            const SizedBox(width: 6),
                            Text(
                              isList
                                  ? 'WindBlog · 首页 / 分类 / 标签列表'
                                  : 'WindBlog · 文章详情页',
                              style: theme.textTheme.labelSmall,
                            ),
                            const Spacer(),
                            Text(
                              _mobilePreview ? '移动端视图' : '桌面端视图',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      _slotTile(
                        context,
                        'header_banner',
                        fallbackTitle: '全站顶部通栏',
                        icon: Icons.panorama_wide_angle_outlined,
                      ),
                      const SizedBox(height: 8),
                      if (_mobilePreview) ...[
                        mainColumn,
                        const SizedBox(height: 8),
                        sidebarColumn,
                      ] else
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: mainColumn),
                            const SizedBox(width: 10),
                            Expanded(flex: 1, child: sidebarColumn),
                          ],
                        ),
                      const SizedBox(height: 8),
                      _slotTile(
                        context,
                        'footer_top',
                        fallbackTitle: '页脚上方通栏',
                        icon: Icons.call_to_action_outlined,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _mockBlock(
                              theme,
                              '站点页脚（版权 / 备案 / 友情链接）',
                              height: 36,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: _mobilePreview ? 150 : 210,
                            child: _slotTile(
                              context,
                              'floating_corner',
                              fallbackTitle: '右下角悬浮推广',
                              icon: Icons.picture_in_picture_alt_outlined,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
