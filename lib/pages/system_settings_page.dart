part of 'package:windblog_admin_flutter/main.dart';

class SystemSettingsPage extends StatefulWidget {
  const SystemSettingsPage({
    super.key,
    required this.api,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<SystemSettingsPage> createState() => _SystemSettingsPageState();
}

class _SystemSettingsPageState extends State<SystemSettingsPage> {
  bool _loading = true;
  String? _error;
  List<SystemSetting> _settings = [];
  String? _selectedGroup;
  Map<String, dynamic>? _mofhCallbackInfo;
  bool _testingMofh = false;

  // 主题管理状态
  List<Map<String, dynamic>> _themes = [];
  bool _loadingThemes = false;
  String? _themeError;
  String _uploadThemeId = '';
  String? _uploadingTheme;
  bool _scanningThemes = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loadedSettings = await widget.api.listSystemSettings();
      List<SystemSetting> list = [];
      for (SystemSetting loadedSetting in loadedSettings) {
        if (loadedSetting.configKey != 'elasticsearch') {
          list.add(loadedSetting);
        }
      }
      if (mounted) {
        setState(() {
          _settings = list;
          if (_settings.isNotEmpty) {
            bool selectedGroupExists = false;
            for (SystemSetting loadedSetting in _settings) {
              if (loadedSetting.groupName == _selectedGroup) {
                selectedGroupExists = true;
              }
            }
            if (!selectedGroupExists) {
              _selectedGroup = _settings.first.groupName;
            }
          }
        });
        if (list.any((s) => s.configKey == 'mofh_hosting')) {
          _loadMofhCallbackInfo();
        }
        if (list.any((s) => s.configKey == 'appearance')) {
          _loadThemes();
        }
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _scanThemes() async {
    setState(() {
      _scanningThemes = true;
      _themeError = null;
    });
    try {
      final list = await widget.api.scanThemes();
      if (mounted) {
        setState(() {
          _themes = list;
          _scanningThemes = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _themeError = '$e';
          _scanningThemes = false;
        });
      }
    }
  }

  Future<void> _loadThemes() async {
    setState(() {
      _loadingThemes = true;
      _themeError = null;
    });
    try {
      final list = await widget.api.listThemes();
      if (mounted) {
        setState(() {
          _themes = list;
          _loadingThemes = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _themeError = '$e';
          _loadingThemes = false;
        });
      }
    }
  }

  Future<void> _activateTheme(String id) async {
    try {
      await widget.api.activateTheme(id);
      await _load();
    } catch (e) {
      if (mounted) setState(() => _themeError = '$e');
    }
  }

  Future<void> _deleteTheme(String id) async {
    try {
      await widget.api.deleteTheme(id);
      await _loadThemes();
    } catch (e) {
      if (mounted) setState(() => _themeError = '$e');
    }
  }

  Future<void> _uploadTheme() async {
    final id = _uploadThemeId.trim();
    if (id.isEmpty) {
      setState(() => _themeError = '请输入主题 ID');
      return;
    }
    setState(() {
      _uploadingTheme = id;
      _themeError = null;
    });
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'css',
          'zip',
          'tar.gz',
          'tgz',
          'tar.xz',
          'tar.zst',
          'tzst',
        ],
        withData: true,
      );
      if (picked == null || picked.files.single.bytes == null) {
        if (mounted) setState(() => _uploadingTheme = null);
        return;
      }
      final file = picked.files.single;
      await widget.api.uploadTheme(
        id: id,
        bytes: file.bytes!,
        filename: file.name,
      );
      await _loadThemes();
      if (mounted) setState(() => _uploadThemeId = '');
    } catch (e) {
      if (mounted) setState(() => _themeError = '$e');
    } finally {
      if (mounted) setState(() => _uploadingTheme = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _settings.isEmpty) {
      return AdminPageScaffold(
        title: t(context, 'system_settings'),
        body: AdminStatusView.error(
          title: '加载系统设置失败',
          message: _error,
          action: FilledButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: Text(t(context, 'refresh')),
          ),
        ),
      );
    }

    final groups = _settings.map((s) => s.groupName).toSet().toList();
    if (AdminBreakpoints.isPhone(context)) {
      return _buildPhoneLayout(groups);
    }

    final isTablet = AdminBreakpoints.isTablet(context);
    final isWide = MediaQuery.sizeOf(context).width >= 1600;
    final navWidth = isTablet ? 190.0 : (isWide ? 240.0 : 220.0);

    return AdminPageScaffold(
      title: t(context, 'system_settings'),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: SizedBox(
              width: navWidth,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                children: groups.map((g) {
                  final isSelected = _selectedGroup == g;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      title: Text(
                        _getGroupLabel(g),
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selected: isSelected,
                      selectedTileColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.1),
                      selectedColor: Theme.of(context).colorScheme.primary,
                      onTap: () {
                        setState(() {
                          _selectedGroup = g;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(child: _buildSettingsContent()),
        ],
      ),
    );
  }

  Widget _buildPhoneLayout(List<String> groups) {
    return AdminPageScaffold(
      title: t(context, 'system_settings'),
      filters: groups.isEmpty
          ? null
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Row(
                  children: groups.map((groupName) {
                    final isSelected = _selectedGroup == groupName;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          _getGroupLabel(groupName),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        selected: isSelected,
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedGroup = groupName;
                            });
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
      body: _buildSettingsContent(),
    );
  }

  double _resolveMaxContentWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (AdminBreakpoints.isPhone(context)) {
      return double.infinity;
    }
    if (AdminBreakpoints.isTablet(context)) {
      return 1000;
    }
    if (width < 1440) {
      return 1200;
    }
    if (width < 1800) {
      return 1400;
    }
    return 1600;
  }

  Widget _buildSettingsContent() {
    if (_loading) {
      return const AdminStatusView.loading(title: '正在加载系统设置');
    }

    if (_selectedGroup == null) {
      return const AdminStatusView.empty(title: '请选择配置组');
    }

    List<SystemSetting> selectedSettings = [];
    for (SystemSetting setting in _settings) {
      if (setting.groupName == _selectedGroup) {
        selectedSettings.add(setting);
      }
    }

    if (selectedSettings.isEmpty) {
      return const AdminStatusView.empty(title: '暂无配置项');
    }

    final isPhone = AdminBreakpoints.isPhone(context);

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: _resolveMaxContentWidth(context),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isPhone ? 2 : 8,
              vertical: isPhone ? 4 : 8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isPhone) ...[
                  Text(
                    _getGroupLabel(_selectedGroup!),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                  ),
                  const SizedBox(height: 20),
                ],
                for (SystemSetting setting in selectedSettings)
                  _buildSettingItem(setting),
                if (_selectedGroup == '外观设置') _buildThemeManager(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSettingItem(SystemSetting setting) {
    final title = setting.description ?? setting.configKey;
    final subtitle = setting.description != null ? setting.configKey : null;
    final isPhone = AdminBreakpoints.isPhone(context);

    final titleWidget = Text(
      title,
      style: (isPhone
              ? Theme.of(context).textTheme.titleMedium
              : Theme.of(context).textTheme.titleLarge)
          ?.copyWith(fontWeight: FontWeight.bold),
    );

    final badgesWidget = Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (setting.isCritical)
          Chip(
            avatar: const Icon(Icons.shield_outlined,
                size: 14, color: Colors.deepOrange),
            label: Text(
              t(context, 'setting_level_critical'),
              style: const TextStyle(fontSize: 12, color: Colors.deepOrange),
            ),
            backgroundColor: Colors.deepOrange.withValues(alpha: 0.08),
            side: BorderSide(color: Colors.deepOrange.withValues(alpha: 0.3)),
            visualDensity:
                isPhone ? VisualDensity.compact : VisualDensity.standard,
          )
        else
          Chip(
            avatar: const Icon(Icons.tune, size: 14, color: Colors.blueGrey),
            label: Text(
              t(context, 'setting_level_normal'),
              style: const TextStyle(fontSize: 12, color: Colors.blueGrey),
            ),
            backgroundColor: Colors.blueGrey.withValues(alpha: 0.08),
            side: BorderSide(color: Colors.blueGrey.withValues(alpha: 0.2)),
            visualDensity:
                isPhone ? VisualDensity.compact : VisualDensity.standard,
          ),
        Chip(
          label: Text(
            '${t(context, 'config_version')}: ${setting.version}',
            style: const TextStyle(fontSize: 12),
          ),
          visualDensity:
              isPhone ? VisualDensity.compact : VisualDensity.standard,
        ),
      ],
    );

    final cardPadding = isPhone
        ? const EdgeInsets.all(14)
        : (MediaQuery.sizeOf(context).width >= 1600
            ? const EdgeInsets.all(28)
            : const EdgeInsets.all(22));

    return Padding(
      padding: EdgeInsets.only(bottom: isPhone ? 20 : 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isPhone)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleWidget,
                const SizedBox(height: 6),
                badgesWidget,
              ],
            )
          else
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                titleWidget,
                badgesWidget,
              ],
            ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                subtitle,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
            )
          else
            const SizedBox(height: 8),
          if (setting.isCritical)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: Colors.orange.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 16, color: Colors.orange.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        t(context, 'critical_setting_hint'),
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.orange.shade900,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: cardPadding,
              child: setting.configKey == 'analytics_tracking'
                  ? AnalyticsRegionTrackingEditor(
                      schema: setting.uiSchema,
                      initialValues: Map<String, dynamic>.from(
                        setting.configValue is Map ? setting.configValue : {},
                      ),
                      isFrozen: setting.isFrozen,
                      onSave: (values) =>
                          _saveSetting(setting.configKey, values),
                    )
                  : setting.configKey == 'google_adsense'
                  ? GoogleAdSenseSettingsEditor(
                      key: ValueKey(setting.configKey),
                      schema: setting.uiSchema,
                      initialValues: Map<String, dynamic>.from(
                        setting.configValue is Map ? setting.configValue : {},
                      ),
                      isFrozen: setting.isFrozen,
                      onSave: (values) =>
                          _saveSetting(setting.configKey, values),
                    )
                  : setting.configKey == 'sidebar_layout'
                  ? SidebarLayoutSettingsEditor(
                      key: ValueKey(setting.configKey),
                      initialValues: Map<String, dynamic>.from(
                        setting.configValue is Map ? setting.configValue : {},
                      ),
                      isFrozen: setting.isFrozen,
                      onSave: (values) =>
                          _saveSetting(setting.configKey, values),
                    )
                  : ConfigDynamicForm(
                      key: ValueKey(setting.configKey),
                      schema: setting.uiSchema,
                      initialValues: Map<String, dynamic>.from(
                        setting.configValue is Map ? setting.configValue : {},
                      ),
                      api: widget.api,
                      isFrozen: setting.isFrozen,
                      onSave: (values) =>
                          _saveSetting(setting.configKey, values),
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _copySetting(setting),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('复制到剪贴板'),
              ),
              OutlinedButton.icon(
                onPressed: () => _importSettingFromClipboard(setting),
                icon: const Icon(Icons.content_paste_go, size: 16),
                label: const Text('从剪贴板导入'),
              ),
            ],
          ),
          if (setting.configKey == 'security_network') ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _showClientIpTools,
                icon: const Icon(Icons.network_check),
                label: const Text('IP 测试'),
              ),
            ),
          ],
          if (setting.configKey == 'mofh_hosting') ...[
            const SizedBox(height: 12),
            _buildMofhCallbackPanel(),
          ],
          if (setting.isFrozen) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => _rollbackSetting(setting.configKey),
                  icon: const Icon(Icons.history, size: 18, color: Colors.blue),
                  label: Text(
                    t(context, 'rollback_and_cancel'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _confirmSetting(setting.configKey),
                  icon: const Icon(Icons.check, size: 18),
                  label: Text(
                    t(context, 'confirm_and_unfreeze'),
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _copySetting(SystemSetting setting) async {
    final value = setting.configValue is Map
        ? Map<String, dynamic>.from(setting.configValue as Map)
        : <String, dynamic>{};
    await Clipboard.setData(
      ClipboardData(
        text: const JsonEncoder.withIndent(
          '  ',
        ).convert({'configKey': setting.configKey, 'configValue': value}),
      ),
    );
    if (mounted) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('设置已复制到剪贴板')),
      );
    }
  }

  Future<void> _importSettingFromClipboard(SystemSetting setting) async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    final text = clipboard?.text?.trim();
    if (text == null || text.isEmpty) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          const SnackBar(content: Text('剪贴板中没有可导入的内容')),
        );
      }
      return;
    }

    Map<String, dynamic> values;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) throw const FormatException('JSON 顶层必须是对象');
      final object = Map<String, dynamic>.from(decoded);
      final isEnvelope =
          object['configKey'] != null && object.containsKey('configValue');
      if (isEnvelope && object['configKey'].toString() != setting.configKey) {
        throw const FormatException('剪贴板中的配置项与当前配置项不匹配');
      }
      final legacyEnvelope = object.length == 1 && object['configValue'] is Map;
      final payload = isEnvelope || legacyEnvelope
          ? object['configValue']
          : object;
      if (payload is! Map) throw const FormatException('配置内容必须是 JSON 对象');
      values = Map<String, dynamic>.from(payload);
    } catch (error) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('无法导入剪贴板内容：$error')),
        );
      }
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('导入“${setting.description ?? setting.configKey}”'),
        content: SingleChildScrollView(
          child: SelectableText(
            const JsonEncoder.withIndent('  ').convert(values),
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('确认导入并保存'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _saveSetting(setting.configKey, values);
    }
  }

  Future<void> _showClientIpTools() async {
    final remoteIpController = TextEditingController(text: '10.0.0.1');
    final headerValueController = TextEditingController();
    Map<String, dynamic>? actualResult;
    Map<String, dynamic>? simulatedResult;
    try {
      actualResult = await widget.api.inspectClientIp();
    } catch (error) {
      actualResult = {'message': '读取失败: $error'};
    }
    if (!mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('客户端 IP 测试'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('真实请求解析结果'),
                    const SizedBox(height: 8),
                    SelectableText('${actualResult ?? {}}'),
                    const Divider(height: 32),
                    TextField(
                      controller: remoteIpController,
                      decoration: const InputDecoration(labelText: '模拟代理 IP'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: headerValueController,
                      decoration: const InputDecoration(
                        labelText: '模拟客户端 IP 请求头值',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () async {
                        try {
                          final result = await widget.api.simulateClientIp(
                            remoteIp: remoteIpController.text.trim(),
                            headerValue: headerValueController.text.trim(),
                          );
                          setDialogState(() {
                            simulatedResult = result;
                          });
                        } catch (error) {
                          setDialogState(() {
                            simulatedResult = {'message': '模拟失败: $error'};
                          });
                        }
                      },
                      child: const Text('模拟解析'),
                    ),
                    if (simulatedResult != null) ...[
                      const SizedBox(height: 8),
                      SelectableText('${simulatedResult!}'),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('关闭'),
                ),
              ],
            );
          },
        );
      },
    );
    remoteIpController.dispose();
    headerValueController.dispose();
  }

  Future<void> _saveSetting(String key, Map<String, dynamic> values) async {
    try {
      final outcome = await AdminStepUpAuthorization.runWithStepUp<SystemSetting>(
        context,
        widget.api,
        title: '确认系统设置操作',
        proactivelyRequireStepUp: _requiresStepUp(key),
        action: (stepUpToken) => widget.api.updateSystemSetting(
          key,
          values,
          reason: '管理员在后台手动修改',
          stepUpToken: stepUpToken,
        ),
      );
      if (!outcome.completed || outcome.value == null) return;
      final updated = outcome.value!;
      if (mounted) {
        if (updated.isFrozen) {
          AdminFeedback.showSnackBar(
            context,
            SnackBar(
              content: Text(t(context, 'config_save_success_verifying')),
              backgroundColor: Colors.orange,
            ),
          );
        } else {
          AdminFeedback.showSnackBar(
            context,
            SnackBar(
              content: Text(t(context, 'save_success')),
              backgroundColor: Colors.green,
            ),
          );
        }
        _load();
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('保存失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _confirmSetting(String key) async {
    try {
      final outcome = await AdminStepUpAuthorization.runWithStepUp<void>(
        context,
        widget.api,
        title: '确认系统设置操作',
        proactivelyRequireStepUp: _requiresStepUp(key),
        action: (stepUpToken) =>
            widget.api.confirmSystemSetting(key, stepUpToken: stepUpToken),
      );
      if (!outcome.completed) return;
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text(t(context, 'config_confirmed')),
            backgroundColor: Colors.green,
          ),
        );
        _load();
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('操作失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _rollbackSetting(String key) async {
    try {
      final outcome = await AdminStepUpAuthorization.runWithStepUp<void>(
        context,
        widget.api,
        title: '确认系统设置操作',
        proactivelyRequireStepUp: _requiresStepUp(key),
        action: (stepUpToken) =>
            widget.api.rollbackSystemSetting(key, stepUpToken: stepUpToken),
      );
      if (!outcome.completed) return;
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text(t(context, 'config_rolled_back')),
            backgroundColor: Colors.blue,
          ),
        );
        _load();
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('操作失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _loadMofhCallbackInfo() async {
    try {
      final info = await widget.api.getMofhCallbackInfo();
      if (mounted && info.isNotEmpty) {
        setState(() => _mofhCallbackInfo = info);
      }
    } catch (_) {
      // Fallback URL is derived locally from site_info or api.baseUrl.
    }
  }

  String _resolveMofhCallbackEndpoint() {
    final fromApi = _mofhCallbackInfo?['callbackEndpoint']?.toString().trim();
    if (fromApi != null && fromApi.isNotEmpty) {
      return fromApi;
    }
    String? baseUrl;
    for (final s in _settings) {
      if (s.configKey == 'site_info' && s.configValue is Map) {
        final siteUrl = (s.configValue as Map)['site_url']?.toString().trim();
        if (siteUrl != null && siteUrl.isNotEmpty) {
          baseUrl = siteUrl;
          break;
        }
      }
    }
    baseUrl ??= widget.api.baseUrl;
    while (baseUrl!.endsWith('/')) {
      baseUrl = baseUrl.substring(0, baseUrl.length - 1);
    }
    return '$baseUrl/api/webhooks/mofh/callback';
  }

  Widget _buildMofhCallbackPanel() {
    final endpoint = _resolveMofhCallbackEndpoint();
    final template =
        _mofhCallbackInfo?['callbackUrlTemplate']?.toString().trim();
    final displayTemplate = (template != null && template.isNotEmpty)
        ? template
        : '$endpoint?token=<callback_secret>';
    final secretConfigured =
        _mofhCallbackInfo?['callbackSecretConfigured'] == true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.webhook_outlined, size: 18),
              const SizedBox(width: 8),
              Text(
                'MOFH API Callback 地址',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '请在 MyOwnFreeHost Reseller Panel -> API Settings -> Callback URL 中填入以下地址，并将 <callback_secret> 替换为您在上方设置的 Webhook 回调密钥（支持 POST/GET 或请求头 X-Mofh-Callback-Token）：',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: SelectableText(
              displayTemplate,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
            ),
          ),
          if (!secretConfigured) ...[
            const SizedBox(height: 6),
            Text(
              '提示：当前尚未配置或尚未保存 callback_secret，回调接口会拒绝未携带有效密钥的请求。',
              style: TextStyle(fontSize: 11.5, color: Colors.orange.shade800),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: displayTemplate));
                  if (mounted) {
                    AdminFeedback.showSnackBar(
                      context,
                      const SnackBar(content: Text('已复制回调地址模板')),
                    );
                  }
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('复制回调地址'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: endpoint));
                  if (mounted) {
                    AdminFeedback.showSnackBar(
                      context,
                      const SnackBar(content: Text('已复制基础回调地址')),
                    );
                  }
                },
                icon: const Icon(Icons.link, size: 16),
                label: const Text('复制基础地址'),
              ),
              OutlinedButton.icon(
                onPressed: _testingMofh
                    ? null
                    : () async {
                        setState(() => _testingMofh = true);
                        try {
                          final res = await widget.api.testMofhConnection();
                          final ok = res['success'] == true;
                          final msg = res['message']?.toString() ??
                              (ok ? '连通性测试成功' : '连通性测试失败');
                          if (mounted) {
                            AdminFeedback.showSnackBar(
                              context,
                              SnackBar(
                                content: Text(msg),
                                backgroundColor: ok ? Colors.green : Colors.red,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            AdminFeedback.showSnackBar(
                              context,
                              SnackBar(
                                content: Text('连通性测试失败: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _testingMofh = false);
                        }
                      },
                icon: const Icon(Icons.network_ping, size: 16),
                label: Text(_testingMofh ? '测试中...' : '测试 MOFH API 连通性'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool _requiresStepUp(String key) {
    for (final setting in _settings) {
      if (setting.configKey == key && setting.isCritical) {
        return true;
      }
    }
    final normalized = key.toLowerCase();
    return const [
      'secret',
      'password',
      'token',
      'credential',
      'key',
      'auth',
      'security',
      'elasticsearch',
      'redis',
      'database',
      'storage',
      'mail',
      'mofh',
    ].any(normalized.contains);
  }

  Widget _buildThemeManager() {
    final isPhone = AdminBreakpoints.isPhone(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.palette_outlined, size: 18),
              const SizedBox(width: 8),
              Text(
                '主题管理',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const Spacer(),
              if (_scanningThemes)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                TextButton.icon(
                  onPressed: _scanThemes,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('重新扫描'),
                ),
            ],
          ),
          if (_themeError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _themeError!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
          if (_loadingThemes)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    for (final theme in _themes)
                      _buildThemeRow(theme, isPhone),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '上传主题包（CSS / zip / tar.gz / tar.xz / tar.zst，支持目录包裹与 theme.json 排版参数）',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                SizedBox(
                  width: 180,
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: '主题 ID（如 forest）',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    controller: TextEditingController(text: _uploadThemeId),
                    onChanged: (v) => _uploadThemeId = v,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: _uploadingTheme == null ? _uploadTheme : null,
                  icon: _uploadingTheme == null
                      ? const Icon(Icons.upload_file, size: 18)
                      : const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                  label: Text(_uploadingTheme == null ? '上传' : '上传中'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '内置提供默认（圆角风格）、paper（纸带票据风格）与 minecraft（方块体素风格）三种差异化造型主题，默认与内置主题不可删除；访客可在当前主题内切换日间/夜间模式，配色方案、侧边栏/切换按钮位置与登录弹窗样式均可在上方外观设置中自由定制。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ],
      ),
    );
  }

  String _themeStyleLabel(String? style) {
    switch (style) {
      case 'rounded':
        return '圆角风格';
      case 'paper':
        return '纸带风格';
      case 'block':
        return '方块风格';
      default:
        return '自定义风格';
    }
  }

  Widget _buildThemeRow(Map<String, dynamic> theme, bool isPhone) {
    final id = theme['id'] as String;
    final label = theme['label'] as String;
    final builtin = theme['builtin'] as bool;
    final isDefault = theme['isDefault'] as bool;
    final active = theme['active'] as bool;
    final style = theme['style'] as String?;
    final description = (theme['description'] as String? ?? '').trim();
    final canDelete = !builtin && !isDefault;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (style != null && style.isNotEmpty)
                      Chip(
                        label: Text(
                          _themeStyleLabel(style),
                          style: const TextStyle(fontSize: 10),
                        ),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    if (builtin)
                      const Chip(
                        label: Text('内置', style: TextStyle(fontSize: 10)),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    if (isDefault)
                      const Chip(
                        label: Text('默认', style: TextStyle(fontSize: 10)),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                    if (active)
                      Chip(
                        label: const Text('当前', style: TextStyle(fontSize: 10, color: Colors.white)),
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
                if (description.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                Text(
                  builtin ? '/assets/css/themes/$id.css' : (theme['cssUrl'] as String? ?? '/uploads/themes/$id.css'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          if (!active)
            FilledButton.tonal(
              onPressed: () => _activateTheme(id),
              child: const Text('激活'),
            ),
          if (canDelete) ...[
            const SizedBox(width: 8),
            IconButton(
              tooltip: '删除主题',
              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
              onPressed: () async {
                final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('删除主题'),
                        content: Text('确认删除主题 $label？页面正在使用它的访客将回退默认主题。'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除')),
                        ],
                      ),
                    ) ??
                    false;
                if (ok) _deleteTheme(id);
              },
            ),
          ],
        ],
      ),
    );
  }

  String _getGroupLabel(String g) {
    if (g == 'hosting') return '免费主机';
    if (g == '外观设置') return '外观设置';
    return g;
  }
}

class AnalyticsRegionTrackingEditor extends StatefulWidget {
  const AnalyticsRegionTrackingEditor({
    super.key,
    required this.schema,
    required this.initialValues,
    required this.onSave,
    required this.isFrozen,
  });

  final UISchema schema;
  final Map<String, dynamic> initialValues;
  final ValueChanged<Map<String, dynamic>> onSave;
  final bool isFrozen;

  @override
  State<AnalyticsRegionTrackingEditor> createState() =>
      _AnalyticsRegionTrackingEditorState();
}

class _AnalyticsRegionTrackingEditorState
    extends State<AnalyticsRegionTrackingEditor> {
  static const _regionLabels = <BlogRegion, String>{
    BlogRegion.global: '全局默认',
    BlogRegion.cn: '中国',
    BlogRegion.us: '美国',
    BlogRegion.eu: '欧洲',
    BlogRegion.jp: '日本',
    BlogRegion.hk: '中国香港',
    BlogRegion.tw: '中国台湾',
  };

  String _region = 'global';
  bool _creatingOverride = false;

  Map<String, dynamic> get _values =>
      Map<String, dynamic>.from(widget.initialValues);

  Map<String, dynamic> get _regionalValues {
    final rawRegions = _values['regions'];
    if (rawRegions is! Map) return {};
    final rawValue = rawRegions[_region];
    if (rawValue is! Map) return {};
    return Map<String, dynamic>.from(rawValue);
  }

  bool get _hasOverride {
    final rawRegions = _values['regions'];
    return rawRegions is Map && rawRegions.containsKey(_region);
  }

  Map<String, dynamic> _globalValues() {
    final values = _values;
    values.remove('regions');
    return values;
  }

  @override
  void didUpdateWidget(covariant AnalyticsRegionTrackingEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValues != widget.initialValues) {
      _creatingOverride = false;
    }
  }

  void _saveGlobal(Map<String, dynamic> globalValues) {
    final values = _values;
    values
      ..remove('regions')
      ..addAll(globalValues);
    widget.onSave(values);
  }

  void _saveRegion(Map<String, dynamic> regionalValues) {
    final values = _values;
    final rawRegions = values['regions'];
    final regions = rawRegions is Map
        ? Map<String, dynamic>.from(rawRegions)
        : <String, dynamic>{};
    regions[_region] = regionalValues;
    values['regions'] = regions;
    widget.onSave(values);
  }

  Future<void> _restoreGlobal() async {
    final values = _values;
    final rawRegions = values['regions'];
    if (rawRegions is Map) {
      final regions = Map<String, dynamic>.from(rawRegions)..remove(_region);
      if (regions.isEmpty) {
        values.remove('regions');
      } else {
        values['regions'] = regions;
      }
    }
    setState(() => _creatingOverride = false);
    widget.onSave(values);
  }

  @override
  Widget build(BuildContext context) {
    final isGlobal = _region == 'global';
    final hasOverride = _hasOverride || _creatingOverride;
    final initialValues = isGlobal
        ? _globalValues()
        : (_hasOverride ? _regionalValues : _globalValues());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _region,
          decoration: const InputDecoration(
            labelText: '配置区域',
            border: OutlineInputBorder(),
          ),
          items: BlogRegion.values
              .map(
                (region) => DropdownMenuItem<String>(
                  value: region.code,
                  child: Text(_regionLabels[region] ?? region.displayName),
                ),
              )
              .toList(),
          onChanged: widget.isFrozen
              ? null
              : (value) {
                  if (value == null) return;
                  setState(() {
                    _region = value;
                    _creatingOverride = false;
                  });
                },
        ),
        const SizedBox(height: 16),
        if (!isGlobal && !hasOverride) ...[
          const AlertBanner(message: '此区域当前沿用全局默认追踪配置。', type: AlertType.info),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: widget.isFrozen
                ? null
                : () => setState(() => _creatingOverride = true),
            icon: const Icon(Icons.add),
            label: const Text('复制全局配置并独立编辑'),
          ),
        ] else ...[
          if (!isGlobal)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  const Text('此区域使用独立追踪配置。'),
                  OutlinedButton.icon(
                    onPressed: widget.isFrozen ? null : _restoreGlobal,
                    icon: const Icon(Icons.undo, size: 18),
                    label: const Text('恢复继承全局配置'),
                  ),
                ],
              ),
            ),
          ConfigDynamicForm(
            key: ValueKey('analytics-$_region-$hasOverride'),
            schema: widget.schema,
            initialValues: initialValues,
            isFrozen: widget.isFrozen,
            onSave: isGlobal ? _saveGlobal : _saveRegion,
          ),
        ],
      ],
    );
  }
}
