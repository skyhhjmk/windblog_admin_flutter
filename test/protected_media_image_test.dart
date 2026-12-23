import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/admin_api_client.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/main.dart';

class _PrivateImageApi extends AdminApiClient {
  int previews = 0;

  @override
  Future<String> issueAdminStepUp(String password) async => 'test-step-up';

  @override
  Future<Uint8List> previewProtectedImage(int id, String step) async {
    previews++;
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j8ioAAAAASUVORK5CYII=',
    );
  }
}

void main() {
  testWidgets('受保护图片在验证后以内存图片预览', (tester) async {
    final api = _PrivateImageApi()..token = 'test';
    final image = MediaItem(
      id: 480,
      storageKey: '',
      url: '',
      previewUrl: '',
      thumbnailUrl: '',
      requiresManualOriginal: false,
      processingStatus: 'COMPLETED',
      fileName: 'cover.jpg',
      mimeType: 'image/jpeg',
      size: 10,
      mediaType: 0,
      createdAt: DateTime.utc(2026),
      referenced: true,
      references: const [],
    );
    expect(image.needsAuthorizedPreview, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaDetailDialog(item: image, api: api),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton).first, findsOneWidget);
    expect(api.previews, 0);

    await tester.tap(find.byType(FilledButton).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'admin-password');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(api.previews, 1);
    expect(find.byType(Image), findsOneWidget);
  });
}
