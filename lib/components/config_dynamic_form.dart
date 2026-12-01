part of 'package:windblog_admin_flutter/main.dart';

class ConfigDynamicForm extends StatefulWidget {
  const ConfigDynamicForm({
    super.key,
    required this.schema,
    required this.initialValues,
    required this.onSave,
    this.api,
    this.isFrozen = false,
    this.showSaveButton = true,
  });

  final UISchema schema;
  final Map<String, dynamic> initialValues;
  final Function(Map<String, dynamic> values) onSave;
  final AdminApiClient? api;
  final bool isFrozen;
  final bool showSaveButton;

  @override
  State<ConfigDynamicForm> createState() => _ConfigDynamicFormState();
}

class _ConfigDynamicFormState extends State<ConfigDynamicForm> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, GlobalKey<_TagInputState>> _tagInputKeys = {};
  late Map<String, dynamic> _values;

  @override
  void initState() {
    super.initState();
    _values = Map<String, dynamic>.from(widget.initialValues);
  }

  @override
  void didUpdateWidget(ConfigDynamicForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialValues != oldWidget.initialValues) {
      _values = Map<String, dynamic>.from(widget.initialValues);
    }
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      for (final key in _tagInputKeys.values) {
        key.currentState?.commitPendingInput();
      }
      _formKey.currentState!.save();
      widget.onSave(Map<String, dynamic>.from(_values));
    }
  }

  dynamic _fieldValue(String key) {
    dynamic value = _values;
    for (final part in key.split('.')) {
      if (value is! Map) return null;
      value = value[part];
    }
    return value;
  }

  void _setFieldValue(String key, dynamic value) {
    final parts = key.split('.');
    Map<String, dynamic> target = _values;
    for (final part in parts.take(parts.length - 1)) {
      final child = target[part];
      if (child is Map<String, dynamic>) {
        target = child;
      } else if (child is Map) {
        final copied = Map<String, dynamic>.from(child);
        target[part] = copied;
        target = copied;
      } else {
        final created = <String, dynamic>{};
        target[part] = created;
        target = created;
      }
    }
    target[parts.last] = value;
  }

  Future<void> _pickMedia(UISchemaField field) async {
    final api = widget.api;
    if (api == null) return;
    final isPhone = AdminBreakpoints.isPhone(context);
    final screenSize = MediaQuery.sizeOf(context);
    final items = await showDialog<List<MediaItem>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('选择${field.label}'),
        content: SizedBox(
          width: isPhone ? screenSize.width * 0.95 : 800,
          height: isPhone ? screenSize.height * 0.8 : 600,
          child: MediaLibraryPicker(api: api, imageOnly: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
    if (!mounted || items == null || items.isEmpty) return;
    final item = items.first;
    if (!item.isImage) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('请选择图片文件')),
      );
      return;
    }
    setState(() => _setFieldValue(field.key, item.url));
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...widget.schema.fields.map((field) => _buildField(field)),
          const SizedBox(height: 24),
          if (!widget.isFrozen && widget.showSaveButton)
            FilledButton.icon(
              onPressed: _submit,
              icon: const Icon(Icons.save),
              label: Text(t(context, 'save_config')),
            )
          else if (widget.isFrozen)
            AlertBanner(
              message: t(context, 'config_frozen_msg'),
              type: AlertType.warning,
            ),
        ],
      ),
    );
  }

  Widget _buildField(UISchemaField field) {
    if (field.widget == 'hidden_json') {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _buildWidget(field),
    );
  }

  Widget _buildWidget(UISchemaField field) {
    switch (field.widget) {
      case 'hidden_json':
        return const SizedBox.shrink();
      case 'switch':
        return SwitchListTile(
          title: Text(field.label),
          value: _values[field.key] ?? false,
          onChanged: widget.isFrozen
              ? null
              : (val) => setState(() => _values[field.key] = val),
        );
      case 'tag_input':
        final rawVal = _values[field.key];
        List<String> tags = [];
        if (rawVal is List) {
          tags = List<String>.from(rawVal);
        } else if (rawVal is String && rawVal.isNotEmpty) {
          tags = rawVal
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
        }
        final tagInputKey = _tagInputKeys.putIfAbsent(
          field.key,
          () => GlobalKey<_TagInputState>(),
        );
        return _TagInput(
          key: tagInputKey,
          label: field.label,
          initialValue: tags,
          onChanged: (val) => _values[field.key] = val,
          readOnly: widget.isFrozen,
        );
      case 'password':
        return TextFormField(
          initialValue: _values[field.key]?.toString(),
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.hint,
            border: const OutlineInputBorder(),
          ),
          obscureText: true,
          readOnly: widget.isFrozen,
          onSaved: (value) => _values[field.key] = value ?? '',
        );
      case 'textarea':
        return TextFormField(
          initialValue: _values[field.key]?.toString(),
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.hint ?? '支持安全的 HTML 内容',
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
          minLines: 10,
          maxLines: 24,
          keyboardType: TextInputType.multiline,
          readOnly: widget.isFrozen,
          onSaved: (value) => _values[field.key] = value ?? '',
          validator: field.required
              ? (value) =>
                    (value == null || value.trim().isEmpty) ? '该项必填' : null
              : null,
        );
      case 'number':
        return TextFormField(
          initialValue: _values[field.key]?.toString(),
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.hint,
            border: const OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
          readOnly: widget.isFrozen,
          onSaved: (value) {
            _values[field.key] = int.tryParse(value ?? '') ?? 0;
          },
          validator: (value) {
            if (field.required && (value == null || value.isEmpty)) {
              return '该项必填';
            }
            if (value != null &&
                value.isNotEmpty &&
                int.tryParse(value) == null) {
              return '请输入整数';
            }
            return null;
          },
        );
      case 'select':
        final options = field.options ?? const <Map<String, dynamic>>[];
        String? selectedValue = _values[field.key]?.toString();
        bool valueExists = false;
        for (Map<String, dynamic> option in options) {
          if (option['value']?.toString() == selectedValue) {
            valueExists = true;
          }
        }
        if (!valueExists) {
          selectedValue = null;
        }
        return DropdownButtonFormField<String>(
          initialValue: selectedValue,
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.hint,
            border: const OutlineInputBorder(),
          ),
          items: options.map((option) {
            return DropdownMenuItem<String>(
              value: option['value']?.toString() ?? '',
              child: Text(option['label']?.toString() ?? ''),
            );
          }).toList(),
          onChanged: widget.isFrozen
              ? null
              : (value) {
                  setState(() {
                    _values[field.key] = value;
                  });
                },
        );
      case 'synonym_cards':
        return SynonymRuleEditor(
          initialValue: _values[field.key],
          readOnly: widget.isFrozen,
          onChanged: (rules) {
            _values[field.key] = rules;
          },
        );
      case 'media_picker':
        final value = _fieldValue(field.key)?.toString() ?? '';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(field.label, style: Theme.of(context).textTheme.bodyLarge),
            if (field.hint != null) ...[
              const SizedBox(height: 4),
              Text(field.hint!, style: Theme.of(context).textTheme.bodySmall),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('${field.key}:$value'),
                    initialValue: value,
                    readOnly: widget.isFrozen,
                    decoration: InputDecoration(
                      hintText: '输入图片 URL 或从媒体库选择',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.image_outlined),
                      suffixIcon: value.isEmpty
                          ? null
                          : IconButton(
                              tooltip: '清除选择',
                              onPressed: widget.isFrozen
                                  ? null
                                  : () => setState(
                                      () => _setFieldValue(field.key, ''),
                                    ),
                              icon: const Icon(Icons.clear),
                            ),
                    ),
                    onChanged: (val) => _setFieldValue(field.key, val),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: widget.isFrozen || widget.api == null
                      ? null
                      : () => _pickMedia(field),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('从媒体库选择'),
                ),
              ],
            ),
          ],
        );
      case 'input':
      default:
        return TextFormField(
          initialValue: _fieldValue(field.key)?.toString(),
          decoration: InputDecoration(
            labelText: field.label,
            helperText: field.hint,
            border: const OutlineInputBorder(),
          ),
          readOnly: widget.isFrozen,
          onSaved: (val) => _setFieldValue(field.key, val),
          validator: field.required
              ? (val) => (val == null || val.isEmpty) ? '该项必填' : null
              : null,
        );
    }
  }
}

