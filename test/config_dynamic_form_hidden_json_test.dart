import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/l10n/app_localizations.dart';
import 'package:windblog_admin_flutter/main.dart';

class _SyncLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _SyncLocalizationsDelegate(this.value);

  final AppLocalizations value;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<AppLocalizations> load(Locale locale) => SynchronousFuture(value);

  @override
  bool shouldReload(_SyncLocalizationsDelegate old) => false;
}

void main() {
  testWidgets(
    'ConfigDynamicForm hides hidden_json fields and preserves JSON map on save',
    (WidgetTester tester) async {
      final zh = AppLocalizations(const Locale('zh'));
      await zh.load();

      Map<String, dynamic>? saved;
      final schema = UISchema.fromMap({
        'type': 'object',
        'fields': [
          {'key': 'theme_color', 'label': '主题色', 'widget': 'input'},
          {'key': 'themes', 'label': '主题注册表', 'widget': 'hidden_json'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: [
            _SyncLocalizationsDelegate(zh),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('zh')],
          locale: const Locale('zh'),
          home: Scaffold(
            body: ConfigDynamicForm(
              schema: schema,
              initialValues: {
                'theme_color': '#1A1A1A',
                'themes': {'activeTheme': 'ocean', 'customThemes': []},
              },
              onSave: (values) => saved = values,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // hidden_json field must not be rendered as an editable TextFormField
      expect(find.text('主题注册表'), findsNothing);
      expect(find.byType(TextFormField), findsOneWidget);

      await tester.tap(find.byIcon(Icons.save));
      await tester.pumpAndSettle();

      expect(saved, isNotNull);
      expect(saved!['themes'], isA<Map<String, dynamic>>());
      expect(saved!['themes']['activeTheme'], 'ocean');
      expect(saved!['themes']['customThemes'], isA<List>());
    },
  );
}
