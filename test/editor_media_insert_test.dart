import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

MediaItem _media({
  required String fileName,
  required String mimeType,
  required String url,
  int mediaType = 2,
}) {
  return MediaItem(
    id: 1,
    storageKey: 'stored-file',
    url: url,
    requiresManualOriginal: false,
    fileName: fileName,
    mimeType: mimeType,
    size: 128,
    mediaType: mediaType,
    createdAt: DateTime(2026, 1, 1),
    referenced: false,
    references: const [],
  );
}

void main() {
  test('pasted image stays inline and uses the public /uploads path', () {
    final item = _media(
      fileName: '屏幕 [1].png',
      mimeType: 'image/png',
      url: 'https://admin.example.com/uploads/abc.png',
      mediaType: 0,
    );

    expect(markdownMediaReference(item), r'![屏幕 \[1\].png](/uploads/abc.png)');
  });

  test('office documents and archives become download links', () {
    for (final type in const [
      (
        '报告.docx',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      ),
      (
        '演示.pptx',
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      ),
      ('资源.zip', 'application/zip'),
      ('模型.glb', 'model/gltf-binary'),
    ]) {
      final item = _media(
        fileName: type.$1,
        mimeType: type.$2,
        url: 'https://admin.example.com/uploads/uuid.bin',
      );
      expect(markdownMediaReference(item), '[${type.$1}](/uploads/uuid.bin)');
    }
  });

  test('image mime types browsers cannot render fall back to links', () {
    final item = _media(
      fileName: '设计稿.psd',
      mimeType: 'image/vnd.adobe.photoshop',
      url: '/uploads/uuid.psd',
      mediaType: 0,
    );

    expect(markdownMediaReference(item), '[设计稿.psd](/uploads/uuid.psd)');
  });

  test('fallback name is used when the server stored an empty name', () {
    final item = _media(
      fileName: '  ',
      mimeType: 'application/zip',
      url: '/uploads/uuid.zip',
    );

    expect(
      markdownMediaReference(item, fallbackName: '粘贴的压缩包.zip'),
      '[粘贴的压缩包.zip](/uploads/uuid.zip)',
    );
  });

  test('external media urls are kept unchanged', () {
    final item = _media(
      fileName: 'external.bin',
      mimeType: 'application/octet-stream',
      url: 'https://cdn.example.com/files/external.bin',
    );

    expect(
      markdownMediaReference(item),
      '[external.bin](https://cdn.example.com/files/external.bin)',
    );
  });

  test('media without a url inserts nothing', () {
    final item = _media(
      fileName: 'pending.bin',
      mimeType: 'application/octet-stream',
      url: '',
    );

    expect(markdownMediaReference(item), isEmpty);
  });

  test('detects .cast files accurately and builds asciinema-player block', () {
    expect(isAsciicastFileName('demo.cast'), isTrue);
    expect(isAsciicastFileName('/uploads/session_01.CAST?v=1'), isTrue);
    expect(isAsciicastFileName('image.png'), isFalse);

    final block = asciinemaBlockMarkdown(
      src: '/uploads/demo.cast',
      title: '部署演示',
      idleTimeLimit: 2,
      pauseOnMarkers: true,
      speed: 1.5,
      markers: '3.0:安装依赖;8.0:完成',
    );
    expect(block, contains('::: asciinema-player'));
    expect(block, contains('src="/uploads/demo.cast"'));
    expect(block, contains('title="部署演示"'));
    expect(block, contains('idleTimeLimit=2'));
    expect(block, contains('pauseOnMarkers=true'));
    expect(block, contains('speed=1.5'));
    expect(block, contains('[部署演示](/uploads/demo.cast)'));
    expect(block, contains('::: /asciinema-player'));

    final outlineAnalysis = analyzeMarkdownOutline(block);
    final stats = outlineAnalysis['stats'] as Map<String, int>;
    expect(stats.containsKey('asciinema-player'), isFalse);
  });

  test('detects 3D model files accurately and builds model-3d block', () {
    expect(is3dModelFileName('robot.glb'), isTrue);
    expect(is3dModelFileName('/uploads/scene.GLTF?v=2#mesh'), isTrue);
    expect(is3dModelFileName('part.obj'), isTrue);
    expect(is3dModelFileName('bracket.stl'), isTrue);
    expect(is3dModelFileName('plate.3mf'), isTrue);
    expect(is3dModelFileName('/uploads/bambu_part.3MF?v=1'), isTrue);
    expect(is3dModelFileName('image.png'), isFalse);

    expect(model3dMimeType('robot.glb'), 'model/gltf-binary');
    expect(model3dMimeType('scene.gltf'), 'model/gltf+json');
    expect(model3dMimeType('part.obj'), 'model/obj');
    expect(model3dMimeType('bracket.stl'), 'model/stl');
    expect(model3dMimeType('plate.3mf'), 'model/3mf');

    final block = model3dBlockMarkdown(
      src: '/uploads/robot.glb',
      title: '机械臂模型',
      poster: '/uploads/robot.webp',
      height: 520,
      autoRotate: true,
      cameraControls: true,
      wireframe: true,
      background: '#111827',
    );
    expect(block, contains('::: model-3d'));
    expect(block, contains('src="/uploads/robot.glb"'));
    expect(block, contains('title="机械臂模型"'));
    expect(block, contains('poster="/uploads/robot.webp"'));
    expect(block, contains('height=520'));
    expect(block, contains('autoRotate=true'));
    expect(block, contains('wireframe=true'));
    expect(block, contains('background="#111827"'));
    expect(block, contains('[机械臂模型](/uploads/robot.glb)'));
    expect(block, contains('::: /model-3d'));

    final outlineAnalysis = analyzeMarkdownOutline(block);
    final stats = outlineAnalysis['stats'] as Map<String, int>;
    expect(stats.containsKey('model-3d'), isFalse);
  });

  testWidgets('renders model-3d container into Model3dPreviewCard', (
    tester,
  ) async {
    const markdown = '''
::: model-3d {src="/uploads/robot.glb", title="机械臂模型", height=520, autoRotate=true, wireframe=true}
[机械臂模型](/uploads/robot.glb)
::: /model-3d
''';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ArticlePreviewMarkdown(data: markdown),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Model3dPreviewCard), findsOneWidget);
    expect(find.text('3D · GLB'), findsOneWidget);
    expect(find.text('机械臂模型'), findsOneWidget);
    expect(find.text('交互式 3D 预览'), findsOneWidget);
  });
}
