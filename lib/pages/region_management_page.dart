part of 'package:windblog_admin_flutter/main.dart';

class RegionManagementPage extends StatefulWidget {
  const RegionManagementPage({
    super.key,
    required this.api,
    required this.onAuthError,
  });

  final AdminApiClient api;
  final VoidCallback onAuthError;

  @override
  State<RegionManagementPage> createState() => _RegionManagementPageState();
}

class _RegionManagementPageState extends State<RegionManagementPage> {
  static const List<(String, String)> _languageMatchOptions = [
    ('zh-cn', '简体中文 (zh-cn)'),
    ('zh-TW', '繁体中文 - 台湾 (zh-TW)'),
    ('zh-HK', '繁体中文 - 香港 (zh-HK)'),
    ('zh', '中文通用 (zh)'),
    ('en-US', '英语 - 美国 (en-US)'),
    ('en', '英语通用 (en)'),
    ('ja', '日语 (ja)'),
    ('ko', '韩语 (ko)'),
  ];

  bool _loading = true;
  String? _error;
  List<RegionRule> _rules = [];
  List<RegionLanguageSetting> _languages = [];

  static String _resolveLanguagePattern(String? rawPattern) {
    final trimmed = rawPattern?.trim() ?? '';
    if (trimmed.isEmpty) {
      return _languageMatchOptions.first.$1;
    }
    for (final option in _languageMatchOptions) {
      if (option.$1.toLowerCase() == trimmed.toLowerCase()) {
        return option.$1;
      }
    }
    return trimmed;
  }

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
      final results = await Future.wait([
        widget.api.listRegionRules(),
        widget.api.listRegionLanguages(),
      ]);
      if (mounted) {
        setState(() {
          _rules = results[0] as List<RegionRule>;
          _languages = results[1] as List<RegionLanguageSetting>;
        });
      }
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveLanguage(String region, String language) async {
    try {
      await widget.api.updateRegionLanguage(region, language);
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('默认语言已更新'), backgroundColor: Colors.green),
      );
      _load();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text('保存失败: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _saveRule(RegionRule rule) async {
    try {
      if (rule.id == null || rule.id == 0) {
        await widget.api.createRegionRule(rule);
      } else {
        await widget.api.updateRegionRule(rule.id!, rule);
      }
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('保存成功'), backgroundColor: Colors.green),
      );
      _load();
    } on UnauthorizedException {
      widget.onAuthError();
    } catch (e) {
      if (!mounted) return;
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text('保存失败: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _deleteRule(int id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除这个区域规则吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await widget.api.deleteRegionRule(id);
        _load();
      } catch (e) {
        if (!mounted) return;
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('删除失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showRuleDialog([RegionRule? existing]) {
    var name = existing?.name ?? '';
    var ruleType = (existing?.ruleType ?? 'DOMAIN').toUpperCase();
    var domainPattern = ruleType == 'DOMAIN' ? (existing?.pattern ?? '') : '';
    var languagePattern = ruleType == 'LANGUAGE'
        ? _resolveLanguagePattern(existing?.pattern)
        : _languageMatchOptions.first.$1;
    var region = existing?.region ?? 'global';
    var priority = existing?.priority ?? 0;
    var isEnabled = existing?.isEnabled ?? true;

    final languageOptions = <(String, String)>[
      ..._languageMatchOptions,
      if (!_languageMatchOptions.any(
        (option) => option.$1.toLowerCase() == languagePattern.toLowerCase(),
      ))
        (languagePattern, languagePattern),
    ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(existing == null ? '添加规则' : '编辑规则'),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        decoration: const InputDecoration(labelText: '名称'),
                        controller: TextEditingController(text: name)
                          ..selection = TextSelection.collapsed(
                            offset: name.length,
                          ),
                        onChanged: (v) => name = v,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(labelText: '规则类型'),
                        initialValue: ruleType,
                        items: const [
                          DropdownMenuItem(
                            value: 'DOMAIN',
                            child: Text('域名 (Domain)'),
                          ),
                          DropdownMenuItem(
                            value: 'LANGUAGE',
                            child: Text('语言 (Language)'),
                          ),
                        ],
                        onChanged: (v) => setState(() => ruleType = v!),
                      ),
                      const SizedBox(height: 12),
                      if (ruleType == 'LANGUAGE')
                        DropdownButtonFormField<String>(
                          key: const ValueKey('region-rule-language-pattern'),
                          decoration: const InputDecoration(
                            labelText: '匹配模式',
                            helperText: '按语言标记包含匹配，忽略大小写，例如 zh-cn 可匹配 zh-CN。',
                          ),
                          initialValue: languagePattern,
                          items: languageOptions
                              .map(
                                (option) => DropdownMenuItem<String>(
                                  value: option.$1,
                                  child: Text(option.$2),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => languagePattern = v);
                            }
                          },
                        )
                      else
                        TextField(
                          key: const ValueKey('region-rule-domain-pattern'),
                          decoration: const InputDecoration(
                            labelText: '匹配模式',
                            hintText: '例如: cn.biliwind.com',
                            helperText: '按完整域名精确匹配，忽略大小写、端口和末尾的点；不支持通配符。',
                          ),
                          controller: TextEditingController(text: domainPattern)
                            ..selection = TextSelection.collapsed(
                              offset: domainPattern.length,
                            ),
                          onChanged: (v) => domainPattern = v,
                        ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        decoration: const InputDecoration(labelText: '目标区域'),
                        initialValue: region,
                        items: BlogRegion.values
                            .map(
                              (r) => DropdownMenuItem(
                                value: r.code,
                                child: Text(r.displayName),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => setState(() => region = v!),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: const InputDecoration(
                          labelText: '优先级 (越大越优先)',
                        ),
                        keyboardType: TextInputType.number,
                        controller:
                            TextEditingController(text: priority.toString())
                              ..selection = TextSelection.collapsed(
                                offset: priority.toString().length,
                              ),
                        onChanged: (v) => priority = int.tryParse(v) ?? 0,
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        title: const Text('是否启用'),
                        value: isEnabled,
                        onChanged: (v) => setState(() => isEnabled = v),
                      ),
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
                    final trimmedName = name.trim();
                    final activePattern = ruleType == 'LANGUAGE'
                        ? languagePattern.trim()
                        : domainPattern.trim();
                    if (trimmedName.isEmpty || activePattern.isEmpty) {
                      AdminFeedback.showSnackBar(
                        context,
                        const SnackBar(
                          content: Text('名称和模式不能为空'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                      return;
                    }
                    _saveRule(
                      RegionRule(
                        id: existing?.id,
                        name: trimmedName,
                        ruleType: ruleType,
                        pattern: activePattern,
                        region: region,
                        priority: priority,
                        isEnabled: isEnabled,
                      ),
                    );
                    Navigator.pop(context);
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '区域默认语言',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '未单独配置的区域继承 global；.cn 与 .com 可分别设置。用户在前台切换语言后会通过 Cookie 覆盖此默认值。',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 20,
                    runSpacing: 8,
                    children: _languages
                        .map(
                          (setting) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${setting.displayName} (${setting.region})',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(width: 8),
                              DropdownButton<String>(
                                value:
                                    setting.defaultLanguage.toLowerCase() ==
                                        'en-us'
                                    ? 'en-US'
                                    : 'zh-cn',
                                items: const [
                                  DropdownMenuItem(
                                    value: 'zh-cn',
                                    child: Text('中文'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'en-US',
                                    child: Text('English'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    _saveLanguage(setting.region, value);
                                  }
                                },
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                onPressed: () => _showRuleDialog(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('添加规则'),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _load, child: const Text('刷新')),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '规则类型与匹配模式中的英文字母均不区分大小写。域名规则按完整 Host 精确匹配；语言规则按语言标记包含匹配。',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text('错误: $_error'))
                : _rules.isEmpty
                ? const Center(child: Text('暂无规则'))
                : AdminPinScopeBuilder(
                    builder: (context) {
                      const pinScope = 'regions';
                      final displayRules = AdminLocalPinStore.instance
                          .sortWithPinned(
                            pinScope,
                            _rules,
                            (r) => r.id ?? '${r.region}:${r.pattern}',
                          );
                      return ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: displayRules.length,
                        itemBuilder: (context, index) {
                          final rule = displayRules[index];
                          final pinId =
                              rule.id ?? '${rule.region}:${rule.pattern}';
                          final pinned = AdminLocalPinStore.instance.isPinned(
                            pinScope,
                            pinId,
                          );
                          return Card(
                            child: ListTile(
                              leading: Builder(
                                builder: (context) {
                                  final isDark =
                                      Theme.of(context).brightness ==
                                      Brightness.dark;
                                  return CircleAvatar(
                                    backgroundColor: rule.isEnabled
                                        ? (isDark
                                              ? const Color(0xFF14532D)
                                              : Colors.green.shade100)
                                        : (isDark
                                              ? const Color(0xFF334155)
                                              : Colors.grey.shade200),
                                    child: Text(
                                      rule.region.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: rule.isEnabled
                                            ? (isDark
                                                  ? Colors.green.shade200
                                                  : Colors.green.shade900)
                                            : (isDark
                                                  ? Colors.grey.shade300
                                                  : Colors.grey.shade800),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              title: Row(
                                children: [
                                  if (pinned) ...[
                                    const AdminPinnedBadge(),
                                    const SizedBox(width: 6),
                                  ],
                                  Expanded(
                                    child: Text(
                                      rule.name,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: Text(
                                '类型: ${rule.ruleType} | 模式: ${rule.pattern} | 优先级: ${rule.priority}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AdminPinButton(
                                    scope: pinScope,
                                    itemId: pinId,
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit),
                                    onPressed: () => _showRuleDialog(rule),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    onPressed: () => _deleteRule(rule.id!),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
