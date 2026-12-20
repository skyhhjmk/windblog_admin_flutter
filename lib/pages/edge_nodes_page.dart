part of 'package:windblog_admin_flutter/main.dart';

class EdgeNodesPage extends StatefulWidget {
  const EdgeNodesPage({
    super.key,
    required this.api,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<EdgeNodesPage> createState() => _EdgeNodesPageState();
}

class _EdgeNodesPageState extends State<EdgeNodesPage> {
  bool loading = false;
  List<EdgeNode> nodes = [];
  Map<String, EdgeNodeDataStatus> dataStatuses = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => loading = true);
    try {
      nodes = await widget.api.listEdgeNodes();
      dataStatuses = await _loadDataStatuses(nodes);
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('加载失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<Map<String, EdgeNodeDataStatus>> _loadDataStatuses(
    List<EdgeNode> edgeNodes,
  ) async {
    final Map<String, EdgeNodeDataStatus> loadedStatuses = {};
    for (int index = 0; index < edgeNodes.length; index++) {
      final node = edgeNodes[index];
      try {
        final status = await widget.api.getEdgeNodeDataStatus(node.nodeId);
        loadedStatuses[node.nodeId] = status;
      } catch (_) {}
    }
    return loadedStatuses;
  }

  Future<void> _toggleNode(String nodeId, bool enabled) async {
    try {
      final stepUp = await AdminStepUpAuthorization.obtain(
        context,
        widget.api,
        title: '修改节点启用状态需要管理员确认',
      );
      if (stepUp == null) return;
      await widget.api.toggleEdgeNode(nodeId, enabled, stepUpToken: stepUp);
      _loadData();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('操作失败: $e')),
        );
      }
    }
  }

  Future<void> _deleteNode(String nodeId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除节点 $nodeId 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      if (!mounted) return;
      final stepUp = await AdminStepUpAuthorization.obtain(
        context,
        widget.api,
        title: '删除节点需要管理员确认',
      );
      if (stepUp == null) return;
      await widget.api.deleteEdgeNode(nodeId, stepUpToken: stepUp);
      _loadData();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('删除失败: $e')),
        );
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
              const Text(
                '边缘节点管理',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: _showApiEgressDialog,
                icon: const Icon(Icons.alt_route),
                label: const Text('API 出口配置'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _showAddNodeDialog,
                icon: const Icon(Icons.add_link),
                label: const Text('新增节点'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh),
                label: const Text('刷新'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : _buildList(),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (nodes.isEmpty) {
      return const Center(child: Text('暂无边缘节点配置'));
    }
    const pinScope = 'edge_nodes';
    return AdminPinScopeBuilder(
      builder: (context) {
        final displayNodes = AdminLocalPinStore.instance.sortWithPinned(
          pinScope,
          nodes,
          (n) => n.nodeId,
        );
        return ListView.builder(
          itemCount: displayNodes.length,
          itemBuilder: (context, index) {
            final node = displayNodes[index];
            final pinned = AdminLocalPinStore.instance.isPinned(
              pinScope,
              node.nodeId,
            );
            final dataStatus = dataStatuses[node.nodeId];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.router,
                          color: node.status == 'ONLINE'
                              ? Colors.green
                              : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        if (pinned) ...[
                          const AdminPinnedBadge(),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          node.name.isNotEmpty ? node.name : node.nodeId,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        AdminPinButton(scope: pinScope, itemId: node.nodeId),
                        const SizedBox(width: 8),
                        _buildBadge(
                          node.region.code.toUpperCase(),
                          Colors.blue,
                        ),
                        const SizedBox(width: 4),
                        _buildBadge(
                          _connectionTypeLabel(node.connectionType),
                          Colors.orange,
                        ),
                        const SizedBox(width: 4),
                        if (node.certificateSerial != null)
                          _buildBadge(
                            node.certificateRevoked
                                ? '已吊销'
                                : (node.certificateExpiry != null &&
                                          node.certificateExpiry!.isBefore(
                                            DateTime.now(),
                                          )
                                      ? '已过期'
                                      : (node.isTrusted ? '可信' : '待连接')),
                            node.certificateRevoked
                                ? Colors.red
                                : (node.certificateExpiry != null &&
                                          node.certificateExpiry!.isBefore(
                                            DateTime.now(),
                                          )
                                      ? Colors.orange
                                      : (node.isTrusted
                                            ? Colors.green
                                            : Colors.blue)),
                          ),
                        const SizedBox(width: 4),
                        if (dataStatus != null)
                          _buildBadge(
                            node.connectionType == EdgeConnectionType.wesp
                                ? (dataStatus.primaryOnline
                                      ? 'WESP在线'
                                      : 'WESP待同步')
                                : (dataStatus.persistentChannelOnline
                                      ? '通道在线'
                                      : '通道离线'),
                            node.connectionType == EdgeConnectionType.wesp
                                ? (dataStatus.primaryOnline
                                      ? Colors.green
                                      : Colors.orange)
                                : (dataStatus.persistentChannelOnline
                                      ? Colors.green
                                      : Colors.red),
                          ),
                        const SizedBox(width: 4),
                        if (dataStatus != null && dataStatus.readOnly)
                          _buildBadge('只读', Colors.deepOrange),
                        const Spacer(),
                        Switch(
                          value: node.isEnabled,
                          onChanged: (val) => _toggleNode(node.nodeId, val),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('节点 ID: ${node.nodeId}'),
                    if (node.grpcAddress != null &&
                        node.grpcAddress!.isNotEmpty)
                      Text('地址: ${node.grpcAddress}'),
                    Text('状态: ${node.status}'),
                    if (dataStatus != null)
                      Text(
                        '数据状态: ${dataStatus.primaryOnline ? (node.connectionType == EdgeConnectionType.wesp ? 'WESP 在线' : '主节点在线') : (node.connectionType == EdgeConnectionType.wesp ? '等待主动同步' : '主节点离线')} / '
                        '${dataStatus.readOnly ? '只读' : '可写回源'}',
                      ),
                    if (dataStatus != null)
                      Text(
                        '在线率: 1小时 ${_formatListRate(dataStatus.availability?.lastHour)} / '
                        '24小时 ${_formatListRate(dataStatus.availability?.last24Hours)} / '
                        '7天 ${_formatListRate(dataStatus.availability?.last7Days)} / '
                        '30天 ${_formatListRate(dataStatus.availability?.last30Days)}',
                      ),
                    Text('最后活跃: ${_formatDate(node.lastHeartbeat)}'),
                    if (node.metrics.isNotEmpty)
                      Text('指标: ${node.metrics.toString()}'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _showEditDialog(node),
                          icon: const Icon(Icons.edit),
                          label: const Text('编辑'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _deleteNode(node.nodeId),
                          icon: const Icon(Icons.delete, color: Colors.red),
                          label: const Text(
                            '删除',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: () => _showDetailDialog(node),
                          icon: const Icon(Icons.analytics),
                          label: const Text('详情与同步'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Future<void> _showAddNodeDialog() async {
    final connected = await showDialog<bool>(
      context: context,
      builder: (_) => _AddEdgeNodeDialog(api: widget.api),
    );
    if (connected == true && mounted) await _loadData();
  }

  Future<void> _showEditDialog(EdgeNode? node) async {
    final isEdit = node != null;
    final isWesp = node?.connectionType == EdgeConnectionType.wesp;
    final idController = TextEditingController(text: node?.nodeId);
    final nameController = TextEditingController(text: node?.name ?? '');
    final externalUrlController = TextEditingController(
      text: node?.externalUrl,
    );
    final apiUrlController = TextEditingController(text: node?.apiUrl);
    final grpcAddressController = TextEditingController(
      text: node?.grpcAddress,
    );
    final ipController = TextEditingController();
    BlogRegion selectedRegion = node?.region ?? BlogRegion.global;
    EdgeConnectionType selectedConn =
        node?.connectionType ?? EdgeConnectionType.heartbeat;
    bool isEnabled = node?.isEnabled ?? true;
    int selectedPort = node?.edgeGrpcPort ?? (9001 + Random().nextInt(999));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isEdit ? '编辑边缘节点' : '新增节点'),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: idController,
                    enabled: !isEdit,
                    decoration: const InputDecoration(
                      labelText: '节点 ID (唯一标识)',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(labelText: '节点名称'),
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: externalUrlController,
                      decoration: const InputDecoration(
                        labelText: '外部访问地址',
                        hintText: 'https://edge.example.com',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: apiUrlController,
                      decoration: const InputDecoration(
                        labelText: 'API 通信地址',
                        hintText: 'http://edge-node:8081',
                      ),
                    ),
                    if (!isWesp) ...[
                      const SizedBox(height: 16),
                      TextField(
                        controller: grpcAddressController,
                        decoration: const InputDecoration(
                          labelText: 'gRPC 通信地址',
                          hintText: 'edge-node:9001 (主动连接模式必填)',
                        ),
                      ),
                    ],
                  ],
                  if (!isEdit &&
                      selectedConn == EdgeConnectionType.activePoll) ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: ipController,
                      decoration: const InputDecoration(
                        labelText: '节点 IP (主动连接模式必填)',
                        hintText: '例如: 192.168.1.100',
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        flex: isWesp ? 1 : 3,
                        child: DropdownButtonFormField<BlogRegion>(
                          initialValue: selectedRegion,
                          decoration: const InputDecoration(labelText: '所属区域'),
                          items: BlogRegion.values
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e,
                                  child: Text(e.displayName),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setDialogState(() => selectedRegion = v!),
                        ),
                      ),
                      if (!isWesp) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: selectedPort.toString(),
                            decoration: const InputDecoration(
                              labelText: 'gRPC 端口',
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) {
                              int parsed = int.tryParse(v) ?? selectedPort;
                              if (parsed > 0 && parsed < 65536) {
                                setDialogState(() => selectedPort = parsed);
                              }
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (!isWesp) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<EdgeConnectionType>(
                      initialValue: selectedConn,
                      decoration: const InputDecoration(labelText: '连接模式'),
                      items: EdgeConnectionType.values
                          .map(
                            (e) => DropdownMenuItem(
                              value: e,
                              child: Text(
                                e == EdgeConnectionType.wesp
                                    ? 'WESP 主动 HTTPS（推荐）'
                                    : (e == EdgeConnectionType.heartbeat
                                          ? '旧心跳上报 (从→主)'
                                          : '旧主动轮询 (主→从)'),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setDialogState(() => selectedConn = v!),
                    ),
                  ],
                  if (isEdit) ...[
                    const SizedBox(height: 16),
                    SwitchListTile(
                      title: const Text('是否启用'),
                      value: isEnabled,
                      onChanged: (v) => setDialogState(() => isEnabled = v),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                if (!isEdit && selectedConn == EdgeConnectionType.activePoll) {
                  if (ipController.text.trim().isEmpty) {
                    AdminFeedback.showSnackBar(
                      context,
                      const SnackBar(content: Text('使用主动轮询模式时必须填写节点 IP')),
                    );
                    return;
                  }
                }
                Navigator.pop(context, true);
              },
              child: Text(isEdit ? '保存' : '创建'),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true) return;

    final newNode = EdgeNode(
      nodeId: idController.text,
      name: nameController.text,
      externalUrl: externalUrlController.text.isEmpty
          ? null
          : externalUrlController.text,
      apiUrl: apiUrlController.text.isEmpty ? null : apiUrlController.text,
      grpcAddress: grpcAddressController.text.isEmpty
          ? null
          : grpcAddressController.text,
      region: selectedRegion,
      connectionType: selectedConn,
      metrics: {},
      status: node?.status ?? 'OFFLINE',
      isEnabled: isEnabled,
      edgeGrpcPort: isWesp ? null : selectedPort,
    );

    try {
      if (isEdit) {
        if (!mounted) return;
        final stepUp = await AdminStepUpAuthorization.obtain(
          context,
          widget.api,
          title: '修改节点配置需要管理员确认',
        );
        if (stepUp == null) return;
        await widget.api.updateEdgeNode(
          node.nodeId,
          newNode,
          stepUpToken: stepUp,
        );
        _loadData();
      } else {
        await widget.api.createEdgeNode(
          newNode,
          nodeIp: ipController.text.trim(),
        );
        _loadData();
        if (mounted) {
          _offerDownloadZip(idController.text);
        }
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('提交失败: $e')),
        );
      }
    }
  }

  Future<void> _offerDownloadZip(String nodeId) async {
    final download = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('节点创建成功'),
        content: const Text(
          '是否立即下载轻量边缘部署包？\n\n部署包包含 native-micro 镜像配置、证书和一键脚本，解压后执行 bash deploy.sh 即可启动边缘节点。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('稍后'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.download),
            label: const Text('下载部署包'),
          ),
        ],
      ),
    );

    if (download == true) {
      if (!mounted) return;
      _showDownloadProgressDialog(nodeId);
    }
  }

  Future<void> _showDownloadProgressDialog(String nodeId) async {
    double downloadProgress = 0;
    String downloadStatus = '准备下载...';
    bool downloadDone = false;
    Uint8List? zipBytes;
    String? downloadError;
    StateSetter? downloaderSetState;

    final dialogFuture = showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          downloaderSetState = setDialogState;
          return AlertDialog(
            title: Text(downloadDone ? '下载完成' : '正在下载部署包'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!downloadDone) ...[
                    LinearProgressIndicator(
                      value: downloadProgress > 0 ? downloadProgress : null,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      downloadStatus,
                      style: const TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ] else if (downloadError != null) ...[
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      downloadError,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ] else ...[
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.green,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '部署包已就绪',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '请选择保存方式：',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            if (zipBytes != null) {
                              web_helper.downloadFile(
                                zipBytes,
                                'windblog-edge-$nodeId.zip',
                                'application/zip',
                              );
                            }
                          },
                          icon: const Icon(Icons.folder_open),
                          label: const Text('保存到下载文件夹'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton.icon(
                          onPressed: () {
                            if (zipBytes != null) {
                              web_helper.saveFileWithPicker(
                                zipBytes,
                                'windblog-edge-$nodeId.zip',
                              );
                            }
                          },
                          icon: const Icon(Icons.folder),
                          label: const Text('选择保存位置'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  if (downloadDone && downloadError == null) {
                    AdminFeedback.showSnackBar(
                      context,
                      const SnackBar(content: Text('您随时可从节点详情中重新下载部署包')),
                    );
                  }
                  Navigator.pop(context);
                },
                child: const Text('关闭'),
              ),
            ],
          );
        },
      ),
    );

    try {
      zipBytes = await widget.api.downloadDeploymentZipWithProgress(
        nodeId,
        onProgress: (progress) {
          downloadProgress = progress;
          int percent = (progress * 100).toInt();
          downloadStatus = '正在下载 ($percent%)';
          downloaderSetState?.call(() {});
        },
        onStatus: (status) {
          downloadStatus = status;
          downloaderSetState?.call(() {});
        },
      );
      downloadProgress = 1.0;
      downloadDone = true;
      downloaderSetState?.call(() {});
    } catch (e) {
      downloadError = '下载失败: $e';
      downloadDone = true;
      downloaderSetState?.call(() {});
    }

    await dialogFuture;
  }

  Future<void> _showDetailDialog(EdgeNode node) async {
    showDialog(
      context: context,
      builder: (context) => _EdgeNodeDetailDialog(node: node, api: widget.api),
    );
  }
}

enum EdgeNodeInstallImageVariant {
  nativeMicro('native-micro', 'native-micro（轻量推荐）', 'latest'),
  native('native', 'native', 'latest-native'),
  jvm('jvm', 'jvm', 'latest-jvm');

  const EdgeNodeInstallImageVariant(
    this.value,
    this.displayLabel,
    this.defaultTag,
  );

  final String value;
  final String displayLabel;
  final String defaultTag;
}

class EdgeNodeInstallScriptBuilder {
  static const String defaultImageRepository =
      'docker.io/hhjmk/windblog_quarkus';
  static const int defaultHttpPort = 8081;

  static String sanitizeNodeId(String rawNodeId) {
    final trimmed = rawNodeId.trim();
    if (trimmed.isEmpty) {
      return 'edge-node-1';
    }
    final sanitized = trimmed
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return sanitized.isEmpty ? 'edge-node-1' : sanitized;
  }

  static int? extractPortFromUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.contains('://') ? trimmed : 'http://$trimmed';
    final uri = Uri.tryParse(normalized);
    if (uri == null || !uri.hasPort) return null;
    if (uri.port > 0 && uri.port <= 65535) {
      return uri.port;
    }
    return null;
  }

  static String _shellSingleQuote(String value) {
    return "'${value.replaceAll("'", "'\"'\"'")}'";
  }

  static String _sanitizeSingleLine(String value) {
    return value.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  }

  static String build({
    required String nodeId,
    required BlogRegion region,
    int httpPort = defaultHttpPort,
    EdgeNodeInstallImageVariant imageVariant =
        EdgeNodeInstallImageVariant.nativeMicro,
    String? customImage,
    String? targetUrl,
    String? externalUrl,
  }) {
    final safeNodeId = sanitizeNodeId(nodeId);
    final resolvedPort = (httpPort > 0 && httpPort <= 65535)
        ? httpPort
        : defaultHttpPort;
    final trimmedCustomImage = _sanitizeSingleLine(customImage ?? '');
    final resolvedImage = trimmedCustomImage.isNotEmpty
        ? trimmedCustomImage
        : '$defaultImageRepository:${imageVariant.defaultTag}';
    final trimmedExternal = _sanitizeSingleLine(externalUrl ?? '');
    final trimmedTarget = _sanitizeSingleLine(targetUrl ?? '');
    final resolvedPublicUrl = trimmedExternal.isNotEmpty
        ? trimmedExternal
        : (trimmedTarget.isNotEmpty
              ? trimmedTarget
              : 'http://127.0.0.1:$resolvedPort');
    final cookieSecure = resolvedPublicUrl.toLowerCase().startsWith('https://');
    final containerPrefix = 'windblog-edge-$safeNodeId';
    final installDir = './windblog-edge-$safeNodeId';

    final buffer = StringBuffer()
      ..writeln('#!/usr/bin/env bash')
      ..writeln('set -Eeuo pipefail')
      ..writeln()
      ..writeln('INSTALL_DIR=${_shellSingleQuote(installDir)}')
      ..writeln('NODE_ID=${_shellSingleQuote(safeNodeId)}')
      ..writeln('NODE_REGION=${_shellSingleQuote(region.code)}')
      ..writeln('EDGE_APP_HTTP_PORT=$resolvedPort')
      ..writeln('WINDBLOG_EDGE_IMAGE=${_shellSingleQuote(resolvedImage)}')
      ..writeln(
        'WINDBLOG_SITE_PUBLIC_URL=${_shellSingleQuote(resolvedPublicUrl)}',
      )
      ..writeln('COOKIE_SECURE=${cookieSecure ? 'true' : 'false'}')
      ..writeln()
      ..writeln(
        'if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then',
      )
      ..writeln('  compose=(docker compose)')
      ..writeln(
        'elif command -v podman >/dev/null 2>&1 && podman compose version >/dev/null 2>&1; then',
      )
      ..writeln('  compose=(podman compose)')
      ..writeln('elif command -v docker-compose >/dev/null 2>&1; then')
      ..writeln('  compose=(docker-compose)')
      ..writeln('else')
      ..writeln('  echo "需要 Docker Compose 或 Podman Compose。" >&2')
      ..writeln('  exit 1')
      ..writeln('fi')
      ..writeln()
      ..writeln('gen_secret() {')
      ..writeln('  if command -v openssl >/dev/null 2>&1; then')
      ..writeln('    openssl rand -hex 32')
      ..writeln('  else')
      ..writeln('    cat /proc/sys/kernel/random/uuid | tr -d "-"')
      ..writeln('  fi')
      ..writeln('}')
      ..writeln()
      ..writeln('mkdir -p "\${INSTALL_DIR}"')
      ..writeln('cd "\${INSTALL_DIR}"')
      ..writeln(
        'mkdir -p data/uploads data/wesp-blocks data/wesp-config data/rsa-keys',
      )
      ..writeln(
        'chmod 700 data/uploads data/wesp-blocks data/wesp-config data/rsa-keys',
      )
      ..writeln()
      ..writeln('if [[ ! -f .env ]]; then')
      ..writeln('  umask 077')
      ..writeln('  EDGE_DB_PASSWORD="\$(gen_secret)"')
      ..writeln('  EDGE_REDIS_PASSWORD="\$(gen_secret)"')
      ..writeln('  cat > .env <<EOF')
      ..writeln('EDGE_NODE_ID=\${NODE_ID}')
      ..writeln('WINDBLOG_NODE_ID=\${NODE_ID}')
      ..writeln('EDGE_NODE_REGION=\${NODE_REGION}')
      ..writeln('WINDBLOG_NODE_ROLE=edge')
      ..writeln('QUARKUS_PROFILE=edge')
      ..writeln('WINDBLOG_EDGE_LIGHTWEIGHT=true')
      ..writeln('WINDBLOG_EDGE_IMAGE=\${WINDBLOG_EDGE_IMAGE}')
      ..writeln('WINDBLOG_EDGE_IMAGE_VARIANT=${imageVariant.value}')
      ..writeln('EDGE_APP_HTTP_PORT=\${EDGE_APP_HTTP_PORT}')
      ..writeln('WINDBLOG_SITE_PUBLIC_URL=\${WINDBLOG_SITE_PUBLIC_URL}')
      ..writeln('CORS_ORIGINS=\${WINDBLOG_SITE_PUBLIC_URL}')
      ..writeln('COOKIE_SECURE=\${COOKIE_SECURE}')
      ..writeln('WINDBLOG_WESP_ENABLED=true')
      ..writeln('WINDBLOG_WESP_CONFIG_FILE=/work/wesp-config/wesp-config.json')
      ..writeln('WINDBLOG_WESP_BLOCK_STORE=/work/wesp-blocks')
      ..writeln('MEDIA_UPLOAD_DIR=/work/uploads')
      ..writeln('WINDBLOG_OUTBOX_ENABLED=false')
      ..writeln('WIND_BLOG_MEDIA_VIRUS_SCAN_ENABLED=false')
      ..writeln('WIND_BLOG_MEDIA_VIRUS_SCAN_REQUIRED=false')
      ..writeln('WINDBLOG_STORAGE_METRICS_ENABLED=false')
      ..writeln('WINDBLOG_LOG_COMPRESSION_ENABLED=false')
      ..writeln('QUARKUS_LOG_FILE_ENABLED=false')
      ..writeln('EDGE_DB_IMAGE=postgres:18-alpine')
      ..writeln('EDGE_DB_USER=windblog')
      ..writeln('EDGE_DB_PASSWORD=\${EDGE_DB_PASSWORD}')
      ..writeln('EDGE_DB_NAME=windblog_edge')
      ..writeln(
        'EDGE_DATASOURCE_URL=jdbc:postgresql://edge-db:5432/windblog_edge',
      )
      ..writeln('EDGE_REDIS_PASSWORD=\${EDGE_REDIS_PASSWORD}')
      ..writeln(
        'EDGE_REDIS_URL=redis://:\${EDGE_REDIS_PASSWORD}@edge-redis:6379',
      )
      ..writeln('ADMIN_JWT_SECRET=\$(gen_secret)')
      ..writeln('USER_JWT_SECRET=\$(gen_secret)')
      ..writeln('SECURITY_EVENT_HASH_SECRET=\$(gen_secret)')
      ..writeln('GRAFANA_JWT_SECRET=\$(gen_secret)')
      ..writeln('EOF')
      ..writeln('fi')
      ..writeln()
      ..writeln("cat > docker-compose.yml <<'EOF'")
      ..writeln('services:')
      ..writeln('  edge-db:')
      ..writeln('    container_name: $containerPrefix-db')
      ..writeln('    image: \${EDGE_DB_IMAGE:-postgres:18-alpine}')
      ..writeln('    restart: unless-stopped')
      ..writeln('    cpus: "0.50"')
      ..writeln('    mem_limit: 256m')
      ..writeln('    networks:')
      ..writeln('      - app-network')
      ..writeln('    environment:')
      ..writeln('      POSTGRES_USER: \${EDGE_DB_USER}')
      ..writeln('      POSTGRES_PASSWORD: \${EDGE_DB_PASSWORD}')
      ..writeln('      POSTGRES_DB: \${EDGE_DB_NAME}')
      ..writeln('    volumes:')
      ..writeln('      - edge-db-data-$safeNodeId:/var/lib/postgresql')
      ..writeln('    healthcheck:')
      ..writeln(
        '      test: ["CMD-SHELL", "pg_isready -U \$\$POSTGRES_USER -d \$\$POSTGRES_DB"]',
      )
      ..writeln('      interval: 10s')
      ..writeln('      timeout: 5s')
      ..writeln('      retries: 5')
      ..writeln()
      ..writeln('  edge-redis:')
      ..writeln('    container_name: $containerPrefix-redis')
      ..writeln('    image: redis:8-alpine')
      ..writeln('    restart: unless-stopped')
      ..writeln('    cpus: "0.25"')
      ..writeln('    mem_limit: 96m')
      ..writeln('    networks:')
      ..writeln('      - app-network')
      ..writeln('    volumes:')
      ..writeln('      - edge-redis-data-$safeNodeId:/data')
      ..writeln('    environment:')
      ..writeln('      REDIS_PASSWORD: \${EDGE_REDIS_PASSWORD}')
      ..writeln(
        '    command: ["redis-server", "--appendonly", "yes", "--bind", "0.0.0.0", "--requirepass", "\${EDGE_REDIS_PASSWORD}"]',
      )
      ..writeln('    healthcheck:')
      ..writeln(
        '      test: ["CMD-SHELL", "redis-cli -a \\"\$\$REDIS_PASSWORD\\" ping | grep PONG"]',
      )
      ..writeln('      interval: 10s')
      ..writeln('      timeout: 5s')
      ..writeln('      retries: 5')
      ..writeln()
      ..writeln('  edge-node:')
      ..writeln('    container_name: $containerPrefix-node')
      ..writeln('    image: \${WINDBLOG_EDGE_IMAGE}')
      ..writeln('    restart: unless-stopped')
      ..writeln('    cpus: "1.00"')
      ..writeln('    mem_limit: 384m')
      ..writeln(
        '    user: "\${EDGE_RUNTIME_UID:-1000}:\${EDGE_RUNTIME_GID:-1000}"',
      )
      ..writeln('    networks:')
      ..writeln('      - app-network')
      ..writeln('    ports:')
      ..writeln('      - "\${EDGE_APP_HTTP_PORT}:8081"')
      ..writeln('    volumes:')
      ..writeln('      - ./data/uploads:/work/uploads')
      ..writeln('      - ./data/wesp-blocks:/work/wesp-blocks')
      ..writeln('      - ./data/wesp-config:/work/wesp-config')
      ..writeln('      - ./data/rsa-keys:/work/rsa_keys')
      ..writeln('    env_file:')
      ..writeln('      - .env')
      ..writeln('    environment:')
      ..writeln('      - QUARKUS_HTTP_PORT=8081')
      ..writeln('      - QUARKUS_DATASOURCE_JDBC_URL=\${EDGE_DATASOURCE_URL}')
      ..writeln('      - QUARKUS_DATASOURCE_USERNAME=\${EDGE_DB_USER}')
      ..writeln('      - QUARKUS_DATASOURCE_PASSWORD=\${EDGE_DB_PASSWORD}')
      ..writeln('      - QUARKUS_REDIS_HOSTS=\${EDGE_REDIS_URL}')
      ..writeln('    depends_on:')
      ..writeln('      edge-db:')
      ..writeln('        condition: service_healthy')
      ..writeln('      edge-redis:')
      ..writeln('        condition: service_healthy')
      ..writeln()
      ..writeln('networks:')
      ..writeln('  app-network:')
      ..writeln('    driver: bridge')
      ..writeln()
      ..writeln('volumes:')
      ..writeln('  edge-db-data-$safeNodeId:')
      ..writeln('  edge-redis-data-$safeNodeId:')
      ..writeln('EOF')
      ..writeln()
      ..writeln('export EDGE_RUNTIME_UID="\${EDGE_RUNTIME_UID:-\$(id -u)}"')
      ..writeln('export EDGE_RUNTIME_GID="\${EDGE_RUNTIME_GID:-\$(id -g)}"')
      ..writeln('"\${compose[@]}" pull edge-db edge-redis edge-node')
      ..writeln('"\${compose[@]}" up -d --remove-orphans')
      ..writeln()
      ..writeln('if command -v curl >/dev/null 2>&1; then')
      ..writeln('  for _ in \$(seq 1 60); do')
      ..writeln(
        '    if curl -fsS --max-time 3 "http://127.0.0.1:\${EDGE_APP_HTTP_PORT}/q/health/ready" >/dev/null; then',
      )
      ..writeln('      echo "边缘节点已就绪: http://127.0.0.1:\${EDGE_APP_HTTP_PORT}"')
      ..writeln('      echo "请先完成该节点的管理员初始化，再返回主节点弹窗点击“测试连接”完成 WESP 接入。"')
      ..writeln('      exit 0')
      ..writeln('    fi')
      ..writeln('    sleep 2')
      ..writeln('  done')
      ..writeln('  echo "边缘节点健康检查超时，请检查容器日志。" >&2')
      ..writeln('  "\${compose[@]}" logs --tail 80 edge-node >&2 || true')
      ..writeln('  exit 1')
      ..writeln('fi');

    return buffer.toString();
  }
}

class _AddEdgeNodeDialog extends StatefulWidget {
  const _AddEdgeNodeDialog({required this.api});

  final AdminApiClient api;

  @override
  State<_AddEdgeNodeDialog> createState() => _AddEdgeNodeDialogState();
}

class _AddEdgeNodeDialogState extends State<_AddEdgeNodeDialog> {
  late final TextEditingController _idController;
  late final TextEditingController _nameController;
  late final TextEditingController _targetController;
  late final TextEditingController _externalController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _installPortController;
  late final TextEditingController _customImageController;

  BlogRegion _selectedRegion = BlogRegion.global;
  EdgeNodeInstallImageVariant _imageVariant =
      EdgeNodeInstallImageVariant.nativeMicro;
  int _phase = 0;
  bool _loading = false;
  bool _showInstallPreview = true;
  bool _portEditedManually = false;
  bool _copiedScript = false;
  Timer? _copiedResetTimer;
  String? _reachableUrl;

  bool get _probing => _phase == 0;

  int get _resolvedInstallPort {
    final parsed = int.tryParse(_installPortController.text.trim());
    if (parsed != null && parsed > 0 && parsed <= 65535) {
      return parsed;
    }
    return EdgeNodeInstallScriptBuilder.defaultHttpPort;
  }

  String get _generatedInstallScript => EdgeNodeInstallScriptBuilder.build(
    nodeId: _idController.text,
    region: _selectedRegion,
    httpPort: _resolvedInstallPort,
    imageVariant: _imageVariant,
    customImage: _customImageController.text,
    targetUrl: _targetController.text,
    externalUrl: _externalController.text,
  );

  @override
  void initState() {
    super.initState();
    _idController = TextEditingController();
    _nameController = TextEditingController();
    _targetController = TextEditingController();
    _externalController = TextEditingController();
    _usernameController = TextEditingController();
    _passwordController = TextEditingController();
    _installPortController = TextEditingController(
      text: EdgeNodeInstallScriptBuilder.defaultHttpPort.toString(),
    );
    _customImageController = TextEditingController();

    _idController.addListener(_onInstallConfigChanged);
    _targetController.addListener(_onTargetUrlChanged);
    _externalController.addListener(_onInstallConfigChanged);
    _installPortController.addListener(_onInstallConfigChanged);
    _customImageController.addListener(_onInstallConfigChanged);
  }

  void _onInstallConfigChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _onTargetUrlChanged() {
    if (!_portEditedManually) {
      final extractedPort = EdgeNodeInstallScriptBuilder.extractPortFromUrl(
        _targetController.text,
      );
      if (extractedPort != null &&
          _installPortController.text.trim() != extractedPort.toString()) {
        _installPortController.text = extractedPort.toString();
      }
    }
    _onInstallConfigChanged();
  }

  Future<void> _copyInstallScript() async {
    final script = _generatedInstallScript;
    await Clipboard.setData(ClipboardData(text: script));
    _copiedResetTimer?.cancel();
    if (!mounted) return;
    setState(() => _copiedScript = true);
    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedScript = false);
      }
    });
    AdminFeedback.showSnackBar(
      context,
      const SnackBar(content: Text('安装脚本已复制到剪贴板')),
    );
  }

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _idController.removeListener(_onInstallConfigChanged);
    _targetController.removeListener(_onTargetUrlChanged);
    _externalController.removeListener(_onInstallConfigChanged);
    _installPortController.removeListener(_onInstallConfigChanged);
    _customImageController.removeListener(_onInstallConfigChanged);
    _idController.dispose();
    _nameController.dispose();
    _targetController.dispose();
    _externalController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _installPortController.dispose();
    _customImageController.dispose();
    super.dispose();
  }

  Future<void> _probe() async {
    if (_idController.text.trim().isEmpty ||
        _targetController.text.trim().isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('节点 ID 和目标节点地址不能为空')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final result = await widget.api.probeEdgeNode(_targetController.text);
      if (result['reachable'] != true) {
        throw Exception(result['message']?.toString() ?? '目标节点不可达');
      }
      if (!mounted) return;
      setState(() {
        _reachableUrl = result['targetUrl']?.toString();
        _phase = 1;
      });
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('目标节点不可达: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect() async {
    if (_usernameController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('目标管理员账号和密码不能为空')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final stepUp = await AdminStepUpAuthorization.obtain(
        context,
        widget.api,
        title: '新增边缘节点需要管理员确认',
      );
      if (!mounted || stepUp == null) return;

      await widget.api.connectEdgeNode(
        nodeId: _idController.text.trim(),
        nodeName: _nameController.text.trim(),
        region: _selectedRegion,
        targetUrl: _targetController.text.trim(),
        externalUrl: _externalController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text,
        stepUpToken: stepUp,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('登录并连接失败: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _buildInstallScriptSection(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final script = _generatedInstallScript;

    return Container(
      key: const Key('edge_node_install_script_section'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.terminal, size: 18, color: colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '边缘节点安装脚本',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
              FilledButton.tonalIcon(
                key: const Key('copy_edge_install_script_button'),
                onPressed: _copyInstallScript,
                icon: Icon(_copiedScript ? Icons.check : Icons.copy, size: 16),
                label: Text(_copiedScript ? '已复制' : '一键复制安装脚本'),
              ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('toggle_edge_install_script_preview_button'),
                tooltip: _showInstallPreview ? '收起安装命令预览' : '展开安装命令预览',
                onPressed: () {
                  setState(() => _showInstallPreview = !_showInstallPreview);
                },
                icon: Icon(
                  _showInstallPreview ? Icons.expand_less : Icons.expand_more,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '若目标服务器尚未部署边缘节点，可先复制以下脚本在目标服务器执行；就绪并初始化管理员后，再点击“测试连接”接入。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<EdgeNodeInstallImageVariant>(
                  key: const Key('edge_install_variant_dropdown'),
                  initialValue: _imageVariant,
                  decoration: const InputDecoration(
                    labelText: '镜像变体',
                    isDense: true,
                  ),
                  items: EdgeNodeInstallImageVariant.values
                      .map(
                        (variant) => DropdownMenuItem(
                          value: variant,
                          child: Text(variant.displayLabel),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _imageVariant = value);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  key: const Key('edge_install_port_field'),
                  controller: _installPortController,
                  decoration: const InputDecoration(
                    labelText: '监听端口',
                    isDense: true,
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _portEditedManually = true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('edge_install_custom_image_field'),
            controller: _customImageController,
            decoration: InputDecoration(
              labelText: '自定义镜像（可选）',
              hintText:
                  '${EdgeNodeInstallScriptBuilder.defaultImageRepository}:${_imageVariant.defaultTag}',
              isDense: true,
            ),
          ),
          if (_showInstallPreview) ...[
            const SizedBox(height: 10),
            Container(
              key: const Key('edge_node_install_script_preview'),
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 220),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText(
                    script,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_probing ? '新增节点' : '登录目标节点'),
      content: SizedBox(
        width: _probing ? 680 : 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_probing) ...[
                const Text('填写目标节点基本信息后，先进行可达性检查；检查通过后再输入目标管理员账号和密码。'),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('add_edge_node_id_field'),
                  controller: _idController,
                  decoration: const InputDecoration(labelText: '节点 ID（唯一）'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: '节点名称（可选）'),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('add_edge_node_target_url_field'),
                  controller: _targetController,
                  decoration: const InputDecoration(
                    labelText: '目标节点地址',
                    hintText: 'http://127.0.0.1:58181',
                    helperText: '容器部署时填写目标节点发布的 HTTP 地址；本机回环地址会自动兼容。',
                  ),
                  keyboardType: TextInputType.url,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _externalController,
                  decoration: const InputDecoration(labelText: '节点展示地址（可选）'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<BlogRegion>(
                  initialValue: _selectedRegion,
                  decoration: const InputDecoration(labelText: '所属区域'),
                  items: BlogRegion.values
                      .map(
                        (region) => DropdownMenuItem(
                          value: region,
                          child: Text(region.displayName),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedRegion = value);
                    }
                  },
                ),
                const SizedBox(height: 16),
                _buildInstallScriptSection(context),
              ] else ...[
                Text('已连接到 ${_reachableUrl ?? _targetController.text.trim()}'),
                const SizedBox(height: 8),
                const Text('请输入目标节点的管理员账号和密码。凭据只用于本次登录和连接引导，不会保存。'),
                const SizedBox(height: 12),
                TextField(
                  controller: _usernameController,
                  decoration: const InputDecoration(labelText: '目标管理员账号'),
                  autofocus: true,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: '目标管理员密码'),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton.icon(
          onPressed: _loading ? null : (_probing ? _probe : _connect),
          icon: _loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(_probing ? Icons.link : Icons.login),
          label: Text(_probing ? '测试连接' : '登录并连接'),
        ),
      ],
    );
  }
}

String _formatDate(DateTime? dt) {
  if (dt == null) return '从未活跃';
  final localDt = dt.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${localDt.year}-${two(localDt.month)}-${two(localDt.day)} ${two(localDt.hour)}:${two(localDt.minute)}:${two(localDt.second)}';
}

String _formatListRate(EdgeNodeAvailabilityRate? rate) {
  if (rate == null || rate.onlineRate == null) {
    return '暂无';
  }
  return '${rate.onlineRate!.toStringAsFixed(1)}%';
}

String _connectionTypeLabel(EdgeConnectionType type) {
  switch (type) {
    case EdgeConnectionType.wesp:
      return 'WESP 主动 HTTPS';
    case EdgeConnectionType.heartbeat:
      return '旧心跳';
    case EdgeConnectionType.activePoll:
      return '旧主动轮询';
  }
}

class _EdgeNodeDetailDialog extends StatefulWidget {
  final EdgeNode node;
  final AdminApiClient api;

  const _EdgeNodeDetailDialog({required this.node, required this.api});

  @override
  State<_EdgeNodeDetailDialog> createState() => _EdgeNodeDetailDialogState();
}

class _EdgeNodeDetailDialogState extends State<_EdgeNodeDetailDialog> {
  EdgeNode? detailedNode;
  EdgeSyncStatus? syncStatus;
  EdgeNodeDataStatus? dataStatus;
  EdgeNodeAvailabilityHistory? availabilityHistory;
  Timer? _timer;
  bool _forceSync = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _refreshStatus(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final n = await widget.api.getEdgeNode(widget.node.nodeId);
      final d = await widget.api.getEdgeNodeDataStatus(widget.node.nodeId);
      final h = await widget.api.getEdgeNodeAvailabilityHistory(
        widget.node.nodeId,
      );
      if (mounted) {
        setState(() {
          detailedNode = n;
          dataStatus = d;
          availabilityHistory = h;
          syncStatus = d.syncProgress;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _refreshStatus() async {
    try {
      final d = await widget.api.getEdgeNodeDataStatus(widget.node.nodeId);
      if (mounted) {
        setState(() {
          dataStatus = d;
          syncStatus = d.syncProgress;
        });
      }
    } catch (_) {}
  }

  Future<void> _startSync() async {
    try {
      final stepUp = await AdminStepUpAuthorization.obtain(
        context,
        widget.api,
        title: '触发全量同步需要管理员确认',
      );
      if (stepUp == null) return;
      await widget.api.triggerEdgeNodeSync(
        widget.node.nodeId,
        force: _forceSync,
        stepUpToken: stepUp,
      );
      _refreshStatus();
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          const SnackBar(content: Text('已触发全量同步')),
        );
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('触发同步失败: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final node = detailedNode ?? widget.node;
    return AlertDialog(
      title: Text('节点详情: ${node.name}'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSectionTitle('基本信息'),
              _buildInfoRow('节点 ID', node.nodeId),
              _buildInfoRow('外部访问', node.externalUrl ?? 'N/A'),
              _buildInfoRow('API 地址', node.apiUrl ?? 'N/A'),
              _buildInfoRow('gRPC 地址', node.grpcAddress ?? 'N/A'),
              _buildInfoRow(
                '状态',
                node.status,
                color: node.status == 'ONLINE' ? Colors.green : Colors.red,
              ),
              _buildInfoRow('区域', node.region.displayName),
              _buildInfoRow('连接模式', node.connectionType.name),
              const Divider(),
              _buildSectionTitle('数据通道'),
              if (dataStatus == null)
                const Text('暂无数据通道状态')
              else ...[
                _buildInfoRow(
                  '持久通道',
                  dataStatus!.persistentChannelOnline ? '在线' : '离线',
                  color: dataStatus!.persistentChannelOnline
                      ? Colors.green
                      : Colors.red,
                ),
                _buildInfoRow(
                  '主节点',
                  dataStatus!.primaryOnline ? '在线' : '离线',
                  color: dataStatus!.primaryOnline ? Colors.green : Colors.red,
                ),
                _buildInfoRow(
                  '写入模式',
                  dataStatus!.readOnly ? '只读' : '写请求回源主节点',
                  color: dataStatus!.readOnly
                      ? Colors.deepOrange
                      : Colors.green,
                ),
                if (dataStatus!.readOnlyMessage.isNotEmpty)
                  _buildInfoRow('只读原因', dataStatus!.readOnlyMessage),
                _buildInfoRow(
                  '通道建立',
                  _formatDate(dataStatus!.channelConnectedAt),
                ),
              ],
              const Divider(),
              _buildSectionTitle('在线率'),
              _buildAvailabilitySection(),
              if (node.connectionType == EdgeConnectionType.wesp) ...[
                const Divider(),
                _buildSectionTitle('WESP 安全与同步'),
                _buildInfoRow('认证方式', '目标管理员登录引导 + HTTPS 主动同步'),
                _buildInfoRow('入站端口', '无需开放（家庭主节点仅主动发起连接）'),
                _buildInfoRow('离线策略', '边缘节点本地自治；上线后按游标补传变更'),
                _buildInfoRow('附件同步', '分块、断点续传、校验后原子落盘'),
              ] else ...[
                const Divider(),
                _buildSectionTitle('安全与证书'),
                _buildInfoRow(
                  '可信状态',
                  node.certificateSerial == null
                      ? '未授信'
                      : (node.certificateRevoked
                            ? '已吊销'
                            : (node.isTrusted ? '可信' : '已签发，待连接')),
                  color: node.certificateRevoked
                      ? Colors.red
                      : (node.certificateSerial == null
                            ? Colors.grey
                            : (node.isTrusted ? Colors.green : Colors.blue)),
                ),
                if (node.certificateSerial != null) ...[
                  _buildInfoRow('主证书序列号', node.certificateSerial!),
                  _buildInfoRow('主证书过期', _formatDate(node.certificateExpiry)),
                ],
                if (node.certificateBackupSerial != null) ...[
                  _buildInfoRow('备用证书序列号', node.certificateBackupSerial!),
                  _buildInfoRow(
                    '备用证书过期',
                    _formatDate(node.certificateBackupExpiry),
                  ),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _showCertificateSetup(node),
                    icon: const Icon(Icons.security),
                    label: const Text('管理证书与部署指引'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: dataStatus?.persistentChannelOnline == true
                        ? () => _renewCertificate(node)
                        : null,
                    icon: const Icon(Icons.autorenew),
                    label: const Text('手动续签证书'),
                  ),
                ),
                if (dataStatus?.persistentChannelOnline != true)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      '节点持久通道在线后才能安全续签',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),
              ],
              const Divider(),
              _buildSectionTitle('运行指标'),
              if (_mergedMetrics(node).isEmpty)
                const Text('暂无指标数据', style: TextStyle(color: Colors.grey))
              else
                ..._mergedMetrics(
                  node,
                ).entries.map((e) => _buildInfoRow(e.key, e.value)),
              const Divider(),
              _buildSectionTitle('同步状态'),
              if (syncStatus == null)
                const Text('无活跃同步任务')
              else ...[
                _buildInfoRow('当前阶段', syncStatus!.status),
                _buildInfoRow(
                  '进度',
                  '${syncStatus!.processed} / ${syncStatus!.total}',
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: syncStatus!.progress),
                if (syncStatus!.lastError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '最后错误: ${syncStatus!.lastError}',
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                  ),
              ],
              const SizedBox(height: 16),
              CheckboxListTile(
                title: const Text('强一致性同步 (覆盖所有数据)'),
                subtitle: const Text('勾选后将强制重置节点数据并同步，用于解决排序不一致等持久性问题'),
                value: _forceSync,
                onChanged: (v) {
                  setState(() => _forceSync = v ?? false);
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
        FilledButton.icon(
          onPressed: syncStatus?.status == 'SYNCING' ? null : _startSync,
          icon: const Icon(Icons.sync),
          label: const Text('全量同步'),
        ),
      ],
    );
  }

  Widget _buildAvailabilitySection() {
    final rates = dataStatus?.availability ?? availabilityHistory?.rates;
    if (rates == null) {
      return const Text('暂无在线率数据', style: TextStyle(color: Colors.grey));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildRateCard('1小时', rates.lastHour),
            _buildRateCard('24小时', rates.last24Hours),
            _buildRateCard('7天', rates.last7Days),
            _buildRateCard('30天', rates.last30Days),
          ],
        ),
        const SizedBox(height: 12),
        if (availabilityHistory == null)
          const Text('暂无历史采样数据', style: TextStyle(color: Colors.grey))
        else
          _buildAvailabilityHistoryView(availabilityHistory!),
      ],
    );
  }

  Widget _buildRateCard(String label, EdgeNodeAvailabilityRate rate) {
    final value = _formatAvailabilityRate(rate);
    final color = _availabilityColor(rate.onlineRate);

    return Container(
      width: 108,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.28)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${rate.onlineSamples}/${rate.totalSamples} 样本',
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailabilityHistoryView(EdgeNodeAvailabilityHistory history) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              '心跳延迟趋势',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(width: 8),
            Text(
              '蓝线为状态新鲜度，红色短线表示离线',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 160,
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Theme.of(
              context,
            ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(6),
          ),
          child: CustomPaint(
            painter: _AvailabilityTimelinePainter(
              history.samples,
              from: history.from,
              to: history.to,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _AvailabilityCalendarGrid(days: history.calendarDays),
        const SizedBox(height: 10),
        _buildOnlinePeriods(history.onlinePeriods),
      ],
    );
  }

  Widget _buildOnlinePeriods(List<EdgeNodeOnlinePeriod> periods) {
    if (periods.isEmpty) {
      return const Text('暂无在线时段', style: TextStyle(color: Colors.grey));
    }

    final List<Widget> periodRows = [];
    final int startIndex = periods.length > 5 ? periods.length - 5 : 0;
    for (int index = periods.length - 1; index >= startIndex; index--) {
      final period = periods[index];
      periodRows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              const Icon(Icons.timeline, size: 16, color: Colors.green),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${_formatDate(period.startAt)}  至  ${_formatDate(period.endAt)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '最近在线时段',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 6),
        ...periodRows,
      ],
    );
  }

  String _formatAvailabilityRate(EdgeNodeAvailabilityRate rate) {
    if (rate.onlineRate == null) {
      return '暂无';
    }
    return '${rate.onlineRate!.toStringAsFixed(1)}%';
  }

  Color _availabilityColor(double? rate) {
    if (rate == null) {
      return Colors.grey;
    }
    if (rate >= 99.0) {
      return Colors.green;
    }
    if (rate >= 95.0) {
      return Colors.lightGreen;
    }
    if (rate >= 80.0) {
      return Colors.orange;
    }
    return Colors.red;
  }

  Future<void> _showCertificateSetup(EdgeNode node) async {
    bool isDownloading = false;
    double downloadProgress = 0;
    String downloadStatus = '';
    bool downloadDone = false;
    Uint8List? zipBytes;
    String? downloadError;
    StateSetter? certDownloaderSetState;
    String selectedImageVariant = 'native-micro';
    final imageReferenceController = TextEditingController(
      text: 'docker.io/hhjmk/windblog_quarkus:latest',
    );

    try {
      await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) {
            certDownloaderSetState = setDialogState;
            return AlertDialog(
              title: Text(downloadDone ? '下载完成' : '部署包下载'),
              content: SizedBox(
                width: 550,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('边缘节点需要通过 mTLS 双向认证才能与主节点通信。'),
                      const SizedBox(height: 12),
                      const Text(
                        '部署包包含以下内容：',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      const Text('  certs/  — 24h 主证书 + 72h 备用证书 + CA 根证书'),
                      const Text('  .env  — 预配置的环境变量'),
                      const Text('  docker-compose.yml  — 轻量 Compose 配置'),
                      const Text('  deploy.sh  — 自动拉取、启动和健康检查'),
                      const Text('  data/  — 媒体与 WESP 块持久化目录'),
                      const Text('  README.txt  — 部署步骤说明'),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: selectedImageVariant,
                        decoration: const InputDecoration(
                          labelText: '镜像变体',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'native-micro',
                            child: Text('Native Micro（推荐）'),
                          ),
                          DropdownMenuItem(
                            value: 'native',
                            child: Text('Native'),
                          ),
                          DropdownMenuItem(value: 'jvm', child: Text('JVM')),
                        ],
                        onChanged: isDownloading
                            ? null
                            : (value) {
                                if (value == null) {
                                  return;
                                }
                                selectedImageVariant = value;
                                imageReferenceController.text =
                                    _defaultEdgeImageReference(value);
                                setDialogState(() {});
                              },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: imageReferenceController,
                        enabled: !isDownloading,
                        decoration: const InputDecoration(
                          labelText: '镜像完全限定名称',
                          hintText: 'docker.io/hhjmk/windblog_quarkus:latest',
                          helperText: '必须包含注册表或命名空间，以及 tag 或 digest',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (isDownloading) ...[
                        LinearProgressIndicator(
                          value: downloadProgress > 0 ? downloadProgress : null,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          downloadStatus,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Colors.grey,
                          ),
                        ),
                      ] else if (downloadDone && downloadError == null) ...[
                        const Icon(
                          Icons.check_circle_outline,
                          color: Colors.green,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '部署包已就绪',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '请选择保存方式：',
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () {
                                if (zipBytes != null) {
                                  web_helper.downloadFile(
                                    zipBytes!,
                                    'windblog-edge-${node.nodeId}.zip',
                                    'application/zip',
                                  );
                                }
                              },
                              icon: const Icon(Icons.folder_open),
                              label: const Text('保存到下载文件夹'),
                            ),
                            const SizedBox(width: 12),
                            FilledButton.icon(
                              onPressed: () {
                                if (zipBytes != null) {
                                  web_helper.saveFileWithPicker(
                                    zipBytes!,
                                    'windblog-edge-${node.nodeId}.zip',
                                  );
                                }
                              },
                              icon: const Icon(Icons.folder),
                              label: const Text('选择保存位置'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '部署步骤：',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        const Text('1. 将 ZIP 解压到目标服务器上'),
                        const Text('2. 进入解压后的目录'),
                        const Text('3. 如主节点地址不是 localhost，编辑 .env'),
                        const Text('4. 执行: docker compose up -d'),
                      ] else if (downloadError != null) ...[
                        const Icon(
                          Icons.error_outline,
                          color: Colors.red,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          downloadError!,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: () async {
                            downloadError = null;
                            isDownloading = true;
                            downloadProgress = 0;
                            setDialogState(() {});
                            zipBytes = await _performCertDownload(
                              node,
                              (p, s) {
                                downloadProgress = p;
                                downloadStatus = s;
                                certDownloaderSetState?.call(() {});
                              },
                              imageReference: imageReferenceController.text,
                              imageVariant: selectedImageVariant,
                            );
                            isDownloading = false;
                            if (zipBytes == null) {
                              downloadError = '下载失败，请检查网络后重试';
                            } else {
                              downloadDone = true;
                              downloadProgress = 1.0;
                            }
                            certDownloaderSetState?.call(() {});
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('重试'),
                        ),
                      ] else ...[
                        Center(
                          child: FilledButton.icon(
                            onPressed: () async {
                              isDownloading = true;
                              downloadProgress = 0;
                              downloadStatus = '正在生成部署包...';
                              setDialogState(() {});
                              zipBytes = await _performCertDownload(
                                node,
                                (p, s) {
                                  downloadProgress = p;
                                  downloadStatus = s;
                                  certDownloaderSetState?.call(() {});
                                },
                                imageReference: imageReferenceController.text,
                                imageVariant: selectedImageVariant,
                              );
                              isDownloading = false;
                              if (zipBytes == null) {
                                downloadError = '下载失败，请检查网络后重试';
                              } else {
                                downloadDone = true;
                                downloadProgress = 1.0;
                                _refresh();
                              }
                              setDialogState(() {});
                              certDownloaderSetState?.call(() {});
                            },
                            icon: const Icon(Icons.download),
                            label: const Text('生成并下载部署 ZIP'),
                          ),
                        ),
                      ],
                      if (node.certificateSerial != null &&
                          !node.certificateRevoked) ...[
                        const Divider(),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: const Text('确认吊销'),
                                content: const Text(
                                  '吊销证书后，该节点将无法再通过 mTLS 与主节点通信。确定要继续吗？',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('取消'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text(
                                      '确定吊销',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              try {
                                await widget.api.revokeEdgeNodeCertificate(
                                  node.nodeId,
                                );
                                if (!context.mounted) return;
                                Navigator.pop(context);
                                _refresh();
                              } catch (e) {
                                if (!context.mounted) return;
                                AdminFeedback.showSnackBar(
                                  context,
                                  SnackBar(content: Text('吊销失败: $e')),
                                );
                              }
                            }
                          },
                          icon: const Icon(Icons.block, color: Colors.red),
                          label: const Text(
                            '吊销当前证书',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('关闭'),
                ),
              ],
            );
          },
        ),
      );
    } finally {
      imageReferenceController.dispose();
    }
  }

  Future<void> _renewCertificate(EdgeNode node) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('手动续签证书'),
        content: const Text(
          '系统会通过当前安全通道下发新证书。安装成功后边缘节点会自动重启，并由 Docker 重新拉起。是否继续？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('开始续签'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    if (!mounted) {
      return;
    }
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => const AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('正在下发并安装新证书...')),
          ],
        ),
      ),
    );

    try {
      final renewedNode = await widget.api.issueEdgeNodeCertificate(
        node.nodeId,
      );
      if (!mounted) {
        return;
      }
      Navigator.pop(context);
      await _refresh();
      if (!mounted) {
        return;
      }
      AdminFeedback.showSnackBar(
        context,
        SnackBar(
          content: Text(
            '证书续签成功，新证书有效期至 ${_formatDate(renewedNode.certificateExpiry)}',
          ),
        ),
      );
    } catch (exception) {
      if (!mounted) {
        return;
      }
      Navigator.pop(context);
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text('证书续签失败: $exception')),
      );
    }
  }

  Future<Uint8List?> _performCertDownload(
    EdgeNode node,
    void Function(double progress, String status) onUpdate, {
    required String imageReference,
    required String imageVariant,
  }) async {
    try {
      final bytes = await widget.api.downloadDeploymentZipWithProgress(
        node.nodeId,
        imageReference: imageReference,
        imageVariant: imageVariant,
        onProgress: (p) => onUpdate(p, '正在下载 (${(p * 100).toInt()}%)'),
        onStatus: (s) => onUpdate(0, s),
      );
      return bytes;
    } catch (_) {
      return null;
    }
  }

  String _defaultEdgeImageReference(String imageVariant) {
    if (imageVariant == 'native') {
      return 'docker.io/hhjmk/windblog_quarkus:latest-native';
    }
    if (imageVariant == 'jvm') {
      return 'docker.io/hhjmk/windblog_quarkus:latest-jvm';
    }
    return 'docker.io/hhjmk/windblog_quarkus:latest';
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: const TextStyle(color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: color != null ? FontWeight.bold : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, String> _mergedMetrics(EdgeNode node) {
    if (dataStatus != null && dataStatus!.metrics.isNotEmpty) {
      return dataStatus!.metrics;
    }
    return node.metrics;
  }
}

class _AvailabilityTimelinePainter extends CustomPainter {
  _AvailabilityTimelinePainter(this.samples, {this.from, this.to});

  final List<EdgeNodeAvailabilitySamplePoint> samples;
  final DateTime? from;
  final DateTime? to;

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.12)
      ..style = PaintingStyle.fill;
    final curvePaint = Paint()
      ..color = Colors.blue.shade600
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final pointPaint = Paint()
      ..color = Colors.blue.shade700
      ..style = PaintingStyle.fill;
    final offlinePaint = Paint()
      ..color = Colors.redAccent
      ..strokeWidth = 2;

    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      backgroundPaint,
    );
    if (samples.isEmpty) {
      _drawCenteredText(canvas, size, '暂无采样');
      return;
    }

    final validTimes = samples
        .map((sample) => sample.sampledAt)
        .whereType<DateTime>()
        .toList();
    if (validTimes.isEmpty) {
      _drawCenteredText(canvas, size, '采样时间无效');
      return;
    }

    DateTime firstTime = from ?? validTimes.first;
    DateTime lastTime = to ?? validTimes.last;
    if (!lastTime.isAfter(firstTime)) {
      lastTime = firstTime.add(const Duration(minutes: 1));
    }
    final int totalMilliseconds = lastTime.difference(firstTime).inMilliseconds;
    final double chartLeft = 38;
    final double chartRight = size.width - 8;
    final double chartTop = 24;
    final double chartBottom = size.height - 24;
    final double chartHeight = chartBottom - chartTop;

    final latencyValues = samples
        .where((sample) => sample.online && sample.latencyMs != null)
        .map((sample) => sample.latencyMs!.toDouble())
        .toList();
    final double maxLatency = _niceMaxLatency(latencyValues);
    final gridPaint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    for (int index = 0; index <= 2; index++) {
      final double y = chartTop + chartHeight * index / 2;
      canvas.drawLine(Offset(chartLeft, y), Offset(chartRight, y), gridPaint);
    }
    _drawLabel(canvas, '延迟 ms', Offset(4, 3), Colors.grey.shade700);
    _drawLabel(canvas, '0', Offset(17, chartBottom - 6), Colors.grey.shade600);
    _drawLabel(
      canvas,
      '${maxLatency.round()}',
      Offset(4, chartTop - 7),
      Colors.grey.shade600,
    );

    DateTime? previousTime;
    int? previousLatency;
    for (int index = 0; index < samples.length; index++) {
      final sample = samples[index];
      final DateTime? sampledAt = sample.sampledAt;
      if (sampledAt == null) {
        continue;
      }

      final int sampleOffset = sampledAt.difference(firstTime).inMilliseconds;
      final double x =
          chartLeft +
          (chartRight - chartLeft) *
              (sampleOffset.clamp(0, totalMilliseconds).toDouble() /
                  totalMilliseconds.toDouble());
      if (!sample.online) {
        canvas.drawLine(
          Offset(x, chartBottom - 2),
          Offset(x, chartBottom - 9),
          offlinePaint,
        );
        previousTime = null;
        previousLatency = null;
        continue;
      }

      final latency = sample.latencyMs;
      if (latency == null) {
        previousTime = null;
        previousLatency = null;
        continue;
      }
      final double y =
          chartBottom -
          chartHeight * (latency.clamp(0, maxLatency).toDouble() / maxLatency);
      canvas.drawCircle(Offset(x, y), 2.5, pointPaint);
      if (previousTime != null && previousLatency != null) {
        final int previousOffset = previousTime
            .difference(firstTime)
            .inMilliseconds;
        final double previousX =
            chartLeft +
            (chartRight - chartLeft) *
                (previousOffset.clamp(0, totalMilliseconds).toDouble() /
                    totalMilliseconds.toDouble());
        final double previousY =
            chartBottom -
            chartHeight *
                (previousLatency.clamp(0, maxLatency).toDouble() / maxLatency);
        canvas.drawLine(Offset(previousX, previousY), Offset(x, y), curvePaint);
      }
      previousTime = sampledAt;
      previousLatency = latency;
    }

    if (latencyValues.isEmpty) {
      _drawCenteredText(canvas, size, '暂无延迟采样（等待下一次心跳）');
    }
    _drawLabel(
      canvas,
      '离线',
      Offset(chartRight - 30, chartBottom + 5),
      Colors.redAccent,
    );
  }

  double _niceMaxLatency(List<double> values) {
    if (values.isEmpty) return 100;
    final double maximum = values.reduce(max);
    final double step = maximum <= 1000 ? 50 : 100;
    return max(step, (maximum / step).ceil() * step);
  }

  void _drawCenteredText(Canvas canvas, Size size, String text) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(color: Colors.grey, fontSize: 12),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height - textPainter.height) / 2,
      ),
    );
  }

  void _drawLabel(Canvas canvas, String text, Offset offset, Color color) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _AvailabilityTimelinePainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.from != from ||
        oldDelegate.to != to;
  }
}

