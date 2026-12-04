import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _FakeEdgeAdminApiClient extends AdminApiClient {
  @override
  Future<List<EdgeNode>> listEdgeNodes() async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('EdgeNodeInstallScriptBuilder', () {
    test('builds lightweight WESP edge install script with defaults', () {
      final script = EdgeNodeInstallScriptBuilder.build(
        nodeId: '',
        region: BlogRegion.global,
      );

      expect(script, contains('#!/usr/bin/env bash'));
      expect(script, contains("NODE_ID='edge-node-1'"));
      expect(script, contains("NODE_REGION='global'"));
      expect(script, contains('EDGE_APP_HTTP_PORT=8081'));
      expect(
        script,
        contains(
          "WINDBLOG_EDGE_IMAGE='docker.io/hhjmk/windblog_quarkus:latest'",
        ),
      );
      expect(script, contains('WINDBLOG_WESP_ENABLED=true'));
      expect(script, contains('WINDBLOG_NODE_ROLE=edge'));
      expect(script, contains('QUARKUS_PROFILE=edge'));
      expect(
        script,
        contains('container_name: windblog-edge-edge-node-1-node'),
      );
    });

    test('sanitizes node id and applies custom image, port, and https url', () {
      final script = EdgeNodeInstallScriptBuilder.build(
        nodeId: 'home edge/01',
        region: BlogRegion.cn,
        httpPort: 58181,
        imageVariant: EdgeNodeInstallImageVariant.jvm,
        customImage: 'docker.1ms.run/hhjmk/windblog_quarkus:latest-jvm',
        externalUrl: 'https://edge-cn.example.com',
      );

      expect(script, contains("NODE_ID='home-edge-01'"));
      expect(script, contains("NODE_REGION='cn'"));
      expect(script, contains('EDGE_APP_HTTP_PORT=58181'));
      expect(
        script,
        contains(
          "WINDBLOG_EDGE_IMAGE='docker.1ms.run/hhjmk/windblog_quarkus:latest-jvm'",
        ),
      );
      expect(
        script,
        contains("WINDBLOG_SITE_PUBLIC_URL='https://edge-cn.example.com'"),
      );
      expect(script, contains('COOKIE_SECURE=true'));
    });

    test('extracts port from target URL', () {
      expect(
        EdgeNodeInstallScriptBuilder.extractPortFromUrl(
          'http://192.168.1.20:58181',
        ),
        58181,
      );
      expect(
        EdgeNodeInstallScriptBuilder.extractPortFromUrl(
          'https://edge.example.com',
        ),
        isNull,
      );
    });
  });

  testWidgets('Add edge node dialog previews and copies install script', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EdgeNodesPage(
            api: _FakeEdgeAdminApiClient(),
            onAuthError: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('新增节点'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('edge_node_install_script_section')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('edge_node_install_script_preview')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('copy_edge_install_script_button')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('add_edge_node_id_field')),
      'tokyo-edge-1',
    );
    await tester.enterText(
      find.byKey(const Key('add_edge_node_target_url_field')),
      'http://10.0.0.12:58182',
    );
    await tester.pumpAndSettle();

    final previewSelectable = tester.widget<SelectableText>(
      find.descendant(
        of: find.byKey(const Key('edge_node_install_script_preview')),
        matching: find.byType(SelectableText),
      ),
    );
    expect(previewSelectable.data, contains("NODE_ID='tokyo-edge-1'"));
    expect(previewSelectable.data, contains('EDGE_APP_HTTP_PORT=58182'));

    await tester.tap(find.byKey(const Key('copy_edge_install_script_button')));
    await tester.pump();

    expect(copiedText, isNotNull);
    expect(copiedText, contains("NODE_ID='tokyo-edge-1'"));
    expect(copiedText, contains('EDGE_APP_HTTP_PORT=58182'));
    expect(find.text('已复制'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('toggle_edge_install_script_preview_button')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('edge_node_install_script_preview')),
      findsNothing,
    );

    await tester.pump(const Duration(seconds: 3));
  });
}
