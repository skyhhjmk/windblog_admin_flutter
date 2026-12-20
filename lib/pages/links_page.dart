part of 'package:windblog_admin_flutter/main.dart';

class _LinkIconAvatar extends StatelessWidget {
  const _LinkIconAvatar({required this.url, required this.api});

  final String? url;
  final AdminApiClient api;

  @override
  Widget build(BuildContext context) {
    final validUrl = _validatedMediaImageUrl(api, url);
    if (validUrl == null) {
      return const CircleAvatar(child: Icon(Icons.link));
    }

    return ClipOval(
      child: Image.network(
        validUrl,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const CircleAvatar(child: Icon(Icons.link)),
      ),
    );
  }
}

class LinksPage extends StatefulWidget {
  const LinksPage({super.key, required this.api, required this.onAuthError});

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<LinksPage> createState() => _LinksPageState();
}

class _LinksPageState extends State<LinksPage>
    with SingleTickerProviderStateMixin {
  final AdminPaginationController _pagination = AdminPaginationController(
    pageSize: 20,
  );

  List<AdminLinkItem> links = [];
  bool loading = false;
  bool _clipboardBusy = false;
  int _activeTab = 0;
  int _loadGeneration = 0;
  final Set<int> _checkingLinkIds = {};
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_handleTabChanged);
    _loadLinks();
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    _pagination.dispose();
    super.dispose();
  }

  void _handleTabChanged() {
    final nextTab = _tabController.index;
    if (_tabController.indexIsChanging || nextTab == _activeTab) {
      return;
    }
    setState(() => _activeTab = nextTab);
    _loadLinks(page: 1);
  }

  Future<void> _loadLinks({int? page}) async {
    final generation = ++_loadGeneration;
    final requestedPage = page ?? _pagination.currentPage;
    if (mounted) {
      setState(() => loading = true);
    }
    try {
      final int? filterType = _activeTab == 1
          ? 9
          : _activeTab == 2
          ? 3
          : null;
      final List<int>? filterExcludeTypes = _activeTab == 0
          ? const [3, 9]
          : null;
      var result = await widget.api.listLinks(
        page: requestedPage,
        pageSize: _pagination.pageSize,
        type: filterType,
        excludeTypes: filterExcludeTypes,
      );
      var effectivePage = requestedPage;
      final totalPages = result.total == 0
          ? 1
          : (result.total + _pagination.pageSize - 1) ~/ _pagination.pageSize;
      if (effectivePage > totalPages) {
        effectivePage = totalPages;
        result = await widget.api.listLinks(
          page: effectivePage,
          pageSize: _pagination.pageSize,
          type: filterType,
          excludeTypes: filterExcludeTypes,
        );
      }
      if (!mounted || generation != _loadGeneration) {
        return;
      }
      _pagination.updateTotal(result.total, page: effectivePage);
      setState(() {
        links = result.items;
      });
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted && generation == _loadGeneration) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('${t(context, 'load_failed')}: $e')),
        );
      }
    } finally {
      if (mounted && generation == _loadGeneration) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> _deleteLink(AdminLinkItem link) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(context, 'confirm_delete')),
        content: Text(
          t(context, 'confirm_delete_link').replaceAll('%s', link.name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(t(context, 'delete')),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await widget.api.deleteLink(link.id);
      await _loadLinks();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('${t(context, 'delete_failed')}$e')),
        );
      }
    }
  }

  Future<void> _checkLink(AdminLinkItem link) async {
    if (_checkingLinkIds.contains(link.id)) {
      return;
    }
    bool sendEmailNotification = true;
    final bool mayNotifyOwner =
        (link.email?.trim().isNotEmpty ?? false) &&
        (link.notifyOnOffline ||
            link.notifyOnBacklinkMissing ||
            link.notifyOnKeywordFraud);
    if (mayNotifyOwner) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('触发友链检测'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('将立即对「${link.name}」执行多节点检测，确定继续吗？'),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: sendEmailNotification,
                  onChanged: (value) => setDialogState(
                    () => sendEmailNotification = value ?? false,
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('检测异常时向友链站长发送邮件通知'),
                  subtitle: const Text('取消勾选可阻止本次检测向外部站长发送异常提醒邮件'),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t(context, 'cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('开始检测'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _checkingLinkIds.add(link.id));
    try {
      var job = await widget.api.checkLink(
        link.id,
        sendEmailNotification: sendEmailNotification,
      );
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          const SnackBar(content: Text('检测任务已提交，正在后台执行')),
        );
      }
      while (mounted && job.status == 'RUNNING') {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) {
          return;
        }
        job = await widget.api.getLinkCheckJob(link.id, job.jobId);
      }
      if (!mounted) {
        return;
      }
      await _loadLinks(page: _pagination.currentPage);
      if (mounted) {
        final message = switch (job.status) {
          'COMPLETED' => '多节点检测已完成',
          'FAILED' => job.errorMessage ?? '检测失败',
          _ => '检测状态已刷新',
        };
        AdminFeedback.showSnackBar(context, SnackBar(content: Text(message)));
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('检测失败：$error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _checkingLinkIds.remove(link.id));
      }
    }
  }

  Future<void> _openSiteUpdateNoticeDialog({AdminLinkItem? singleLink}) async {
    Map<String, dynamic> preview;
    try {
      preview = await widget.api.previewLinkSiteUpdateNotice(
        linkId: singleLink?.id,
      );
    } on UnauthorizedException {
      widget.onAuthError();
      return;
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('加载站点信息预览失败：$error')),
        );
      }
      return;
    }
    if (!mounted) return;

    final eligibleCount = (preview['eligibleLinkCount'] as num?)?.toInt() ?? 0;
    final siteName = preview['siteName']?.toString() ?? 'WindBlog';
    final siteSubtitle = preview['siteSubtitle']?.toString() ?? '';
    final siteUrl = preview['siteUrl']?.toString() ?? '';
    final siteDescription = preview['siteDescription']?.toString() ?? '';
    final siteIcon = preview['siteIcon']?.toString() ?? '';
    final greeting = preview['greeting']?.toString() ?? '尊敬的友链站长：';

    final subjectController = TextEditingController(
      text: preview['defaultSubject']?.toString() ?? '[$siteName] 友链信息变更通知',
    );
    final noteController = TextEditingController();
    bool sendEmailNotification = true;

    String composePreviewBody(String note) {
      final buffer = StringBuffer();
      buffer.writeln(greeting);
      buffer.writeln();
      buffer.writeln('自您添加我站友链以来，我站信息已经变更，这是最新信息：');
      buffer.writeln();
      buffer.writeln('站点名称：$siteName');
      if (siteSubtitle.isNotEmpty) {
        buffer.writeln('站点副标题：$siteSubtitle');
      }
      buffer.writeln('站点链接：$siteUrl');
      if (siteDescription.isNotEmpty) {
        buffer.writeln('站点描述：$siteDescription');
      }
      if (siteIcon.isNotEmpty) {
        buffer.writeln('站点图标：$siteIcon');
      }
      if (note.trim().isNotEmpty) {
        buffer.writeln();
        buffer.writeln('以下是附加备注：');
        buffer.writeln(note.trim());
      }
      buffer.writeln();
      buffer.write('如您方便，欢迎在贵站友链页面更新我站信息，感谢您的支持！');
      return buffer.toString();
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            singleLink == null ? '批量发送友链更新通知' : '向「${singleLink.name}」发送更新通知',
          ),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    singleLink == null
                        ? '将向所有已通过且已填写联系邮箱的友链站长发送本站最新信息（当前符合条件：$eligibleCount 个）。'
                        : '收件邮箱：${singleLink.email ?? '未填写'}',
                    style: Theme.of(dialogContext).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: subjectController,
                    decoration: const InputDecoration(
                      labelText: '邮件主题',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    maxLines: 3,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(
                      labelText: '附加备注（可选，对应 {admin_note}）',
                      hintText:
                          '例如：本站已从原域名 old.example.com 迁移到 new.example.com',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '邮件正文预览',
                    style: Theme.of(dialogContext).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(dialogContext)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      composePreviewBody(noteController.text),
                      style: const TextStyle(fontSize: 13, height: 1.55),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    value: sendEmailNotification,
                    onChanged: (value) => setDialogState(
                      () => sendEmailNotification = value ?? false,
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: const Text('向外部友链站长发送邮件通知'),
                    subtitle: const Text('取消勾选可阻止本次操作对外发送邮件'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t(context, 'cancel')),
            ),
            FilledButton.icon(
              onPressed: (singleLink == null && eligibleCount == 0)
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.send_outlined, size: 18),
              label: const Text('确认发送'),
            ),
          ],
        ),
      ),
    );

    final subject = subjectController.text.trim();
    final adminNote = noteController.text.trim();
    subjectController.dispose();
    noteController.dispose();

    if (confirmed != true || !mounted) return;
    try {
      final result = singleLink != null
          ? await widget.api.notifyLinkSiteUpdate(
              singleLink.id,
              subject: subject,
              adminNote: adminNote,
              sendEmailNotification: sendEmailNotification,
            )
          : await widget.api.notifyBatchLinkSiteUpdate(
              subject: subject,
              adminNote: adminNote,
              sendEmailNotification: sendEmailNotification,
            );
      if (mounted) {
        final message = result['message']?.toString() ?? '已提交发送任务';
        AdminFeedback.showSnackBar(context, SnackBar(content: Text(message)));
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('发送变更通知失败：$error')),
        );
      }
    }
  }

  Future<void> _reviewApplication(AdminLinkItem link, bool approved) async {
    try {
      await widget.api.reviewLinkApplication(link.id, approved: approved);
      await _loadLinks();
      if (mounted) {
        String message = '申请已拒绝';
        if (approved) {
          message = '申请已通过，首次检测已提交后台执行';
        }
        AdminFeedback.showSnackBar(context, SnackBar(content: Text(message)));
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('审核失败：$error')),
        );
      }
    }
  }

  Future<void> _showMonitorLogs(AdminLinkItem link) async {
    try {
      final logs = await widget.api.listLinkMonitorLogs(link.id);
      if (!mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text('${link.name} 节点检测记录'),
            content: SizedBox(
              width: 760,
              height: 480,
              child: Column(
                children: [
                  Card(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '检测记录仅保留最近 90 天，超期记录会自动清理。关键词欺诈依据注释、隐藏元素和异常 DOM 等线索判定，可点击记录查看详情。',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(child: _buildMonitorLogList(logs)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('关闭'),
              ),
            ],
          );
        },
      );
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('加载检测记录失败：$error')),
        );
      }
    }
  }

  Future<void> _openLinkEditor({
    AdminLinkItem? initialLink,
    int? defaultLinkType,
  }) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          return AddLinkPage(
            api: widget.api,
            onAuthError: widget.onAuthError,
            initialLink: initialLink,
            defaultLinkType: defaultLinkType,
          );
        },
      ),
    );
    await _loadLinks();
  }

  String _buildMonitorLogDescription(LinkMonitorLogItem log) {
    final sourceLabel = switch (log.checkSource) {
      'MANUAL' => '手动检测',
      'AUTOMATIC' => '自动检测',
      _ => '来源未记录',
    };
    final checkTime = DateTimeFormatter.formatDateTime(
      context,
      log.checkTime,
      includeSeconds: true,
    );
    String description =
        '检测来源：$sourceLabel · 检查时间：$checkTime\n节点：${log.nodeId}  状态码：${log.statusCode}  耗时：${log.loadTimeMs}ms';
    if (log.errorMessage != null && log.errorMessage!.isNotEmpty) {
      description = '$description\n失败原因：${log.errorMessage}';
    }
    return description;
  }

  Future<void> _showMonitorLogDetails(LinkMonitorLogItem log) async {
    final details = log.detectionDetails;
    String value(String key, [String fallback = '未记录']) {
      final raw = details[key];
      if (raw == null || raw.toString().isEmpty) return fallback;
      return raw.toString();
    }

    String listValue(String key) {
      final raw = details[key];
      if (raw is List) {
        return raw
            .map((item) => item.toString())
            .where((item) => item.isNotEmpty)
            .join('、');
      }
      return raw?.toString() ?? '';
    }

    Widget detailRow(String label, String text, {bool selectable = false}) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 3),
            selectable ? SelectableText(text) : Text(text),
          ],
        ),
      );
    }

    final evidenceAvailable = details['evidenceAvailable'] == true;
    final expectedKeywords = listValue('expectedKeywords');
    final matchedKeywords = listValue('matchedKeywords');
    final matchedUrls = listValue('matchedBacklinkUrls');
    final anchorTexts = listValue('matchedAnchorTexts');
    final fraudReasons = listValue('fraudReasons');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('检测详情 · ${log.nodeName}'),
        content: SizedBox(
          width: 660,
          height: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                detailRow('检测目标', value('targetName', log.linkName)),
                detailRow('实际检测 URL', value('checkedUrl'), selectable: true),
                detailRow('本站站点名', value('siteName'), selectable: true),
                detailRow('本站 URL', value('siteUrl'), selectable: true),
                detailRow(
                  '检测关键词',
                  expectedKeywords.isEmpty ? '未记录' : expectedKeywords,
                ),
                detailRow(
                  '命中的关键词',
                  matchedKeywords.isEmpty ? '无' : matchedKeywords,
                ),
                detailRow(
                  '命中的本站反链 URL',
                  matchedUrls.isEmpty ? '无' : matchedUrls,
                  selectable: true,
                ),
                detailRow('反链锚文本', anchorTexts.isEmpty ? '无' : anchorTexts),
                detailRow(
                  '关键词欺诈',
                  !evidenceAvailable
                      ? '此节点未提供新版关键词欺诈判定'
                      : log.keywordFraudDetected
                      ? '检测到：${fraudReasons.isEmpty ? '原因未记录' : fraudReasons}'
                      : '未检测到',
                ),
                detailRow('DOM 解析错误数', value('domParseErrorCount', '0')),
                if (!evidenceAvailable)
                  const Text(
                    '该节点未返回新版 DOM 检测证据；检测目标和关键词仍来自本次任务。',
                    style: TextStyle(color: Colors.orange),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  Widget _buildMonitorLogList(List<LinkMonitorLogItem> logs) {
    if (logs.isEmpty) {
      return const Center(child: Text('暂无检测记录'));
    }
    return ListView.separated(
      itemCount: logs.length,
      separatorBuilder: (context, index) {
        return const Divider(height: 1);
      },
      itemBuilder: (context, index) {
        final log = logs[index];
        IconData statusIcon = Icons.error_outline;
        Color statusColor = Colors.red;
        if (log.ok) {
          statusIcon = Icons.check_circle;
          statusColor = Colors.green;
        }
        final evidenceAvailable =
            log.detectionDetails['evidenceAvailable'] == true;
        final backlinkLabel = !evidenceAvailable
            ? '反链未验证'
            : log.backlinkFound
            ? '有反链'
            : '无反链';
        return ListTile(
          leading: Icon(statusIcon, color: statusColor),
          title: Text(log.nodeName),
          subtitle: Text(_buildMonitorLogDescription(log)),
          onTap: () => _showMonitorLogDetails(log),
          trailing: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(label: Text(backlinkLabel)),
              if (log.keywordFraudDetected)
                Builder(
                  builder: (context) {
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    return Chip(
                      label: Text(
                        '检测到关键词欺诈',
                        style: TextStyle(
                          color: isDark
                              ? Colors.red.shade200
                              : Colors.red.shade900,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: isDark
                          ? const Color(0xFF7F1D1D).withValues(alpha: 0.35)
                          : Colors.red.shade50,
                      side: BorderSide(
                        color: isDark
                            ? Colors.red.shade800.withValues(alpha: 0.5)
                            : Colors.red.shade200,
                      ),
                    );
                  },
                ),
              const Tooltip(
                message: '点击查看详情',
                child: Icon(Icons.info_outline, size: 18),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _copySingleLinkToClipboard(AdminLinkItem link) async {
    final encoded = LinkClipboardCodec.encodeAdminItem(link);
    await Clipboard.setData(ClipboardData(text: encoded));
    if (!mounted) return;
    AdminFeedback.showSnackBar(
      context,
      SnackBar(content: Text('已复制「${link.name}」到剪贴板')),
    );
  }

  Future<void> _copyCurrentTabLinksToClipboard() async {
    if (_clipboardBusy) return;
    setState(() => _clipboardBusy = true);
    try {
      final int? filterType = _activeTab == 1
          ? 9
          : _activeTab == 2
          ? 3
          : null;
      final List<int>? filterExcludeTypes = _activeTab == 0
          ? const [3, 9]
          : null;

      final allItems = <AdminLinkItem>[];
      var page = 1;
      const batchSize = 100;
      while (true) {
        final result = await widget.api.listLinks(
          page: page,
          pageSize: batchSize,
          type: filterType,
          excludeTypes: filterExcludeTypes,
        );
        allItems.addAll(result.items);
        if (allItems.length >= result.total ||
            result.items.length < batchSize) {
          break;
        }
        page++;
      }

      if (allItems.isEmpty) {
        if (mounted) {
          AdminFeedback.showSnackBar(
            context,
            const SnackBar(content: Text('当前分类下没有可复制的链接')),
          );
        }
        return;
      }

      final encoded = LinkClipboardCodec.encodeAdminItems(allItems);
      await Clipboard.setData(ClipboardData(text: encoded));
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('已复制当前分类共 ${allItems.length} 条链接到剪贴板')),
        );
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(context, SnackBar(content: Text('复制失败：$e')));
      }
    } finally {
      if (mounted) {
        setState(() => _clipboardBusy = false);
      }
    }
  }

  Future<void> _pasteLinksFromClipboard() async {
    if (_clipboardBusy) return;
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    final rawText = clipboard?.text ?? '';
    List<LinkCreateRequest> items;
    try {
      items = LinkClipboardCodec.decode(rawText);
    } on FormatException catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(context, SnackBar(content: Text(e.message)));
      }
      return;
    }

    if (!mounted) return;
    final previewItems = items.take(8).toList();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('从剪贴板导入 ${items.length} 条链接'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('将按剪贴板中的原始类型、分组和配置依次创建以下链接（已存在的 URL 会自动跳过）：'),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: previewItems.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, index) {
                    final item = previewItems[index];
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        item.url,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing:
                          item.navCategory != null &&
                              item.navCategory!.isNotEmpty
                          ? Chip(
                              label: Text(
                                item.navCategory!,
                                style: const TextStyle(fontSize: 10),
                              ),
                              visualDensity: VisualDensity.compact,
                            )
                          : null,
                    );
                  },
                ),
              ),
              if (items.length > previewItems.length)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '…… 以及其余 ${items.length - previewItems.length} 条链接',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(t(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认导入'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _clipboardBusy = true);
    var createdCount = 0;
    var failedCount = 0;
    String? firstError;
    try {
      for (final item in items) {
        try {
          await widget.api.createLink(item);
          createdCount++;
        } on UnauthorizedException {
          widget.onAuthError();
          return;
        } catch (e) {
          failedCount++;
          firstError ??= e.toString();
        }
      }

      if (mounted) {
        final summary = failedCount == 0
            ? '已从剪贴板导入 $createdCount 条链接'
            : '已导入 $createdCount 条，跳过/失败 $failedCount 条（$firstError）';
        AdminFeedback.showSnackBar(context, SnackBar(content: Text(summary)));
        if (createdCount > 0) {
          await _loadLinks(page: 1);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _clipboardBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabController,
                  tabs: [
                    Tab(text: '友情链接'),
                    Tab(text: t(context, 'link_type_tool_navigation')),
                    Tab(text: '文章外链'),
                  ],
                  isScrollable: true,
                ),
              ),
              const SizedBox(width: 16),
              if (_activeTab == 0) ...[
                OutlinedButton.icon(
                  onPressed: () => _openSiteUpdateNoticeDialog(),
                  icon: const Icon(Icons.campaign_outlined),
                  label: const Text('发送变更通知'),
                ),
                const SizedBox(width: 8),
              ],
              OutlinedButton.icon(
                onPressed: _clipboardBusy
                    ? null
                    : _copyCurrentTabLinksToClipboard,
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('复制当前分类'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _clipboardBusy ? null : _pasteLinksFromClipboard,
                icon: const Icon(Icons.content_paste_go_outlined),
                label: const Text('从剪贴板粘贴'),
              ),
              const SizedBox(width: 8),
              LinksAddButton(
                label: t(context, 'add_link'),
                tabIndex: _activeTab,
                onOpen: (defaultLinkType) {
                  _openLinkEditor(defaultLinkType: defaultLinkType);
                },
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _loadLinks,
                icon: const Icon(Icons.refresh),
                label: Text(t(context, 'refresh')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabController,
                    children: [
                      _buildLinkList(links),
                      _buildLinkList(links),
                      _buildLinkList(links),
                    ],
                  ),
          ),
          if (!loading)
            PaginationBar(
              controller: _pagination,
              onPageChanged: (page) => _loadLinks(page: page),
            ),
        ],
      ),
    );
  }

  static const String _pinScope = 'links';

  Widget _buildLinkList(List<AdminLinkItem> pageLinks) {
    if (pageLinks.isEmpty) {
      return Center(child: Text(t(context, 'no_links')));
    }
    return Card(
      child: AdminPinScopeBuilder(
        builder: (context) {
          final displayLinks = AdminLocalPinStore.instance.sortWithPinned(
            _pinScope,
            pageLinks,
            (link) => link.id,
          );
          return ListView.separated(
            itemCount: displayLinks.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final link = displayLinks[index];
              final pinned = AdminLocalPinStore.instance.isPinned(
                _pinScope,
                link.id,
              );
              return ListTile(
                leading: _LinkIconAvatar(url: link.icon, api: widget.api),
                title: Row(
                  children: [
                    if (pinned) ...[
                      const AdminPinnedBadge(),
                      const SizedBox(width: 6),
                    ],
                    Expanded(
                      child: Text(
                        '#${link.id} · ${link.name}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(link.url, style: const TextStyle(fontSize: 12)),
                    if (link.description != null)
                      Text(
                        link.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (link.navCategory != null &&
                              link.navCategory!.trim().isNotEmpty)
                            _buildNavCategoryChip(link.navCategory!.trim()),
                          _buildApplicationStatusChip(link),
                          _buildRegionChip(link),
                          _buildAvailabilityChip(link),
                          _buildBacklinkChip(link),
                          _buildKeywordFraudChip(link),
                        ],
                      ),
                    ),
                    if (link.autoHideMessage.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          link.autoHideMessage,
                          style: const TextStyle(
                            color: Colors.deepOrange,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (link.applicationStatus == 2 &&
                        link.placementType != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          _buildPlacementDescription(link),
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (link.type == 3)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Chip(
                              label: Text(
                                '引用文章 ${link.referencedPostCount}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            Chip(
                              label: Text(
                                '总引用 ${link.referenceCount}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                            if (link.referenceCount == 0)
                              Builder(
                                builder: (context) {
                                  final isDark =
                                      Theme.of(context).brightness ==
                                      Brightness.dark;
                                  return Chip(
                                    label: Text(
                                      '无引用，可删除',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: isDark
                                            ? Colors.orange.shade200
                                            : Colors.orange.shade900,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: isDark
                                        ? const Color(
                                            0xFF78350F,
                                          ).withValues(alpha: 0.35)
                                        : Colors.orange.shade50,
                                    side: BorderSide(
                                      color: isDark
                                          ? Colors.orange.shade800.withValues(
                                              alpha: 0.5,
                                            )
                                          : Colors.orange.shade200,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
                onTap: () async {
                  await _openLinkEditor(initialLink: link);
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AdminPinButton(scope: _pinScope, itemId: link.id),
                    if (link.applicationStatus == 2)
                      IconButton(
                        tooltip: '通过申请',
                        icon: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.green,
                        ),
                        onPressed: () => _reviewApplication(link, true),
                      ),
                    if (link.applicationStatus == 2)
                      IconButton(
                        tooltip: '拒绝申请',
                        icon: const Icon(
                          Icons.cancel_outlined,
                          color: Colors.orange,
                        ),
                        onPressed: () => _reviewApplication(link, false),
                      ),
                    if (link.type != 3 && link.applicationStatus == 1)
                      IconButton(
                        tooltip: (link.email?.trim().isNotEmpty ?? false)
                            ? '发送本站信息变更通知'
                            : '该友链未填写邮箱，无法发送通知',
                        icon: const Icon(Icons.forward_to_inbox_outlined),
                        onPressed: (link.email?.trim().isNotEmpty ?? false)
                            ? () =>
                                  _openSiteUpdateNoticeDialog(singleLink: link)
                            : null,
                      ),
                    if (link.type != 3 && link.applicationStatus == 1)
                      IconButton(
                        tooltip: '立即执行多节点检测',
                        icon: _checkingLinkIds.contains(link.id)
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.monitor_heart_outlined),
                        onPressed: _checkingLinkIds.contains(link.id)
                            ? null
                            : () => _checkLink(link),
                      ),
                    if (link.type != 3)
                      IconButton(
                        tooltip: '查看节点检测记录',
                        icon: const Icon(Icons.receipt_long_outlined),
                        onPressed: () => _showMonitorLogs(link),
                      ),
                    IconButton(
                      tooltip: '复制链接到剪贴板',
                      icon: const Icon(Icons.content_copy_outlined),
                      onPressed: () => _copySingleLinkToClipboard(link),
                    ),
                    if (link.status == 2)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Chip(
                          label: Text(
                            t(context, 'disabled'),
                            style: const TextStyle(fontSize: 10),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () async {
                        await _openLinkEditor(initialLink: link);
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _deleteLink(link),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildNavCategoryChip(String navCategory) {
    return Chip(
      avatar: const Icon(Icons.folder_outlined, size: 16, color: Colors.indigo),
      label: Text(navCategory, style: const TextStyle(fontSize: 10)),
      backgroundColor: Colors.indigo.withValues(alpha: 0.08),
      side: BorderSide(color: Colors.indigo.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildApplicationStatusChip(AdminLinkItem link) {
    String label = '已通过';
    Color color = Colors.green;
    if (link.applicationStatus == 2) {
      label = '待审核';
      color = Colors.orange;
    }
    if (link.applicationStatus == 3) {
      label = '已拒绝';
      color = Colors.red;
    }
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 10)),
      backgroundColor: color.withValues(alpha: 0.1),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildRegionChip(AdminLinkItem link) {
    final region = BlogRegion.fromCode(link.displayRegion);
    final label = region == BlogRegion.global ? '全球' : region.displayName;
    return Chip(
      avatar: const Icon(Icons.public_outlined, size: 15),
      label: Text('展示：$label', style: const TextStyle(fontSize: 10)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildAvailabilityChip(AdminLinkItem link) {
    String label = '未检测';
    Color color = Colors.grey;
    if (link.availabilityStatus == 'ONLINE') {
      label = '在线';
      color = Colors.green;
    }
    if (link.availabilityStatus == 'OFFLINE') {
      label = '所有节点离线';
      color = Colors.red;
    }
    return Chip(
      avatar: Icon(Icons.public, size: 16, color: color),
      label: Text(label, style: const TextStyle(fontSize: 10)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildBacklinkChip(AdminLinkItem link) {
    String label = '反链未检测';
    Color color = Colors.grey;
    if (link.backlinkStatus == 'FOUND') {
      label = '已发现反链';
      color = Colors.green;
    }
    if (link.backlinkStatus == 'MISSING') {
      label = '缺少反链';
      color = Colors.orange;
    }
    return Chip(
      avatar: Icon(Icons.compare_arrows, size: 16, color: color),
      label: Text(label, style: const TextStyle(fontSize: 10)),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildKeywordFraudChip(AdminLinkItem link) {
    final detected = link.keywordFraudStatus == 'DETECTED';
    final known = link.keywordFraudStatus == 'CLEAN' || detected;
    final label = detected
        ? '检测到关键词欺诈'
        : known
        ? '未发现关键词欺诈'
        : '关键词欺诈未检测';
    final color = detected
        ? Colors.red
        : known
        ? Colors.green
        : Colors.grey;
    return Chip(
      avatar: Icon(
        detected ? Icons.warning_amber : Icons.fact_check_outlined,
        size: 16,
        color: color,
      ),
      label: Text(label, style: const TextStyle(fontSize: 10)),
      backgroundColor: color.withValues(alpha: 0.08),
      side: BorderSide(color: color.withValues(alpha: 0.3)),
      visualDensity: VisualDensity.compact,
    );
  }

  String _buildPlacementDescription(AdminLinkItem link) {
    String placementLabel = '其他页面';
    if (link.placementType == 'HOME_PAGE') {
      placementLabel = '首页';
    }
    if (link.placementType == 'LINK_PAGE') {
      placementLabel = '专用友链页';
    }

    String description = '放置位置：$placementLabel';
    if (link.placementPageName != null && link.placementPageName!.isNotEmpty) {
      description = '$description · ${link.placementPageName}';
    }
    if (link.placementUrl != null && link.placementUrl!.isNotEmpty) {
      description = '$description\n${link.placementUrl}';
    }
    if (link.placementDescription != null &&
        link.placementDescription!.isNotEmpty) {
      description = '$description\n${link.placementDescription}';
    }
    return description;
  }
}

class LinksAddButton extends StatelessWidget {
  const LinksAddButton({
    super.key,
    required this.label,
    this.tabIndex = 0,
    required this.onOpen,
  });

  final String label;
  final int tabIndex;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      key: const Key('linksAddButton'),
      onPressed: () {
        int defaultLinkType = 0;
        if (tabIndex == 1) {
          defaultLinkType = 9;
        } else if (tabIndex == 2) {
          defaultLinkType = 3;
        }
        onOpen(defaultLinkType);
      },
      icon: const Icon(Icons.add),
      label: Text(label),
    );
  }
}