class _AvailabilityCalendarGrid extends StatelessWidget {
  const _AvailabilityCalendarGrid({required this.days});

  final List<EdgeNodeAvailabilityCalendarDay> days;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return const Text('暂无日历数据', style: TextStyle(color: Colors.grey));
    }

    final List<Widget> cells = [];
    for (int index = 0; index < days.length; index++) {
      final day = days[index];
      cells.add(
        Tooltip(
          message: _tooltipText(day),
          child: Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: _dayColor(day.onlineRate),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: Colors.black.withValues(alpha: 0.06)),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '30天在线日历',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 5, runSpacing: 5, children: cells),
        const SizedBox(height: 8),
        Row(
          children: [
            _legendItem('无数据', Colors.grey.shade300),
            const SizedBox(width: 10),
            _legendItem('低', Colors.red.shade300),
            const SizedBox(width: 10),
            _legendItem('中', Colors.orange.shade300),
            const SizedBox(width: 10),
            _legendItem('高', Colors.green.shade400),
          ],
        ),
      ],
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }

  String _tooltipText(EdgeNodeAvailabilityCalendarDay day) {
    if (day.onlineRate == null) {
      return '${day.date}: 暂无样本';
    }
    return '${day.date}: ${day.onlineRate!.toStringAsFixed(1)}% '
        '(${day.onlineSamples}/${day.totalSamples})';
  }

  Color _dayColor(double? rate) {
    if (rate == null) {
      return Colors.grey.shade300;
    }
    if (rate >= 99.0) {
      return Colors.green.shade500;
    }
    if (rate >= 95.0) {
      return Colors.lightGreen.shade400;
    }
    if (rate >= 80.0) {
      return Colors.orange.shade300;
    }
    return Colors.red.shade300;
  }
}