class SynonymRuleEditor extends StatefulWidget {
  const SynonymRuleEditor({
    super.key,
    required this.initialValue,
    required this.onChanged,
    this.readOnly = false,
  });

  final dynamic initialValue;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;
  final bool readOnly;

  @override
  State<SynonymRuleEditor> createState() => _SynonymRuleEditorState();
}

class _SynonymRuleEditorState extends State<SynonymRuleEditor> {
  late List<Map<String, dynamic>> rules;

  @override
  void initState() {
    super.initState();
    rules = [];
    if (widget.initialValue is List) {
      for (dynamic item in widget.initialValue as List) {
        if (item is Map) {
          rules.add(Map<String, dynamic>.from(item));
        }
      }
    }
  }

  void _addRule() {
    setState(() {
      rules.add({'mode': 'equivalent', 'terms': <String>[], 'target': ''});
      widget.onChanged(rules);
    });
  }

  void _removeRule(int index) {
    setState(() {
      rules.removeAt(index);
      widget.onChanged(rules);
    });
  }

  void _moveRule(int index, int direction) {
    int targetIndex = index + direction;
    if (targetIndex < 0 || targetIndex >= rules.length) {
      return;
    }
    setState(() {
      Map<String, dynamic> rule = rules.removeAt(index);
      rules.insert(targetIndex, rule);
      widget.onChanged(rules);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF14B8A6).withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFF14B8A6).withValues(alpha: 0.16),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF14B8A6).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.account_tree,
                      color: Color(0xFF14B8A6),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '同义词规则',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '等价组表示互换，映射规则表示归一到目标词。',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  Chip(
                    avatar: Icon(Icons.sync_alt, size: 18),
                    label: Text('等价组'),
                  ),
                  Chip(
                    avatar: Icon(Icons.arrow_right_alt, size: 18),
                    label: Text('单向映射'),
                  ),
                  Chip(
                    avatar: Icon(Icons.drag_indicator, size: 18),
                    label: Text('支持排序'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (rules.isEmpty) const AdminStatusView.empty(title: '暂无同义词规则'),
        if (rules.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              int columnCount = 1;
              if (constraints.maxWidth >= 1200) {
                columnCount = 3;
              } else if (constraints.maxWidth >= 760) {
                columnCount = 2;
              }

              double gap = 12;
              double availableWidth = constraints.maxWidth;
              double cardWidth = availableWidth;
              if (columnCount > 1) {
                cardWidth =
                    (availableWidth - gap * (columnCount - 1)) / columnCount;
              }

              double maxCardWidth = 560;
              if (cardWidth > maxCardWidth) {
                cardWidth = maxCardWidth;
              }

              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (int index = 0; index < rules.length; index++)
                    SizedBox(
                      width: cardWidth,
                      child: _SynonymRuleCard(
                        index: index,
                        rule: rules[index],
                        readOnly: widget.readOnly,
                        onChanged: (rule) {
                          rules[index] = rule;
                          widget.onChanged(rules);
                        },
                        onMoveUp: () => _moveRule(index, -1),
                        onMoveDown: () => _moveRule(index, 1),
                        onDelete: () => _removeRule(index),
                      ),
                    ),
                ],
              );
            },
          ),
        if (!widget.readOnly) ...[
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: _addRule,
              icon: const Icon(Icons.add),
              label: const Text('新增规则卡片'),
            ),
          ),
        ],
      ],
    );
  }
}

