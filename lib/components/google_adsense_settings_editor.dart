part of 'package:windblog_admin_flutter/main.dart';

const List<(String, String)> _kAdSensePlacementOptions = [
  ('header_banner', '全站顶部通栏'),
  ('content_top', '主内容区顶部'),
  ('feed_in_stream', '文章列表信息流'),
  ('post_top', '文章正文顶部'),
  ('post_mid', '文章正文中段'),
  ('post_bottom', '文章正文底部'),
  ('comments_top', '评论区上方'),
  ('content_bottom', '主内容区底部'),
  ('sidebar_top', '侧边栏顶部（兼容 sidebar）'),
  ('sidebar_mid', '侧边栏中段'),
  ('sidebar_bottom', '侧边栏底部'),
  ('footer_top', '页脚上方通栏'),
];

String _adsensePlacementLabel(String value) {
  final normalized = value == 'sidebar' ? 'sidebar_top' : value;
  for (final option in _kAdSensePlacementOptions) {
    if (option.$1 == normalized) return option.$2;
  }
  return value;
}

/// 系统设置中的 Google AdSense 发布商基础设置编辑器。
/// 投放策略与手动广告块管理已移至「运营管理 -> 广告管理」。
class GoogleAdSenseSettingsEditor extends StatefulWidget {
  const GoogleAdSenseSettingsEditor({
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
  State<GoogleAdSenseSettingsEditor> createState() =>
      _GoogleAdSenseSettingsEditorState();
}

class _GoogleAdSenseSettingsEditorState
    extends State<GoogleAdSenseSettingsEditor> {
  final _formKey = GlobalKey<_ConfigDynamicFormState>();

  static const Set<String> _deliveryKeys = {
    'autoAds',
    'lazyLoad',
    'rootMargin',
    'collapseUnfilled',
    'blocks',
  };

  void _save(Map<String, dynamic> values) {
    final merged = Map<String, dynamic>.from(widget.initialValues)
      ..addAll(values);
    widget.onSave(merged);
  }

  @override
  Widget build(BuildContext context) {
    final publisherSchema = UISchema(
      type: widget.schema.type,
      fields: widget.schema.fields
          .where((field) => !_deliveryKeys.contains(field.key))
          .toList(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AlertBanner(
          message:
              '此处仅保留 Google AdSense 开关与发布商 ID（ca-pub-xxx）基础设置；自动广告、懒加载及各位置手动广告块投放已移至「运营管理 → 广告管理 → Google AdSense 投放」。',
          type: AlertType.info,
        ),
        const SizedBox(height: 12),
        ConfigDynamicForm(
          key: _formKey,
          schema: publisherSchema,
          initialValues: widget.initialValues,
          isFrozen: widget.isFrozen,
          showSaveButton: false,
          onSave: _save,
        ),
        const SizedBox(height: 16),
        if (!widget.isFrozen)
          FilledButton.icon(
            onPressed: () => _formKey.currentState?._submit(),
            icon: const Icon(Icons.save),
            label: Text(t(context, 'save_config')),
          )
        else
          AlertBanner(
            message: t(context, 'config_frozen_msg'),
            type: AlertType.warning,
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// 运营管理 -> 广告管理 中的 Google AdSense 投放配置编辑器。
class GoogleAdSenseDeliveryEditor extends StatefulWidget {
  const GoogleAdSenseDeliveryEditor({
    super.key,
    required this.initialValues,
    required this.onSave,
    required this.isFrozen,
  });

  final Map<String, dynamic> initialValues;
  final ValueChanged<Map<String, dynamic>> onSave;
  final bool isFrozen;

  @override
  State<GoogleAdSenseDeliveryEditor> createState() =>
      _GoogleAdSenseDeliveryEditorState();
}

class _GoogleAdSenseDeliveryEditorState
    extends State<GoogleAdSenseDeliveryEditor> {
  late bool _autoAds;
  late bool _lazyLoad;
  late bool _collapseUnfilled;
  late final TextEditingController _rootMarginController;
  late List<Map<String, dynamic>> _blocks;
  String? _blocksError;

  @override
  void initState() {
    super.initState();
    _rootMarginController = TextEditingController();
    _syncFromInitial();
  }

  @override
  void didUpdateWidget(covariant GoogleAdSenseDeliveryEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValues != widget.initialValues) {
      _syncFromInitial();
    }
  }

  @override
  void dispose() {
    _rootMarginController.dispose();
    super.dispose();
  }

  void _syncFromInitial() {
    final v = widget.initialValues;
    _autoAds = v['autoAds'] == true;
    _lazyLoad = v['lazyLoad'] != false;
    _collapseUnfilled = v['collapseUnfilled'] != false;
    _rootMarginController.text = (v['rootMargin'] ?? 300).toString();
    _readBlocks();
  }

  void _readBlocks() {
    final raw = widget.initialValues['blocks'];
    try {
      final decoded = raw is String
          ? jsonDecode(raw.isEmpty ? '[]' : raw)
          : raw;
      if (decoded == null) {
        _blocks = [];
        _blocksError = null;
      } else if (decoded is List) {
        _blocks = decoded
            .whereType<Map>()
            .map((value) => Map<String, dynamic>.from(value))
            .toList();
        _blocksError = decoded.length == _blocks.length
            ? null
            : '广告块数据中包含无法识别的项目。保存前请清空并重新添加。';
      } else {
        _blocks = [];
        _blocksError = '广告块配置不是数组。保存前请清空并重新添加。';
      }
    } catch (_) {
      _blocks = [];
      _blocksError = '广告块 JSON 无法解析。为避免覆盖原配置，请先清空并重新添加。';
    }
  }

  Future<void> _editBlock({Map<String, dynamic>? current, int? index}) async {
    final block = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AdBlockDialog(initialValue: current ?? const {}),
    );
    if (block == null || !mounted) return;
    setState(() {
      if (index == null) {
        _blocks.add(block);
      } else {
        _blocks[index] = block;
      }
    });
  }

  void _save() {
    if (_blocksError != null) return;
    final parsedMargin = int.tryParse(_rootMarginController.text.trim()) ?? 300;
    final clampedMargin = parsedMargin.clamp(0, 2000);
    final merged = Map<String, dynamic>.from(widget.initialValues)
      ..['autoAds'] = _autoAds
      ..['lazyLoad'] = _lazyLoad
      ..['rootMargin'] = clampedMargin
      ..['collapseUnfilled'] = _collapseUnfilled
      ..['blocks'] = jsonEncode(_blocks);
    widget.onSave(merged);
  }

  String _label(Map<String, dynamic> block) {
    final slot = block['slot']?.toString().trim() ?? '';
    final placement = block['placement']?.toString() ?? 'content_top';
    return '${slot.isEmpty ? '未填写广告位 ID' : '广告位 $slot'} · ${_adsensePlacementLabel(placement)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.initialValues['enabled'] == true;
    final clientId = widget.initialValues['clientId']?.toString().trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              enabled ? Icons.check_circle_outline : Icons.pause_circle_outline,
              color: enabled ? Colors.green : theme.colorScheme.outline,
            ),
            title: Text(
              enabled
                  ? 'Google AdSense 已启用'
                  : 'Google AdSense 当前未启用',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              '发布商 ID：${clientId.isEmpty ? '未配置' : clientId}（开关与 pub 商设置请在「系统设置 → 广告」修改）',
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '投放策略设置',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用自动广告（AdSense 控制台配置）'),
                  value: _autoAds,
                  onChanged: widget.isFrozen
                      ? null
                      : (v) => setState(() => _autoAds = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('广告块懒加载'),
                  value: _lazyLoad,
                  onChanged: widget.isFrozen
                      ? null
                      : (v) => setState(() => _lazyLoad = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('折叠未填充广告'),
                  value: _collapseUnfilled,
                  onChanged: widget.isFrozen
                      ? null
                      : (v) => setState(() => _collapseUnfilled = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 300,
                  child: TextField(
                    controller: _rootMarginController,
                    enabled: !widget.isFrozen,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: '进入视口前预加载距离（像素，0–2000）',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                '手动广告块 (${_blocks.length}/20)',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (!widget.isFrozen && _blocksError == null)
              OutlinedButton.icon(
                onPressed: _blocks.length >= 20 ? null : () => _editBlock(),
                icon: const Icon(Icons.add),
                label: const Text('添加广告块'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '每个广告块可独立设置广告位 ID、全站页面位置（含信息流与文章中段）、格式、响应式尺寸和设备范围，最多 20 个。',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (_blocksError != null)
          AlertBanner(message: _blocksError!, type: AlertType.warning)
        else if (_blocks.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('尚未添加手动广告块。'),
            ),
          )
        else
          ..._blocks.asMap().entries.map((entry) {
            final index = entry.key;
            final block = entry.value;
            return Card(
              child: ListTile(
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(_label(block)),
                subtitle: Text(
                  '${block['format'] ?? 'auto'} · ${block['device'] ?? 'all'}'
                  '${block['enabled'] == false ? ' · 已停用' : ''}',
                ),
                trailing: widget.isFrozen
                    ? null
                    : Wrap(
                        children: [
                          IconButton(
                            tooltip: '编辑',
                            onPressed: () =>
                                _editBlock(current: block, index: index),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: '删除',
                            onPressed: () =>
                                setState(() => _blocks.removeAt(index)),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
              ),
            );
          }),
        if (_blocksError != null && !widget.isFrozen) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => setState(() {
              _blocks = [];
              _blocksError = null;
            }),
            icon: const Icon(Icons.restart_alt),
            label: const Text('清空异常数据并重新配置广告块'),
          ),
        ],
        const SizedBox(height: 16),
        if (!widget.isFrozen)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _blocksError == null ? _save : null,
              icon: const Icon(Icons.save),
              label: const Text('保存 Google AdSense 投放配置'),
            ),
          )
        else
          AlertBanner(
            message: t(context, 'config_frozen_msg'),
            type: AlertType.warning,
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _AdBlockDialog extends StatefulWidget {
  const _AdBlockDialog({required this.initialValue});

  final Map<String, dynamic> initialValue;

  @override
  State<_AdBlockDialog> createState() => _AdBlockDialogState();
}

class _AdBlockDialogState extends State<_AdBlockDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _slotController;
  late final TextEditingController _minHeightController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _layoutController;
  late final TextEditingController _layoutKeyController;
  late String _placement;
  late String _format;
  late String _device;
  late bool _responsive;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    final value = widget.initialValue;
    _slotController = TextEditingController(text: value['slot']?.toString());
    _minHeightController = TextEditingController(
      text: (value['minHeight'] ?? 250).toString(),
    );
    _widthController = TextEditingController(text: value['width']?.toString());
    _heightController = TextEditingController(
      text: value['height']?.toString(),
    );
    _layoutController = TextEditingController(
      text: value['layout']?.toString(),
    );
    _layoutKeyController = TextEditingController(
      text: value['layoutKey']?.toString(),
    );
    final rawPlacement = value['placement']?.toString() == 'sidebar'
        ? 'sidebar_top'
        : value['placement']?.toString();
    _placement = _choice(
      rawPlacement,
      _kAdSensePlacementOptions.map((e) => e.$1).toList(),
      'content_top',
    );
    _format = _choice(value['format'], const [
      'auto',
      'rectangle',
      'horizontal',
      'vertical',
      'fluid',
      'fixed',
    ], 'auto');
    _device = _choice(value['device'], const [
      'all',
      'mobile',
      'desktop',
    ], 'all');
    _responsive = value['responsive'] != false;
    _enabled = value['enabled'] != false;
  }

  String _choice(dynamic value, List<String> options, String fallback) {
    final result = value?.toString();
    return options.contains(result) ? result! : fallback;
  }

  @override
  void dispose() {
    _slotController.dispose();
    _minHeightController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _layoutController.dispose();
    _layoutKeyController.dispose();
    super.dispose();
  }

  String? _boundedInteger(
    String? value, {
    required int minimum,
    required int maximum,
  }) {
    final number = int.tryParse(value ?? '');
    if (number == null || number < minimum || number > maximum) {
      return '请输入 $minimum–$maximum 之间的整数';
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final result = Map<String, dynamic>.from(widget.initialValue)
      ..['slot'] = _slotController.text.trim()
      ..['placement'] = _placement
      ..['format'] = _format
      ..['responsive'] = _responsive
      ..['minHeight'] = int.parse(_minHeightController.text)
      ..['device'] = _device
      ..['enabled'] = _enabled;
    if (_format == 'fixed') {
      result['width'] = int.parse(_widthController.text);
      result['height'] = int.parse(_heightController.text);
    } else {
      result.remove('width');
      result.remove('height');
    }
    if (_format == 'fluid') {
      if (_layoutController.text.trim().isNotEmpty) {
        result['layout'] = _layoutController.text.trim();
      } else {
        result.remove('layout');
      }
      if (_layoutKeyController.text.trim().isNotEmpty) {
        result['layoutKey'] = _layoutKeyController.text.trim();
      } else {
        result.remove('layoutKey');
      }
    } else {
      result.remove('layout');
      result.remove('layoutKey');
    }
    Navigator.of(context).pop(result);
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<(String, String)> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: options
          .map((item) => DropdownMenuItem(value: item.$1, child: Text(item.$2)))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _integerField(
    TextEditingController controller,
    String label,
    int min,
    int max,
  ) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      keyboardType: TextInputType.number,
      validator: (value) => _boundedInteger(value, minimum: min, maximum: max),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initialValue.isEmpty ? '添加广告块' : '编辑广告块'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _slotController,
                  decoration: const InputDecoration(
                    labelText: '广告位 ID（slot）',
                    helperText: '从 AdSense 广告单元代码中复制 data-ad-slot。',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? '请输入广告位 ID'
                      : null,
                ),
                const SizedBox(height: 12),
                _dropdown(
                  label: '页面位置',
                  value: _placement,
                  options: _kAdSensePlacementOptions,
                  onChanged: (value) =>
                      setState(() => _placement = value ?? _placement),
                ),
                const SizedBox(height: 12),
                _dropdown(
                  label: '广告格式',
                  value: _format,
                  options: const [
                    ('auto', '自适应（auto）'),
                    ('rectangle', '矩形'),
                    ('horizontal', '横幅'),
                    ('vertical', '竖幅'),
                    ('fluid', '原生流式（fluid）'),
                    ('fixed', '固定尺寸'),
                  ],
                  onChanged: (value) =>
                      setState(() => _format = value ?? _format),
                ),
                if (_format == 'fixed') ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _integerField(
                          _widthController,
                          '宽度（px）',
                          1,
                          2000,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _integerField(
                          _heightController,
                          '高度（px）',
                          1,
                          2000,
                        ),
                      ),
                    ],
                  ),
                ],
                if (_format == 'fluid') ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _layoutController,
                    decoration: const InputDecoration(
                      labelText: 'layout（可选）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _layoutKeyController,
                    decoration: const InputDecoration(
                      labelText: 'layoutKey（可选）',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _dropdown(
                  label: '显示设备',
                  value: _device,
                  options: const [
                    ('all', '所有设备'),
                    ('mobile', '仅手机'),
                    ('desktop', '仅桌面端'),
                  ],
                  onChanged: (value) =>
                      setState(() => _device = value ?? _device),
                ),
                const SizedBox(height: 12),
                _integerField(_minHeightController, '预留高度（px）', 0, 1200),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('响应式广告'),
                  value: _responsive,
                  onChanged: (value) => setState(() => _responsive = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用此广告块'),
                  value: _enabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _submit, child: const Text('确定')),
      ],
    );
  }
}
