// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:asciicast_editor/asciicast_editor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/l10n/app_localizations.dart';
import 'package:windblog_admin_flutter/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  test(
    'notification controller updates one persistent task and evicts transient tasks',
    () {
      final controller = AdminNotificationController();

      for (int index = 0; index < 6; index++) {
        controller.showTransient(message: 'message $index');
      }
      expect(controller.transientNotifications, hasLength(5));
      expect(controller.transientNotifications.first.message, 'message 5');

      controller.showPersistent(taskId: 'task-1', title: '上传', message: '准备上传');
      controller.updatePersistent(
        taskId: 'task-1',
        message: '上传 50%',
        progressMode: AdminNotificationProgressMode.determinate,
        progress: 0.5,
      );
      expect(controller.persistentNotifications, hasLength(1));
      expect(controller.persistentNotifications.first.progress, 0.5);
      expect(controller.persistentNotifications.first.message, '上传 50%');

      controller.completePersistent(taskId: 'task-1', message: '完成');
      controller.recordNavigation();
      controller.recordNavigation();
      controller.recordNavigation();
      expect(controller.persistentNotifications, isEmpty);
      expect(
        controller.transientNotifications.any((item) => item.message == '完成'),
        isTrue,
      );
      controller.clear();
    },
  );

  testWidgets('notification host renders right-bottom queue', (
    WidgetTester tester,
  ) async {
    final controller = AdminNotificationController();
    await tester.pumpWidget(
      MaterialApp(
        home: AdminNotificationHost(
          api: AdminApiClient(),
          controller: controller,
          child: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );
    controller.showPersistent(
      taskId: 'render-task',
      title: '上传中',
      message: '文件：50%',
      progressMode: AdminNotificationProgressMode.determinate,
      progress: 0.5,
    );
    await tester.pump();
    expect(find.text('上传中'), findsOneWidget);
    expect(find.text('文件：50%'), findsOneWidget);
    controller.clear();
  });

  testWidgets('tapping notification opens selectable and copyable details dialog', (
    WidgetTester tester,
  ) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final controller = AdminNotificationController();
    addTearDown(controller.clear);
    const longMessage =
        '第一行详细错误堆栈信息：Connection refused while connecting to upstream service at 127.0.0.1:8080\n'
        '第二行完整异常原因：TimeoutException after 30s waiting for response headers';

    await tester.pumpWidget(
      MaterialApp(
        home: AdminNotificationHost(
          api: AdminApiClient(),
          controller: controller,
          child: const Scaffold(body: SizedBox.expand()),
        ),
      ),
    );

    controller.showTransient(
      title: '请求失败',
      message: longMessage,
      severity: AdminNotificationSeverity.error,
    );
    await tester.pumpAndSettle();

    expect(find.text('点击查看详情'), findsOneWidget);
    await tester.tap(find.text('请求失败'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(SelectableText),
      ),
      findsNWidgets(2),
    );
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(longMessage),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('复制内容'));
    await tester.pump();
    expect(copiedText, '请求失败\n$longMessage');
    expect(find.text('已复制'), findsOneWidget);

    // Even if the transient notification expires while reading, details remain visible.
    controller.clear();
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(longMessage),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  test('Codex topic and draft results remain in the persistent stack', () {
    final controller = AdminNotificationController();
    final api = AdminApiClient();

    controller.trackTopicDiscovery(
      api: api,
      run: {'id': 12, 'status': 'SUCCEEDED', 'topicCount': 3},
    );
    controller.trackDraftGeneration(
      api: api,
      job: {'id': 21, 'status': 'DRAFT_CREATED', 'postId': 9},
    );

    expect(controller.persistentNotifications, hasLength(2));
    expect(
      controller.persistentNotifications.any(
        (item) => item.message.contains('3 个话题') && item.completed,
      ),
      isTrue,
    );
    expect(
      controller.persistentNotifications.any(
        (item) => item.message.contains('文章 #9') && item.completed,
      ),
      isTrue,
    );
    controller.clear();
  });

  testWidgets('show login page', (WidgetTester tester) async {
    final api = AdminApiClient();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en', ''), Locale('zh', '')],
        home: LoginPage(api: api, onLogin: (baseUrl, token) async {}),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('WindBlog Admin Panel'), findsOneWidget);
  });

  testWidgets('Ctrl+K focuses the current admin search field', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AdminShortcutHost(
          child: Scaffold(
            body: Column(
              children: [
                const TextField(key: Key('unrelatedField')),
                AdminShortcutSearchField(
                  key: const Key('adminSearchField'),
                  decoration: const InputDecoration(labelText: '搜索'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('unrelatedField')));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    final searchField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('adminSearchField')),
        matching: find.byType(TextField),
      ),
    );
    expect(searchField.focusNode?.hasFocus, isTrue);
  });

  testWidgets('session expired login keeps authenticated workspace state', (
    WidgetTester tester,
  ) async {
    final GlobalKey<_SessionWorkspaceHarnessState> harnessKey =
        GlobalKey<_SessionWorkspaceHarnessState>();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: false,
          splashFactory: NoSplash.splashFactory,
        ),
        home: _SessionWorkspaceHarness(key: harnessKey),
      ),
    );

    await tester.tap(find.text('Increase'));
    await tester.pump();
    expect(find.text('Count: 1'), findsOneWidget);

    harnessKey.currentState!.showSessionExpiredLogin();
    await tester.pump();
    expect(find.text('Re-login'), findsOneWidget);
    expect(find.text('Count: 1'), findsOneWidget);

    harnessKey.currentState!.hideSessionExpiredLogin();
    await tester.pump();
    expect(find.text('Re-login'), findsNothing);
    expect(find.text('Count: 1'), findsOneWidget);
  });

  testWidgets('structured form renders synonym rule cards', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: false,
          splashFactory: NoSplash.splashFactory,
        ),
        home: Scaffold(
          body: SynonymRuleEditor(
            initialValue: const <Map<String, dynamic>>[],
            onChanged: (rules) {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('新增规则卡片'));
    await tester.pump();
    expect(find.text('规则卡片 1'), findsOneWidget);
    expect(find.text('等价组'), findsAtLeastNWidgets(1));
    expect(find.text('输入词条后按回车添加'), findsOneWidget);
  });

  testWidgets('links add button opens add link page', (
    WidgetTester tester,
  ) async {
    int? selectedLinkType;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          useMaterial3: false,
          splashFactory: NoSplash.splashFactory,
        ),
        home: DefaultTabController(
          length: 2,
          child: Scaffold(
            body: LinksAddButton(
              label: '添加链接',
              onOpen: (defaultLinkType) {
                selectedLinkType = defaultLinkType;
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('linksAddButton')));
    await tester.pump();

    expect(selectedLinkType, 0);
  });

  testWidgets(
    'pressing backquote opens developer options and enters asciicast_editor test menu',
    (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const MaterialApp(
          home: AdminShortcutHost(
            child: Scaffold(body: Center(child: Text('Home Screen'))),
          ),
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('adminDeveloperOptionsDialog')),
        findsOneWidget,
      );
      expect(find.text('开发者选项'), findsOneWidget);
      expect(
        find.byKey(const Key('enterDeveloperTestMenuButton')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('enterDeveloperTestMenuButton')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('adminDeveloperTestMenuPage')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('asciicastEditorTestBench')), findsOneWidget);
      expect(find.byType(AsciicastEditor), findsOneWidget);
    },
  );

  testWidgets(
    'AsciicastEditor and AsciicastEditorDialog render DropdownButton without MaterialLocalizations error in zh_CN locale',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const sampleCast =
          '{"version": 2, "width": 80, "height": 24}\n'
          '[0.1, "o", "hello\\r\\n"]\n';

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh', 'CN'),
          supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => AsciicastEditorDialog.show(
                      context,
                      initialCastContent: sampleCast,
                    ),
                    child: const Text('OpenDialog'),
                  ),
                  const Expanded(
                    child: AsciicastEditor(initialCastContent: sampleCast),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('主题: ${TerminalPreviewTheme.termuiDark.label}'),
        findsOneWidget,
      );

      await tester.tap(
        find.text('主题: ${TerminalPreviewTheme.termuiDark.label}'),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(
        find.text('主题: ${TerminalPreviewTheme.dracula.label}').last,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text('主题: ${TerminalPreviewTheme.dracula.label}'),
        findsOneWidget,
      );

      await tester.tap(find.text('OpenDialog'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('关闭'), findsOneWidget);
    },
  );
}

