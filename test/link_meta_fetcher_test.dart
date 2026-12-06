import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:windblog_admin_flutter/services/link_meta_fetcher.dart';

void main() {
  test('ClientLinkMetaFetcher fetches and parses HTML directly on client', () async {
    const html = '''
<!doctype html>
<html>
  <head>
    <title>WindBlog &amp; Tools</title>
    <meta content="A &quot;fast&quot; developer&#39;s toolkit" name="description" />
    <link rel="shortcut icon" href="/assets/icon.png" />
  </head>
  <body></body>
</html>
''';
    Uri? requestedUri;
    final mockClient = MockClient((request) async {
      requestedUri = request.url;
      return http.Response.bytes(
        utf8.encode(html),
        200,
        headers: {'content-type': 'text/html; charset=utf-8'},
        request: request,
      );
    });

    final meta = await ClientLinkMetaFetcher.fetch(
      'https://example.com/docs/index.html',
      client: mockClient,
    );

    expect(requestedUri.toString(), 'https://example.com/docs/index.html');
    expect(meta.title, 'WindBlog & Tools');
    expect(meta.description, 'A "fast" developer\'s toolkit');
    expect(meta.icon, 'https://example.com/assets/icon.png');
  });

  test('ClientLinkMetaFetcher falls back to OpenGraph and /favicon.ico', () {
    const html = '''
<html>
  <head>
    <meta property="og:title" content="OG Title" />
    <meta property="og:description" content="OG Description" />
  </head>
</html>
''';
    final meta = ClientLinkMetaFetcher.parseHtml(
      html,
      Uri.parse('https://tools.example.org/app/page'),
    );

    expect(meta.title, 'OG Title');
    expect(meta.description, 'OG Description');
    expect(meta.icon, 'https://tools.example.org/favicon.ico');
  });

  test('ClientLinkMetaFetcher resolves protocol-relative icon URLs', () {
    const html = '''
<html>
  <head>
    <title>CDN Site</title>
    <link rel="icon" href="//cdn.example.net/fav.svg" />
  </head>
</html>
''';
    final meta = ClientLinkMetaFetcher.parseHtml(
      html,
      Uri.parse('https://example.net/'),
    );

    expect(meta.icon, 'https://cdn.example.net/fav.svg');
  });

  test('ClientLinkMetaFetcher rejects non-http URLs', () async {
    expect(
      () => ClientLinkMetaFetcher.fetch('ftp://example.com/file'),
      throwsA(isA<FormatException>()),
    );
  });

  test('ClientLinkMetaFetcher throws on non-2xx HTTP responses', () async {
    final mockClient = MockClient((request) async {
      return http.Response('Not Found', 404, request: request);
    });

    expect(
      () => ClientLinkMetaFetcher.fetch(
        'https://example.com/missing',
        client: mockClient,
      ),
      throwsA(isA<Exception>()),
    );
  });

  test('ClientLinkMetaFetcher preserves real browser headers across redirects', () async {
    final seenUserAgents = <String>[];
    final mockClient = MockClient((request) async {
      seenUserAgents.add(request.headers['User-Agent'] ?? '');
      if (request.url.toString() == 'http://example.com/start') {
        return http.Response(
          '',
          301,
          headers: {'location': 'https://www.example.com/final'},
          request: request,
        );
      }
      return http.Response.bytes(
        utf8.encode('<title>Redirected</title><link rel="icon" href="/logo.png">'),
        200,
        request: request,
      );
    });

    final meta = await ClientLinkMetaFetcher.fetch(
      'http://example.com/start',
      client: mockClient,
    );

    expect(seenUserAgents.length, 2);
    expect(seenUserAgents[0], contains('Chrome/136.0.0.0'));
    expect(seenUserAgents[1], contains('Chrome/136.0.0.0'));
    expect(meta.title, 'Redirected');
    expect(meta.icon, 'https://www.example.com/logo.png');
  });

  test('ClientLinkMetaFetcher retries with Firefox UA when primary gets 403', () async {
    final seenUserAgents = <String>[];
    final mockClient = MockClient((request) async {
      final ua = request.headers['User-Agent'] ?? '';
      seenUserAgents.add(ua);
      if (ua.contains('Chrome')) {
        return http.Response('Forbidden', 403, request: request);
      }
      return http.Response.bytes(
        utf8.encode('<title>Allowed For Firefox</title>'),
        200,
        request: request,
      );
    });

    final meta = await ClientLinkMetaFetcher.fetch(
      'https://protected.example.com/',
      client: mockClient,
    );

    expect(seenUserAgents.length, 2);
    expect(seenUserAgents[0], contains('Chrome/136.0.0.0'));
    expect(seenUserAgents[1], contains('Firefox/138.0'));
    expect(meta.title, 'Allowed For Firefox');
  });
}
