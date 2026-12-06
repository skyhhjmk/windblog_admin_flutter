import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/data/models.dart';
import 'package:windblog_admin_flutter/services/link_clipboard_codec.dart';

void main() {
  test('LinkClipboardCodec round-trips single AdminLinkItem with all fields', () {
    final item = AdminLinkItem(
      id: 101,
      name: 'GitHub',
      url: 'https://github.com',
      description: '代码托管平台',
      image: 'https://github.com/og.png',
      icon: 'https://github.com/favicon.ico',
      sortOrder: 5,
      status: 1,
      target: '_blank',
      redirectType: 2,
      showUrl: true,
      email: 'ops@example.com',
      note: '测试迁移备注',
      seoTitle: 'GitHub SEO',
      seoKeywords: 'git,code',
      seoDescription: 'SEO desc',
      placementUrl: 'https://github.com/friends',
      type: 9,
      monitoringEnabled: false,
      monitoringIntervalMinutes: 120,
      hideWhenBacklinkMissing: true,
      hideWhenOffline: true,
      monitoringKeywords: 'spam,ad',
      hideWhenKeywordFraudDetected: true,
      displayRegion: 'cn',
      backlinkCheckUrls: const ['https://github.com/links'],
      notifyOnBacklinkMissing: true,
      backlinkMissingGraceDays: 10,
      notifyOnOffline: true,
      offlineGraceDays: 14,
      notifyOnKeywordFraud: true,
      keywordFraudGraceDays: 3,
      navCategory: '开发工具',
    );

    final encoded = LinkClipboardCodec.encodeAdminItem(item);
    final decoded = LinkClipboardCodec.decode(encoded);

    expect(decoded.length, 1);
    final req = decoded.first;
    expect(req.name, 'GitHub');
    expect(req.url, 'https://github.com');
    expect(req.description, '代码托管平台');
    expect(req.icon, 'https://github.com/favicon.ico');
    expect(req.image, 'https://github.com/og.png');
    expect(req.sortOrder, 5);
    expect(req.status, 1);
    expect(req.target, '_blank');
    expect(req.redirectType, 2);
    expect(req.showUrl, true);
    expect(req.type, 9);
    expect(req.navCategory, '开发工具');
    expect(req.displayRegion, 'cn');
    expect(req.monitoringEnabled, false);
    expect(req.monitoringIntervalMinutes, 120);
    expect(req.backlinkCheckUrls, ['https://github.com/links']);
    expect(req.offlineGraceDays, 14);
  });

  test('LinkClipboardCodec encodes and decodes multiple links', () {
    final encoded = LinkClipboardCodec.encodeLinks([
      LinkCreateRequest(
        name: 'Tool A',
        url: 'https://a.example.com',
        type: 9,
        navCategory: 'AI 工具',
      ),
      LinkCreateRequest(
        name: 'Tool B',
        url: 'https://b.example.com',
        type: 9,
        navCategory: '设计资源',
      ),
    ]);

    final decoded = LinkClipboardCodec.decode(encoded);
    expect(decoded.length, 2);
    expect(decoded[0].name, 'Tool A');
    expect(decoded[0].navCategory, 'AI 工具');
    expect(decoded[1].name, 'Tool B');
    expect(decoded[1].navCategory, '设计资源');
  });

  test('LinkClipboardCodec accepts raw object or raw array JSON', () {
    final single = LinkClipboardCodec.decode(
      jsonEncode({'name': 'Single', 'url': 'https://single.example.com', 'type': 0}),
    );
    expect(single.length, 1);
    expect(single.first.name, 'Single');

    final array = LinkClipboardCodec.decode(
      jsonEncode([
        {'name': 'One', 'url': 'https://one.example.com'},
        {'name': 'Two', 'url': 'https://two.example.com'},
      ]),
    );
    expect(array.length, 2);
  });

  test('LinkClipboardCodec rejects empty, invalid JSON, and missing required fields', () {
    expect(() => LinkClipboardCodec.decode('   '), throwsA(isA<FormatException>()));
    expect(() => LinkClipboardCodec.decode('not json'), throwsA(isA<FormatException>()));
    expect(
      () => LinkClipboardCodec.decode(jsonEncode({'schema': 'windblog.links.v99', 'links': []})),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => LinkClipboardCodec.decode(jsonEncode({'name': 'Missing URL'})),
      throwsA(isA<FormatException>()),
    );
  });
}