class _SessionWorkspaceHarness extends StatefulWidget {
  const _SessionWorkspaceHarness({super.key});

  @override
  State<_SessionWorkspaceHarness> createState() {
    return _SessionWorkspaceHarnessState();
  }
}

class _SessionWorkspaceHarnessState extends State<_SessionWorkspaceHarness> {
  bool isSessionExpired = false;

  void showSessionExpiredLogin() {
    setState(() {
      isSessionExpired = true;
    });
  }

  void hideSessionExpiredLogin() {
    setState(() {
      isSessionExpired = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminAuthenticatedWorkspace(
      showSessionExpiredLogin: isSessionExpired,
      workspace: const _WorkspaceStateProbe(),
      sessionExpiredLogin: const Positioned.fill(
        child: ColoredBox(
          color: Colors.black54,
          child: Center(child: Text('Re-login')),
        ),
      ),
    );
  }
}

class _WorkspaceStateProbe extends StatefulWidget {
  const _WorkspaceStateProbe();

  @override
  State<_WorkspaceStateProbe> createState() {
    return _WorkspaceStateProbeState();
  }
}

class _WorkspaceStateProbeState extends State<_WorkspaceStateProbe> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Text('Count: $count'),
          TextButton(
            onPressed: () {
              setState(() {
                count = count + 1;
              });
            },
            child: const Text('Increase'),
          ),
        ],
      ),
    );
  }
}
