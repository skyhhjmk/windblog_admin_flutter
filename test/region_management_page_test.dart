import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _MockRegionApiClient extends AdminApiClient {
  List<RegionRule> rules = [
    RegionRule(
      id: 1,
      name: '中文语言规则',
      ruleType: 'LANGUAGE',
      pattern: 'zh-CN',
      region: 'cn',
      priority: 10,
      isEnabled: true,
    ),
    RegionRule(
      id: 2,
      name: '法语历史规则',
      ruleType: 'LANGUAGE',
      pattern: 'fr-FR',
      region: 'global',
      priority: 5,
      isEnabled: true,
    ),
  ];

  RegionRule? lastCreatedRule;
  RegionRule? lastUpdatedRule;

  @override
  Future<List<RegionRule>> listRegionRules() async => List.of(rules);

  @override
  Future<List<RegionLanguageSetting>> listRegionLanguages() async => [
    RegionLanguageSetting(
      region: 'global',
      displayName: '国际站',
      defaultLanguage: 'en-US',
    ),
    RegionLanguageSetting(
      region: 'cn',
      displayName: '中国大陆',
      defaultLanguage: 'zh-cn',
    ),
  ];

  @override
  Future<RegionRule> createRegionRule(RegionRule rule) async {
    lastCreatedRule = rule;
    final created = RegionRule(
      id: rules.length + 1,
      name: rule.name,
      ruleType: rule.ruleType,
      pattern: rule.pattern,
      region: rule.region,
      priority: rule.priority,
      isEnabled: rule.isEnabled,
    );
    rules.add(created);
    return created;
  }

  @override
  Future<RegionRule> updateRegionRule(int id, RegionRule rule) async {
    lastUpdatedRule = rule;
    return rule;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'RegionManagementPage uses dropdown for language match pattern when adding rule',
    (tester) async {
      final api = _MockRegionApiClient();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RegionManagementPage(api: api, onAuthError: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('添加规则'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('region-rule-domain-pattern')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('region-rule-language-pattern')),
        findsNothing,
      );

      await tester.enterText(find.widgetWithText(TextField, '名称'), '英文优先规则');

      await tester.tap(find.text('域名 (Domain)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('语言 (Language)').last);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('region-rule-domain-pattern')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('region-rule-language-pattern')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey('region-rule-language-pattern')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('英语 - 美国 (en-US)').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();

      expect(api.lastCreatedRule, isNotNull);
      expect(api.lastCreatedRule!.name, '英文优先规则');
      expect(api.lastCreatedRule!.ruleType, 'LANGUAGE');
      expect(api.lastCreatedRule!.pattern, 'en-US');
    },
  );

  testWidgets(
    'RegionManagementPage normalizes case and preserves custom language patterns when editing',
    (tester) async {
      final api = _MockRegionApiClient();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RegionManagementPage(api: api, onAuthError: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final editButtons = find.byIcon(Icons.edit);
      expect(editButtons, findsNWidgets(2));

      // First rule has pattern 'zh-CN' -> normalized to 'zh-cn' in dropdown.
      await tester.tap(editButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('简体中文 (zh-cn)'), findsOneWidget);

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(api.lastUpdatedRule?.pattern, 'zh-cn');

      // Second rule has custom pattern 'fr-FR' -> preserved in dropdown.
      await tester.tap(find.byIcon(Icons.edit).at(1));
      await tester.pumpAndSettle();
      expect(find.text('fr-FR'), findsOneWidget);

      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(api.lastUpdatedRule?.pattern, 'fr-FR');
    },
  );
}