class _SynonymRuleCard extends StatefulWidget {
  const _SynonymRuleCard({
    required this.index,
    required this.rule,
    required this.readOnly,
    required this.onChanged,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onDelete,
  });

  final int index;
  final Map<String, dynamic> rule;
  final bool readOnly;
  final ValueChanged<Map<String, dynamic>> onChanged;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onDelete;

  @override
  State<_SynonymRuleCard> createState() => _SynonymRuleCardState();
}

class _SynonymRuleCardState extends State<_SynonymRuleCard> {
  late String mode;
  late List<String> terms;
  late TextEditingController termController;
  late TextEditingController targetController;

  @override
  void initState() {
    super.initState();
    mode = widget.rule['mode']?.toString() ?? 'equivalent';
    terms = [];
    dynamic rawTerms = widget.rule['terms'];
    if (rawTerms is List) {
      terms = rawTerms.map((item) => item.toString()).toList();
    }
    termController = TextEditingController();
    targetController = TextEditingController(
      text: widget.rule['target']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    termController.dispose();
    targetController.dispose();
    super.dispose();
  }

  void _notifyChanged() {
    widget.onChanged({
      'mode': mode,
      'terms': List<String>.from(terms),
      'target': targetController.text.trim(),
    });
  }

  void _addTerm(String value) {
    String term = value.trim();
    if (term.isEmpty || terms.contains(term)) {
      return;
    }
    setState(() {
      terms.add(term);
      termController.clear();
      _notifyChanged();
    });
  }

  @override
  Widget build(BuildContext context) {
    Color accentColor = mode == 'mapping' ? Colors.deepOrange : Colors.indigo;
    String modeLabel = mode == 'mapping' ? '单向映射' : '等价组';
    String modeDescription = mode == 'mapping'
        ? '左侧词条统一归一到右侧目标词'
        : '这些词条彼此互换，搜索视为同一概念';

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: accentColor.withValues(alpha: 0.16)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${widget.index + 1}',
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '规则卡片 ${widget.index + 1}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        modeDescription,
                        style: TextStyle(
                          color: Colors.grey.shade700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Chip(
                  avatar: Icon(
                    mode == 'mapping' ? Icons.arrow_right_alt : Icons.sync_alt,
                    size: 18,
                    color: accentColor,
                  ),
                  label: Text(modeLabel),
                  side: BorderSide(color: accentColor.withValues(alpha: 0.22)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(18),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (mode == 'mapping') {
                    if (constraints.maxWidth < 700) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTermCloud(
                            accentColor: accentColor,
                            title: '源词条',
                            terms: terms,
                            alignCenter: false,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: Icon(
                                Icons.arrow_downward,
                                color: accentColor,
                              ),
                            ),
                          ),
                          _buildTargetPreview(accentColor),
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: _buildTermCloud(
                            accentColor: accentColor,
                            title: '源词条',
                            terms: terms,
                            alignCenter: false,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Icon(
                            Icons.arrow_forward_ios,
                            color: accentColor,
                          ),
                        ),
                        Expanded(child: _buildTargetPreview(accentColor)),
                      ],
                    );
                  }

                  return _buildTermCloud(
                    accentColor: accentColor,
                    title: '等价词条',
                    terms: terms,
                    alignCenter: true,
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            if (!widget.readOnly) ...[
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(
                    value: 'equivalent',
                    icon: Icon(Icons.sync_alt),
                    label: Text('等价组'),
                  ),
                  ButtonSegment<String>(
                    value: 'mapping',
                    icon: Icon(Icons.arrow_right_alt),
                    label: Text('单向映射'),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (selected) {
                  if (selected.isEmpty) {
                    return;
                  }
                  setState(() {
                    mode = selected.first;
                    _notifyChanged();
                  });
                },
                showSelectedIcon: false,
              ),
              if (mode == 'mapping') ...[
                const SizedBox(height: 12),
                TextField(
                  controller: targetController,
                  readOnly: widget.readOnly,
                  decoration: const InputDecoration(
                    labelText: '映射到',
                    hintText: '目标词',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _notifyChanged();
                    });
                  },
                ),
              ],
            ] else if (mode == 'mapping') ...[
              const SizedBox(height: 12),
              _buildReadOnlyTargetField(accentColor),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: terms.map((term) {
                return InputChip(
                  label: Text(term),
                  onDeleted: widget.readOnly
                      ? null
                      : () {
                          setState(() {
                            terms.remove(term);
                            _notifyChanged();
                          });
                        },
                );
              }).toList(),
            ),
            if (!widget.readOnly) ...[
              const SizedBox(height: 12),
              TextField(
                controller: termController,
                decoration: const InputDecoration(
                  hintText: '输入词条后按回车添加',
                  suffixIcon: Icon(Icons.add),
                ),
                onSubmitted: _addTerm,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: widget.readOnly ? null : widget.onMoveUp,
                  icon: const Icon(Icons.arrow_upward),
                  label: const Text('上移'),
                ),
                TextButton.icon(
                  onPressed: widget.readOnly ? null : widget.onMoveDown,
                  icon: const Icon(Icons.arrow_downward),
                  label: const Text('下移'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: widget.readOnly ? null : widget.onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('删除'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTermCloud({
    required Color accentColor,
    required String title,
    required List<String> terms,
    required bool alignCenter,
  }) {
    return Column(
      crossAxisAlignment: alignCenter
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(color: accentColor, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (terms.isEmpty)
          Text('暂无词条', style: TextStyle(color: Colors.grey.shade600))
        else
          Wrap(
            alignment: alignCenter ? WrapAlignment.center : WrapAlignment.start,
            spacing: 8,
            runSpacing: 8,
            children: terms
                .map(
                  (term) => Chip(
                    label: Text(term),
                    side: BorderSide(
                      color: accentColor.withValues(alpha: 0.18),
                    ),
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surfaceContainer,
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildTargetPreview(Color accentColor) {
    final theme = Theme.of(context);
    String targetText = targetController.text.trim();
    if (targetText.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accentColor.withValues(alpha: 0.16)),
        ),
        child: Text(
          '目标词待填写',
          style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '目标词',
            style: TextStyle(color: accentColor, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              targetText,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyTargetField(Color accentColor) {
    String targetText = targetController.text.trim();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accentColor.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(Icons.flag_outlined, color: accentColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              targetText.isEmpty ? '目标词未填写' : '映射到：$targetText',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _TagInput extends StatefulWidget {
  const _TagInput({
    super.key,
    required this.label,
    required this.initialValue,
    required this.onChanged,
    this.readOnly = false,
  });

  final String label;
  final List<String> initialValue;
  final ValueChanged<List<String>> onChanged;
  final bool readOnly;

  @override
  State<_TagInput> createState() => _TagInputState();
}

class _TagInputState extends State<_TagInput> {
  late List<String> _tags;
  final _ctrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tags = List<String>.from(widget.initialValue);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add(String val) {
    val = val.trim();
    if (val.isNotEmpty && !_tags.contains(val)) {
      setState(() {
        _tags.add(val);
        widget.onChanged(_tags);
        _ctrl.clear();
      });
    }
  }

  void _remove(String val) {
    setState(() {
      _tags.remove(val);
      widget.onChanged(_tags);
    });
  }

  void commitPendingInput() {
    if (!widget.readOnly) {
      _add(_ctrl.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ..._tags.map(
              (tag) => Chip(
                label: Text(tag),
                onDeleted: widget.readOnly ? null : () => _remove(tag),
              ),
            ),
            if (!widget.readOnly)
              SizedBox(
                width: 150,
                child: TextField(
                  controller: _ctrl,
                  decoration: InputDecoration(
                    hintText: '${t(context, 'add_tag')}...',
                    isDense: true,
                  ),
                  onSubmitted: _add,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

enum AlertType { info, warning, error, success }

class AlertBanner extends StatelessWidget {
  const AlertBanner({super.key, required this.message, required this.type});

  final String message;
  final AlertType type;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Color bgColor;
    Color borderColor;
    Color textColor;
    IconData icon;

    switch (type) {
      case AlertType.warning:
        bgColor =
            isDark
                ? const Color(0xFF78350F).withValues(alpha: 0.35)
                : Colors.orange.shade50;
        borderColor =
            isDark
                ? Colors.orange.shade800.withValues(alpha: 0.5)
                : Colors.orange.shade200;
        textColor = isDark ? Colors.orange.shade200 : Colors.orange.shade900;
        icon = Icons.warning_amber_rounded;
        break;
      case AlertType.error:
        bgColor =
            isDark
                ? const Color(0xFF7F1D1D).withValues(alpha: 0.35)
                : Colors.red.shade50;
        borderColor =
            isDark
                ? Colors.red.shade800.withValues(alpha: 0.5)
                : Colors.red.shade200;
        textColor = isDark ? Colors.red.shade200 : Colors.red.shade900;
        icon = Icons.error_outline;
        break;
      case AlertType.success:
        bgColor =
            isDark
                ? const Color(0xFF14532D).withValues(alpha: 0.35)
                : Colors.green.shade50;
        borderColor =
            isDark
                ? Colors.green.shade800.withValues(alpha: 0.5)
                : Colors.green.shade200;
        textColor = isDark ? Colors.green.shade200 : Colors.green.shade900;
        icon = Icons.check_circle_outline;
        break;
      case AlertType.info:
        bgColor =
            isDark
                ? const Color(0xFF1E3A8A).withValues(alpha: 0.35)
                : Colors.blue.shade50;
        borderColor =
            isDark
                ? Colors.blue.shade800.withValues(alpha: 0.5)
                : Colors.blue.shade200;
        textColor = isDark ? Colors.blue.shade200 : Colors.blue.shade900;
        icon = Icons.info_outline;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: textColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