extension _EdgeNodesApiEgressExtension on _EdgeNodesPageState {
  Future<void> _showApiEgressDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => _WespApiEgressDialog(api: widget.api),
    );
  }
}

class _WespApiEgressDialog extends StatefulWidget {
  const _WespApiEgressDialog({required this.api});

  final AdminApiClient api;

  @override
  State<_WespApiEgressDialog> createState() => _WespApiEgressDialogState();
}

class _WespApiEgressDialogState extends State<_WespApiEgressDialog> {
  bool loading = true;
  bool saving = false;
  String? errorMessage;
  WespApiEgressConfig? config;
  Map<String, WespEgressRouteConfig> draftRoutes = {};
  final Map<String, WespEgressProbeResult> probeResults = {};
  final Set<String> probingNodes = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });
    try {
      final loaded = await widget.api.getWespApiEgressConfig();
      if (!mounted) return;
      setState(() {
        config = loaded;
        draftRoutes = Map<String, WespEgressRouteConfig>.from(loaded.routes);
        for (final service in loaded.services) {
          draftRoutes.putIfAbsent(
            service.key,
            () => WespEgressRouteConfig.empty(),
          );
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = '加载 WESP API 出口配置失败: $e';
        loading = false;
      });
    }
  }

  Future<void> _probeNode(String nodeId) async {
    final stepUp = await AdminStepUpAuthorization.obtain(
      context,
      widget.api,
      title: '探测 WESP 节点出口需要管理员确认',
    );
    if (stepUp == null || !mounted) return;
    setState(() => probingNodes.add(nodeId));
    try {
      final result = await widget.api.probeWespNodeEgress(
        nodeId,
        stepUpToken: stepUp,
      );
      if (!mounted) return;
      setState(() {
        probeResults[nodeId] = result;
      });
    } catch (e) {
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text('探测节点 $nodeId 失败: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => probingNodes.remove(nodeId));
      }
    }
  }

  Future<void> _save() async {
    final stepUp = await AdminStepUpAuthorization.obtain(
      context,
      widget.api,
      title: '保存 WESP API 出口路由需要管理员确认',
    );
    if (stepUp == null || !mounted) return;
    setState(() {
      saving = true;
      errorMessage = null;
    });
    try {
      final updated = await widget.api.updateWespApiEgressConfig(
        draftRoutes,
        stepUpToken: stepUp,
      );
      if (!mounted) return;
      setState(() {
        config = updated;
        draftRoutes = Map<String, WespEgressRouteConfig>.from(updated.routes);
        saving = false;
      });
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('WESP API 出口路由配置已保存')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        errorMessage = '保存失败: $e';
      });
    }
  }

  void _toggleNodeSelection(String serviceKey, String nodeId, bool selected) {
    final current = draftRoutes[serviceKey] ?? WespEgressRouteConfig.empty();
    final updatedIds = List<String>.from(current.nodeIds);
    if (selected) {
      if (!updatedIds.contains(nodeId)) {
        updatedIds.add(nodeId);
      }
    } else {
      updatedIds.remove(nodeId);
    }
    setState(() {
      draftRoutes[serviceKey] = current.copyWith(nodeIds: updatedIds);
    });
  }

  void _moveNodePriority(String serviceKey, String nodeId, int delta) {
    final current = draftRoutes[serviceKey] ?? WespEgressRouteConfig.empty();
    final updatedIds = List<String>.from(current.nodeIds);
    final idx = updatedIds.indexOf(nodeId);
    if (idx < 0) return;
    final nextIdx = idx + delta;
    if (nextIdx < 0 || nextIdx >= updatedIds.length) return;
    updatedIds.removeAt(idx);
    updatedIds.insert(nextIdx, nodeId);
    setState(() {
      draftRoutes[serviceKey] = current.copyWith(nodeIds: updatedIds);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('WESP API 出口代理配置'),
      content: SizedBox(
        width: 780,
        height: 560,
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (errorMessage != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text(
                        errorMessage!,
                        style: TextStyle(color: Colors.red.shade800),
                      ),
                    ),
                  _buildAvailableNodesSection(),
                  const Divider(height: 20),
                  Expanded(child: _buildServicesList()),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: (loading || saving) ? null : _save,
          child: saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('保存配置'),
        ),
      ],
    );
  }

  Widget _buildAvailableNodesSection() {
    final nodes = config?.availableNodes ?? const <WespEgressAvailableNode>[];
    if (nodes.isEmpty) {
      return const Text(
        '当前没有可用的 WESP 节点，请先在边缘节点管理中连接 WESP 节点。',
        style: TextStyle(color: Colors.orange),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '可用 WESP 出口节点',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: nodes.map((node) {
            final probe = probeResults[node.nodeId];
            final probing = probingNodes.contains(node.nodeId);
            final statusText = probe != null
                ? (probe.reachable && probe.enabled
                      ? '可用 ${probe.latencyMs}ms'
                      : probe.message)
                : '${node.region} · ${node.status}';
            return InputChip(
              label: Text('${node.name} (${node.nodeId}) [$statusText]'),
              avatar: Icon(
                probe != null
                    ? (probe.reachable && probe.enabled
                          ? Icons.check_circle
                          : Icons.error_outline)
                    : Icons.hub,
                size: 16,
                color: probe != null
                    ? (probe.reachable && probe.enabled
                          ? Colors.green
                          : Colors.red)
                    : (node.enabled && node.reachable
                          ? Colors.blue
                          : Colors.grey),
              ),
              onPressed: probing ? null : () => _probeNode(node.nodeId),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildServicesList() {
    final services = config?.services ?? const <WespEgressServiceDescriptor>[];
    final nodes = config?.availableNodes ?? const <WespEgressAvailableNode>[];
    return ListView.separated(
      itemCount: services.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final service = services[index];
        final route = draftRoutes[service.key] ?? WespEgressRouteConfig.empty();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${service.label} (${service.key})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            service.description,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: route.enabled,
                      onChanged: (value) {
                        setState(() {
                          draftRoutes[service.key] = route.copyWith(
                            enabled: value,
                          );
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: nodes.map((node) {
                    final selected = route.nodeIds.contains(node.nodeId);
                    return FilterChip(
                      selected: selected,
                      label: Text('${node.name} (${node.nodeId})'),
                      onSelected: (value) =>
                          _toggleNodeSelection(service.key, node.nodeId, value),
                    );
                  }).toList(),
                ),
                if (route.nodeIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      const Text('优先级顺序: ', style: TextStyle(fontSize: 12)),
                      for (int i = 0; i < route.nodeIds.length; i++)
                        Chip(
                          label: Text('${i + 1}. ${route.nodeIds[i]}'),
                          deleteIcon: const Icon(Icons.arrow_upward, size: 14),
                          onDeleted: i == 0
                              ? null
                              : () => _moveNodePriority(
                                  service.key,
                                  route.nodeIds[i],
                                  -1,
                                ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text('调度策略: '),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: route.strategy,
                      items: const [
                        DropdownMenuItem(
                          value: 'FAILOVER',
                          child: Text('主备故障转移 (FAILOVER)'),
                        ),
                        DropdownMenuItem(
                          value: 'ROUND_ROBIN',
                          child: Text('轮询负载均衡 (ROUND_ROBIN)'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() {
                          draftRoutes[service.key] = route.copyWith(
                            strategy: value,
                          );
                        });
                      },
                    ),
                    const Spacer(),
                    Checkbox(
                      value: route.fallbackToDirect,
                      onChanged: (value) {
                        setState(() {
                          draftRoutes[service.key] = route.copyWith(
                            fallbackToDirect: value == true,
                          );
                        });
                      },
                    ),
                    const Text('全部失败时回退主节点直连'),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
