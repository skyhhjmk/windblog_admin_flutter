import 'dart:convert';

import '../data/models.dart';

/// Encodes and decodes link definitions for clipboard transfer between
/// environments (e.g. test and production).
class LinkClipboardCodec {
  static const String schemaVersion = 'windblog.links.v1';

  static LinkCreateRequest fromAdminLinkItem(AdminLinkItem item) {
    return LinkCreateRequest(
      name: item.name,
      url: item.url,
      description: item.description,
      image: item.image,
      icon: item.icon,
      sortOrder: item.sortOrder,
      status: item.status,
      target: item.target,
      redirectType: item.redirectType,
      showUrl: item.showUrl,
      email: item.email,
      note: item.note,
      seoTitle: item.seoTitle,
      seoKeywords: item.seoKeywords,
      seoDescription: item.seoDescription,
      placementUrl: item.placementUrl,
      type: item.type ?? 0,
      monitoringEnabled: item.monitoringEnabled,
      monitoringIntervalMinutes: item.monitoringIntervalMinutes,
      hideWhenBacklinkMissing: item.hideWhenBacklinkMissing,
      hideWhenOffline: item.hideWhenOffline,
      monitoringKeywords: item.monitoringKeywords,
      hideWhenKeywordFraudDetected: item.hideWhenKeywordFraudDetected,
      displayRegion: item.displayRegion,
      backlinkCheckUrls: List<String>.from(item.backlinkCheckUrls),
      notifyOnBacklinkMissing: item.notifyOnBacklinkMissing,
      backlinkMissingGraceDays: item.backlinkMissingGraceDays,
      notifyOnOffline: item.notifyOnOffline,
      offlineGraceDays: item.offlineGraceDays,
      notifyOnKeywordFraud: item.notifyOnKeywordFraud,
      keywordFraudGraceDays: item.keywordFraudGraceDays,
      navCategory: item.navCategory,
    );
  }

  static String encodeSingle(LinkCreateRequest request) {
    return encodeLinks([request]);
  }

  static String encodeAdminItem(AdminLinkItem item) {
    return encodeLinks([fromAdminLinkItem(item)]);
  }

  static String encodeAdminItems(List<AdminLinkItem> items) {
    return encodeLinks(items.map(fromAdminLinkItem).toList());
  }

  static String encodeLinks(List<LinkCreateRequest> items) {
    final payload = <String, dynamic>{
      'schema': schemaVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'links': items.map((item) => item.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static List<LinkCreateRequest> decode(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('剪贴板中没有可粘贴的内容');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('剪贴板内容不是有效的 JSON 格式');
    }

    final List<Map<String, dynamic>> rawItems;
    if (decoded is Map<String, dynamic>) {
      if (decoded['links'] is List) {
        final schema = decoded['schema']?.toString();
        if (schema != null && schema.isNotEmpty && schema != schemaVersion) {
          throw FormatException('不支持的链接剪贴板版本：$schema');
        }
        rawItems = _asMapList(decoded['links'] as List);
      } else if (decoded.containsKey('name') || decoded.containsKey('url')) {
        rawItems = [decoded];
      } else {
        throw const FormatException('剪贴板 JSON 中未找到有效的链接数据');
      }
    } else if (decoded is List) {
      rawItems = _asMapList(decoded);
    } else {
      throw const FormatException('剪贴板内容格式不受支持');
    }

    if (rawItems.isEmpty) {
      throw const FormatException('剪贴板中的链接列表为空');
    }

    final result = <LinkCreateRequest>[];
    for (var i = 0; i < rawItems.length; i++) {
      final map = rawItems[i];
      final name = map['name']?.toString().trim() ?? '';
      final url = map['url']?.toString().trim() ?? '';
      if (name.isEmpty || url.isEmpty) {
        throw FormatException('第 ${i + 1} 条链接缺少必填的 name 或 url 字段');
      }
      result.add(_requestFromMap(map, name: name, url: url));
    }
    return result;
  }

  static List<Map<String, dynamic>> _asMapList(List<dynamic> list) {
    final items = <Map<String, dynamic>>[];
    for (final entry in list) {
      if (entry is Map<String, dynamic>) {
        items.add(entry);
      } else if (entry is Map) {
        items.add(
          entry.map((key, value) => MapEntry(key.toString(), value)),
        );
      } else {
        throw const FormatException('链接列表包含无效条目');
      }
    }
    return items;
  }

  static LinkCreateRequest _requestFromMap(
    Map<String, dynamic> map, {
    required String name,
    required String url,
  }) {
    String? optStr(String key) {
      final value = map[key]?.toString();
      if (value == null) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return LinkCreateRequest(
      name: name,
      url: url,
      description: optStr('description'),
      image: optStr('image'),
      icon: optStr('icon'),
      sortOrder: toInt(map['sortOrder']) ?? 0,
      status: toInt(map['status']) ?? 1,
      target: optStr('target') ?? '_blank',
      redirectType: toInt(map['redirectType']) ?? 1,
      showUrl: toBool(map['showUrl']) ?? true,
      email: optStr('email'),
      note: optStr('note'),
      seoTitle: optStr('seoTitle'),
      seoKeywords: optStr('seoKeywords'),
      seoDescription: optStr('seoDescription'),
      placementUrl: optStr('placementUrl'),
      type: toInt(map['type']) ?? 0,
      monitoringEnabled: toBool(map['monitoringEnabled']) ?? true,
      monitoringIntervalMinutes: toInt(map['monitoringIntervalMinutes']) ?? 60,
      hideWhenBacklinkMissing: toBool(map['hideWhenBacklinkMissing']) ?? false,
      hideWhenOffline: toBool(map['hideWhenOffline']) ?? false,
      monitoringKeywords: map['monitoringKeywords']?.toString().trim() ?? '',
      hideWhenKeywordFraudDetected:
          toBool(map['hideWhenKeywordFraudDetected']) ?? false,
      displayRegion: optStr('displayRegion') ?? 'global',
      backlinkCheckUrls: toStringList(map['backlinkCheckUrls']) ?? const [],
      notifyOnBacklinkMissing: toBool(map['notifyOnBacklinkMissing']) ?? false,
      backlinkMissingGraceDays: toInt(map['backlinkMissingGraceDays']) ?? 7,
      notifyOnOffline: toBool(map['notifyOnOffline']) ?? false,
      offlineGraceDays: toInt(map['offlineGraceDays']) ?? 7,
      notifyOnKeywordFraud: toBool(map['notifyOnKeywordFraud']) ?? false,
      keywordFraudGraceDays: toInt(map['keywordFraudGraceDays']) ?? 7,
      navCategory: optStr('navCategory'),
    );
  }
}
