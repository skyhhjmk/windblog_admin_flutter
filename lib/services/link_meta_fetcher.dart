import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/models.dart';

/// Fetches and parses HTML metadata (title, description, favicon) directly from
/// the Flutter client using realistic browser request headers.
class ClientLinkMetaFetcher {
  static const int _maxRedirects = 5;

  static const Map<String, String> _chromeHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36',
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,'
        'image/avif,image/webp,image/apng,*/*;q=0.8,'
        'application/signed-exchange;v=b3;q=0.7',
    'Accept-Language': 'zh-CN,zh;q=0.9,en-US;q=0.8,en;q=0.7',
    'Cache-Control': 'no-cache',
    'Pragma': 'no-cache',
    'Upgrade-Insecure-Requests': '1',
    'Sec-CH-UA':
        '"Chromium";v="136", "Google Chrome";v="136", "Not.A/Brand";v="99"',
    'Sec-CH-UA-Mobile': '?0',
    'Sec-CH-UA-Platform': '"Windows"',
    'Sec-Fetch-Dest': 'document',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-Site': 'none',
    'Sec-Fetch-User': '?1',
  };

  static const Map<String, String> _firefoxHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:138.0) '
        'Gecko/20100101 Firefox/138.0',
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'zh-CN,zh;q=0.8,zh-TW;q=0.7,zh-HK;q=0.5,en-US;q=0.3,en;q=0.2',
    'Upgrade-Insecure-Requests': '1',
    'Sec-Fetch-Dest': 'document',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-Site': 'none',
    'Sec-Fetch-User': '?1',
  };

  static Future<LinkMetaResponse> fetch(
    String rawUrl, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        !uri.hasScheme ||
        (uri.scheme.toLowerCase() != 'http' &&
            uri.scheme.toLowerCase() != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException('URL 必须是有效的 http 或 https 地址');
    }

    final ownsClient = client == null;
    final httpClient = client ?? http.Client();
    try {
      var result = await _sendWithRedirects(
        httpClient,
        uri,
        _chromeHeaders,
        timeout,
      );

      if (result.response.statusCode == 403 ||
          result.response.statusCode == 406) {
        result = await _sendWithRedirects(
          httpClient,
          uri,
          _firefoxHeaders,
          timeout,
        );
      }

      if (result.response.statusCode < 200 ||
          result.response.statusCode >= 300) {
        throw Exception('HTTP ${result.response.statusCode}');
      }

      final html = utf8.decode(result.response.bodyBytes, allowMalformed: true);
      return parseHtml(html, result.finalUri);
    } finally {
      if (ownsClient) {
        httpClient.close();
      }
    }
  }

  static Future<({http.Response response, Uri finalUri})> _sendWithRedirects(
    http.Client client,
    Uri initialUri,
    Map<String, String> baseHeaders,
    Duration timeout,
  ) async {
    var currentUri = initialUri;
    String? cookieHeader;

    for (var hop = 0; hop <= _maxRedirects; hop++) {
      final request = http.Request('GET', currentUri)
        ..followRedirects = false
        ..headers.addAll(baseHeaders);
      if (cookieHeader != null && cookieHeader.isNotEmpty) {
        request.headers['Cookie'] = cookieHeader;
      }

      final streamed = await client.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);

      final isRedirect =
          response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303 ||
          response.statusCode == 307 ||
          response.statusCode == 308;
      final location = response.headers['location'];

      if (!isRedirect || location == null || location.trim().isEmpty) {
        return (response: response, finalUri: currentUri);
      }

      final setCookie = response.headers['set-cookie'];
      if (setCookie != null && setCookie.trim().isNotEmpty) {
        cookieHeader = _extractCookiePairs(setCookie);
      }

      final nextUri = currentUri.resolve(location.trim());
      if (nextUri.scheme.toLowerCase() != 'http' &&
          nextUri.scheme.toLowerCase() != 'https') {
        return (response: response, finalUri: currentUri);
      }
      currentUri = nextUri;
    }

    throw Exception('重定向次数过多');
  }

  static String _extractCookiePairs(String setCookieHeader) {
    final pairs = <String>[];
    for (final part in setCookieHeader.split(',')) {
      final firstSegment = part.split(';').first.trim();
      if (firstSegment.contains('=') &&
          !firstSegment.toLowerCase().startsWith('expires=')) {
        pairs.add(firstSegment);
      }
    }
    return pairs.join('; ');
  }

  static LinkMetaResponse parseHtml(String html, Uri baseUri) {
    var title = _extractTitle(html);
    if (title.isEmpty) {
      title =
          _extractMetaContent(html, 'property', 'og:title') ??
          _extractMetaContent(html, 'name', 'twitter:title') ??
          '';
    }
    if (title.length > 255) {
      title = title.substring(0, 255);
    }

    var description =
        _extractMetaContent(html, 'name', 'description') ??
        _extractMetaContent(html, 'property', 'og:description') ??
        _extractMetaContent(html, 'name', 'twitter:description') ??
        '';
    if (description.length > 500) {
      description = description.substring(0, 500);
    }

    final icon = _extractIcon(html, baseUri);
    return LinkMetaResponse(title: title, description: description, icon: icon);
  }

  static String _extractTitle(String html) {
    final match = RegExp(
      r'<title\b[^>]*>(.*?)</title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    if (match == null) {
      return '';
    }
    return _normalizeText(_decodeHtmlEntities(match.group(1) ?? ''));
  }

  static String? _extractMetaContent(
    String html,
    String attrName,
    String attrValue,
  ) {
    final metaTags = RegExp(
      r'<meta\b[^>]*>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(html);
    final targetValue = attrValue.toLowerCase();

    for (final match in metaTags) {
      final tag = match.group(0) ?? '';
      final attrs = _parseAttributes(tag);
      final actual = attrs[attrName.toLowerCase()]?.trim().toLowerCase();
      if (actual == targetValue) {
        final content = attrs['content'];
        if (content != null && content.trim().isNotEmpty) {
          return _normalizeText(_decodeHtmlEntities(content));
        }
      }
    }
    return null;
  }

  static String _extractIcon(String html, Uri baseUri) {
    final linkTags = RegExp(
      r'<link\b[^>]*>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(html);

    String? preferredIcon;
    String? appleTouchIcon;

    for (final match in linkTags) {
      final tag = match.group(0) ?? '';
      final attrs = _parseAttributes(tag);
      final rel = (attrs['rel'] ?? '').trim().toLowerCase();
      final href = (attrs['href'] ?? '').trim();
      if (rel.isEmpty || href.isEmpty) {
        continue;
      }
      final relTokens = rel.split(RegExp(r'\s+')).toSet();
      if (relTokens.contains('icon')) {
        preferredIcon ??= _resolveIconHref(href, baseUri);
      } else if (relTokens.contains('apple-touch-icon') ||
          relTokens.contains('apple-touch-icon-precomposed')) {
        appleTouchIcon ??= _resolveIconHref(href, baseUri);
      }
    }

    if (preferredIcon != null && preferredIcon.isNotEmpty) {
      return preferredIcon;
    }
    if (appleTouchIcon != null && appleTouchIcon.isNotEmpty) {
      return appleTouchIcon;
    }
    return '${baseUri.scheme}://${baseUri.authority}/favicon.ico';
  }

  static String _resolveIconHref(String rawHref, Uri baseUri) {
    final href = _decodeHtmlEntities(rawHref).trim();
    if (href.isEmpty) {
      return '';
    }
    if (href.startsWith('data:')) {
      return href;
    }
    try {
      return baseUri.resolve(href).toString();
    } catch (_) {
      return href;
    }
  }

  static Map<String, String> _parseAttributes(String tag) {
    final attrs = <String, String>{};
    final attrPattern = RegExp(
      r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+))''',
      dotAll: true,
    );
    for (final match in attrPattern.allMatches(tag)) {
      final key = (match.group(1) ?? '').toLowerCase();
      final value = match.group(2) ?? match.group(3) ?? match.group(4) ?? '';
      attrs[key] = value;
    }
    return attrs;
  }

  static String _normalizeText(String value) {
    return value.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _decodeHtmlEntities(String input) {
    if (!input.contains('&')) {
      return input;
    }
    return input.replaceAllMapped(RegExp(r'&(#x?[0-9a-fA-F]+|[a-zA-Z]+);'), (
      match,
    ) {
      final entity = match.group(1) ?? '';
      switch (entity) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
        case '#39':
          return "'";
        case 'nbsp':
          return ' ';
      }
      if (entity.startsWith('#x') || entity.startsWith('#X')) {
        final code = int.tryParse(entity.substring(2), radix: 16);
        if (code != null && code > 0 && code <= 0x10FFFF) {
          return String.fromCharCode(code);
        }
      } else if (entity.startsWith('#')) {
        final code = int.tryParse(entity.substring(1));
        if (code != null && code > 0 && code <= 0x10FFFF) {
          return String.fromCharCode(code);
        }
      }
      return match.group(0) ?? '';
    });
  }
}
