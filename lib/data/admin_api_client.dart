import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'admin_http_client.dart';
import 'models.dart';

class AdminApiClient {
  String baseUrl = 'http://localhost:8080';
  String? token;
  VoidCallback? onSessionExpired;
  VoidCallback? onStepUpExpired;
  Future<bool> Function(String requestBaseUrl)? onSessionRecovery;
  bool _sessionExpiredNotified = false;
  Future<bool>? _sessionRecoveryInFlight;
  int _sessionContextGeneration = 0;

  void invalidateSessionContext() {
    _sessionContextGeneration++;
  }

  Future<void> install({
    required String username,
    required String email,
    required String password,
    required String siteTitle,
    required String siteSubtitle,
    required String siteDescription,
    required List<String> siteKeywords,
    required String siteAuthor,
    required String siteUrl,
  }) async {
    await _post(
      '/api/admin/install',
      auth: false,
      authFailureAsSessionExpired: false,
      body: {
        'username': username,
        'email': email,
        'password': password,
        'siteTitle': siteTitle,
        'siteSubtitle': siteSubtitle,
        'siteDescription': siteDescription,
        'siteKeywords': siteKeywords,
        'siteAuthor': siteAuthor,
        'siteUrl': siteUrl,
      },
    );
  }

  String normalizeBaseUrl(String rawBaseUrl) {
    String normalizedBaseUrl = rawBaseUrl.trim();
    while (normalizedBaseUrl.endsWith('/')) {
      normalizedBaseUrl = normalizedBaseUrl.substring(
        0,
        normalizedBaseUrl.length - 1,
      );
    }

    final parsedUri = Uri.tryParse(normalizedBaseUrl);
    if (parsedUri == null || !parsedUri.hasScheme || parsedUri.host.isEmpty) {
      return normalizedBaseUrl;
    }

    String normalizedPath = parsedUri.path;
    if (normalizedPath == '/admin' ||
        normalizedPath.startsWith('/admin/') ||
        normalizedPath.startsWith('/api/admin/')) {
      final originUri = Uri(
        scheme: parsedUri.scheme,
        host: parsedUri.host,
        port: parsedUri.hasPort ? parsedUri.port : null,
      );
      return originUri.toString();
    }

    if (parsedUri.fragment.isNotEmpty) {
      final originUri = Uri(
        scheme: parsedUri.scheme,
        host: parsedUri.host,
        port: parsedUri.hasPort ? parsedUri.port : null,
        path: normalizedPath,
      );
      return originUri.toString();
    }
    return normalizedBaseUrl;
  }

  Future<String> login({
    required String account,
    required String password,
    bool applyToken = true,
  }) async {
    baseUrl = normalizeBaseUrl(baseUrl);
    _sessionExpiredNotified = false;
    final res = await _post(
      '/api/admin/auth/login',
      body: {'account': account, 'password': password},
      auth: false,
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    final t = map['token'] as String?;
    if (t == null || t.isEmpty) {
      throw Exception('Missing token in login response');
    }
    if (applyToken) token = t;
    return t;
  }

  Future<AdminUser> me() async {
    final res = await _get('/api/admin/auth/me');
    final map = _map(jsonDecode(res.body));
    final user = _map(map['user']);
    return AdminUser(
      id: (user['id'] as num?)?.toInt() ?? 0,
      username: user['username']?.toString() ?? '-',
      email: user['email']?.toString() ?? '-',
      roleName: user['roleName']?.toString() ?? '',
    );
  }

  Future<Map<String, dynamic>> overview() async {
    final res = await _get('/api/admin/base/overview');
    final map = _map(jsonDecode(res.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> grafanaEmbedUrl() async {
    final res = await _get('/api/admin/system/observability/grafana-embed-url');
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> kibanaUrl() async {
    final res = await _get('/api/admin/system/observability/kibana-url');
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Failed to load Kibana url (${res.statusCode})');
    }
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> aiTopicAutomation() async {
    final res = await _get('/api/admin/ai/topics/automation');
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> updateAiTopicAutomation(
    Map<String, dynamic> body, {
    String? stepUpToken,
  }) async {
    final res = await _put(
      '/api/admin/ai/topics/automation',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> createAiTopicSeed(
    Map<String, dynamic> body, {
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/ai/topics/seeds',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> updateAiTopicSeed(
    int id,
    Map<String, dynamic> body, {
    String? stepUpToken,
  }) async {
    final res = await _put(
      '/api/admin/ai/topics/seeds/$id',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<void> deleteAiTopicSeed(int id, {String? stepUpToken}) => _delete(
    '/api/admin/ai/topics/seeds/$id',
    stepUpToken: stepUpToken,
    idempotencyKey: _newIdempotencyKey(),
  );

  Future<Map<String, dynamic>> startAiTopicRun({
    String? stepUpToken,
    String? idempotencyKey,
    int? providerId,
    int? maxTopics,
    List<Map<String, dynamic>> seeds = const [],
    String language = 'zh-CN',
  }) async {
    final body = <String, dynamic>{};
    if (providerId != null) body['providerId'] = providerId;
    if (maxTopics != null) body['maxTopics'] = maxTopics;
    if (seeds.isNotEmpty) body['seeds'] = seeds;
    if (language.isNotEmpty) body['language'] = language;
    final res = await _post(
      '/api/admin/ai/topics/runs',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: idempotencyKey ?? _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> aiTopicRuns({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/ai/topics/runs',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> aiTopicRun(int id) async {
    final res = await _get('/api/admin/ai/topics/runs/$id');
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> aiTopics({
    String? status,
    int page = 1,
    int pageSize = 20,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (status != null && status.isNotEmpty) query['status'] = status;
    final res = await _get('/api/admin/ai/topics', query: query);
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> aiTopic(int id) async {
    final res = await _get('/api/admin/ai/topics/$id');
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> reviewAiTopic(
    int id,
    String decision, {
    String? note,
    String? stepUpToken,
  }) async {
    final body = <String, dynamic>{'decision': decision};
    if (note != null && note.trim().isNotEmpty) body['note'] = note.trim();
    final res = await _post(
      '/api/admin/ai/topics/$id/review',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> startAiTopicDraft(
    int topicId, {
    int? providerId,
    String language = 'zh-CN',
    String instructions = '',
    String? repostPolicyCode,
    bool enableTools = true,
    String? stepUpToken,
  }) async {
    final body = <String, dynamic>{
      'language': language,
      'enableTools': enableTools,
    };
    if (providerId != null) body['providerId'] = providerId;
    if (instructions.isNotEmpty) body['instructions'] = instructions;
    if (repostPolicyCode != null && repostPolicyCode.isNotEmpty) {
      body['repostPolicyCode'] = repostPolicyCode;
    }
    final res = await _post(
      '/api/admin/ai/topics/$topicId/draft',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> startOneShotAiTopicDraft({
    required String prompt,
    int? providerId,
    String language = 'zh-CN',
    String instructions = '',
    String? repostPolicyCode,
    bool enableTools = true,
    String? stepUpToken,
  }) async {
    final body = <String, dynamic>{
      'prompt': prompt,
      'language': language,
      'enableTools': enableTools,
    };
    if (providerId != null) body['providerId'] = providerId;
    if (instructions.isNotEmpty) body['instructions'] = instructions;
    if (repostPolicyCode != null && repostPolicyCode.isNotEmpty) {
      body['repostPolicyCode'] = repostPolicyCode;
    }
    final res = await _post(
      '/api/admin/ai/topics/one-shot/draft',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> regenerateAiTopicDraft(
    int topicId, {
    int? providerId,
    String? language,
    String? instructions,
    String? repostPolicyCode,
    bool enableTools = true,
    String? stepUpToken,
  }) async {
    final body = <String, dynamic>{'enableTools': enableTools};
    if (providerId != null) body['providerId'] = providerId;
    if (language != null && language.isNotEmpty) body['language'] = language;
    if (instructions != null && instructions.isNotEmpty) {
      body['instructions'] = instructions;
    }
    if (repostPolicyCode != null && repostPolicyCode.isNotEmpty) {
      body['repostPolicyCode'] = repostPolicyCode;
    }
    final res = await _post(
      '/api/admin/ai/topics/$topicId/draft/regenerate',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<Map<String, dynamic>> aiTopicDraftJob(int id) async {
    final res = await _get('/api/admin/ai/topics/draft-jobs/$id');
    return _map(_map(jsonDecode(res.body))['data']);
  }

  Future<List<AiProviderConfig>> listAiProviders() async {
    final res = await _get('/api/admin/ai/providers');
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => AiProviderConfig.fromMap(_map(e))).toList();
  }

  Future<AiProviderConfig> createAiProvider(
    AiProviderConfigUpdateRequest request,
  ) async {
    final res = await _post('/api/admin/ai/providers', body: request.toJson());
    return AiProviderConfig.fromMap(_map(jsonDecode(res.body)));
  }

  Future<AiProviderConfig> updateAiProvider(
    int id,
    AiProviderConfigUpdateRequest request,
  ) async {
    final res = await _put(
      '/api/admin/ai/providers/$id',
      body: request.toJson(),
    );
    return AiProviderConfig.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteAiProvider(int id) async {
    await _delete('/api/admin/ai/providers/$id');
  }

  Future<List<String>> fetchAiModels(
    AiProviderConfigUpdateRequest request,
  ) async {
    final res = await _post(
      '/api/admin/ai/providers/fetch-models',
      body: request.toJson(),
    );
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => e.toString()).toList();
  }

  Future<AiUsageSummary> getAiUsageSummary({int days = 30}) async {
    final res = await _get('/api/admin/ai/providers/usage?days=$days');
    return AiUsageSummary.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Stream<String> testAiStream(
    int id, {
    required String prompt,
    String? systemPrompt,
    bool stream = true,
    bool? enableDeepThinking,
    String? reasoningEffort,
  }) async* {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/ai/test/$id');
    final client = http.Client();
    try {
      final response = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('POST', uri);
          final headers = _headers(true);
          headers['Accept'] = 'text/event-stream';
          request.headers.addAll(headers);
          final payload = <String, dynamic>{
            'prompt': prompt,
            'systemPrompt': systemPrompt,
            'stream': stream,
          };
          if (enableDeepThinking != null) {
            payload['enableDeepThinking'] = enableDeepThinking;
          }
          if (reasoningEffort != null && reasoningEffort.trim().isNotEmpty) {
            payload['reasoningEffort'] = reasoningEffort.trim();
          }
          request.body = jsonEncode(payload);
          return client.send(request);
        },
      );
      if (response.statusCode >= 400) {
        final body = (await response.stream.bytesToString()).trim();
        String detail = body;
        if (body.isNotEmpty) {
          try {
            final decoded = jsonDecode(body);
            if (decoded is Map<String, dynamic>) {
              final msg =
                  decoded['message'] ?? decoded['error'] ?? decoded['detail'];
              if (msg != null && msg.toString().trim().isNotEmpty) {
                detail = msg.toString().trim();
              }
            }
          } catch (_) {}
        }
        if (detail.isEmpty) {
          final reason = response.reasonPhrase?.trim() ?? '';
          detail = reason.isNotEmpty ? reason : '服务端未返回具体错误详情';
        }
        throw Exception('测试失败 (HTTP ${response.statusCode}): $detail');
      }
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;

        if (trimmed.startsWith('data:')) {
          yield trimmed.substring(5).trim();
        } else {
          yield trimmed;
        }
      }
    } finally {
      client.close();
    }
  }

  Stream<Map<String, dynamic>> importStream() async* {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/import/stream');

    final client = http.Client();
    try {
      final response = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('GET', uri);
          request.headers.addAll(_headers(true, json: false));
          request.headers['Accept'] = 'text/event-stream';
          return client.send(request);
        },
      );
      if (response.statusCode >= 400) {
        final body = await response.stream.bytesToString();
        throw Exception('连接导入流失败: $body');
      }
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;

        if (trimmed.startsWith('data:')) {
          final data = trimmed.substring(5).trim();
          try {
            yield jsonDecode(data) as Map<String, dynamic>;
          } catch (_) {}
        }
      }
    } finally {
      client.close();
    }
  }

  Future<PostListResult> listPosts({
    required int page,
    required int pageSize,
    String? keyword,
    String sortBy = 'id',
    int? status,
    int? categoryId,
  }) async {
    final query = {
      'page': '$page',
      'pageSize': '$pageSize',
      'sortBy': sortBy,
      if ((keyword?.isNotEmpty ?? false)) 'keyword': keyword!,
      if (status != null) 'status': '$status',
      if (categoryId != null) 'categoryId': '$categoryId',
    };
    final res = await _get('/api/admin/posts', query: query);
    final map = _map(jsonDecode(res.body));
    final list = (map['items'] as List<dynamic>? ?? [])
        .map((e) => PostItem.fromMap(_map(e)))
        .toList();
    return PostListResult(
      items: list,
      total: (map['total'] as num?)?.toInt() ?? 0,
      page: (map['page'] as num?)?.toInt() ?? 1,
      pageSize: (map['pageSize'] as num?)?.toInt() ?? pageSize,
    );
  }

  Future<PostDetail> postDetail(int id) async {
    final res = await _get('/api/admin/posts/$id');
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PostDetail> createPost(PostEditRequest req) async {
    final res = await _post('/api/admin/posts', body: req.toCreateBody());
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PostDetail> updatePost(int id, PostEditRequest req) async {
    final res = await _put('/api/admin/posts/$id', body: req.toUpdateBody());
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PostItem> quickEditPost(int id, PostQuickEditRequest req) async {
    final res = await _patch(
      '/api/admin/posts/$id/quick-edit',
      body: req.toJson(),
    );
    return PostItem.fromMap(_map(jsonDecode(res.body)));
  }

  Stream<Map<String, dynamic>> postEvents(int postId) async* {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/posts/$postId/events');

    final client = http.Client();
    try {
      final response = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('GET', uri);
          request.headers.addAll(_headers(true, json: false));
          request.headers['Accept'] = 'text/event-stream';
          return client.send(request);
        },
      );
      if (response.statusCode >= 400) {
        return;
      }
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;

        if (trimmed.startsWith('data:')) {
          final data = trimmed.substring(5).trim();
          try {
            final decoded = jsonDecode(data);
            if (decoded is Map<String, dynamic>) {
              yield decoded;
            }
          } catch (_) {}
        }
      }
    } catch (_) {
      // Stream ended or connection lost
    } finally {
      client.close();
    }
  }

  /// Generates a URL-safe slug from a title on the server, so non-Latin
  /// titles are transliterated (CJK -> pinyin) with the same rules the API
  /// applies when a post is saved without an explicit slug.
  Future<String> previewPostSlug(String title) async {
    final res = await _get(
      '/api/admin/posts/slug-preview',
      query: {'title': title},
    );
    final data = _map(jsonDecode(res.body));
    return data['slug']?.toString() ?? '';
  }

  Future<PostPreviewLink> createPostPreviewLink({
    int? postId,
    required String slug,
    required Map<String, String> title,
    required Map<String, String> summary,
    required Map<String, String> aiSummary,
    required Map<String, String> contentMarkdown,
    required int visibility,
    String? seoTitle,
    String? seoDescription,
    String? seoKeywords,
    required int renderType,
    required int aiSummaryStatus,
    int? pointsPrice,
    int? categoryId,
    List<int> categoryIds = const [],
    List<int> tagIds = const [],
    List<String> contentDeclarations = const [],
    String? repostPolicyCode,
    int articleMode = 0,
    Map<String, dynamic>? tutorialMeta,
    Map<String, dynamic>? resourceMeta,
    Map<String, dynamic>? coverMeta,
    String? authorName,
    int? userId,
    String? language,
    int ttlMinutes = 60,
  }) async {
    final res = await _post(
      '/api/admin/posts/preview-links',
      body: {
        'postId': ?postId,
        'slug': slug,
        'title': title,
        'summary': summary,
        'aiSummary': aiSummary,
        'contentMarkdown': contentMarkdown,
        'visibility': visibility,
        if (seoTitle != null && seoTitle.isNotEmpty) 'seoTitle': seoTitle,
        if (seoDescription != null && seoDescription.isNotEmpty)
          'seoDescription': seoDescription,
        if (seoKeywords != null && seoKeywords.isNotEmpty)
          'seoKeywords': seoKeywords,
        'renderType': renderType,
        'aiSummaryStatus': aiSummaryStatus,
        'pointsPrice': ?pointsPrice,
        'categoryId': ?categoryId,
        'categoryIds': categoryIds,
        'tagIds': tagIds,
        'contentDeclarations': contentDeclarations,
        if (repostPolicyCode != null && repostPolicyCode.isNotEmpty)
          'repostPolicyCode': repostPolicyCode,
        'articleMode': articleMode,
        'tutorialMeta': ?tutorialMeta,
        'resourceMeta': ?resourceMeta,
        'coverMeta': ?coverMeta,
        if (authorName != null && authorName.isNotEmpty)
          'authorName': authorName,
        'userId': ?userId,
        if (language != null && language.isNotEmpty) 'language': language,
        'ttlMinutes': ttlMinutes,
      },
    );
    final data = _map(jsonDecode(res.body));
    final previewPath = data['previewPath']?.toString() ?? '';
    final serverPreviewUrl = data['previewUrl']?.toString() ?? '';
    final resolvedUrl = _resolvePreviewOpenUrl(previewPath, serverPreviewUrl);
    return PostPreviewLink(
      token: data['token']?.toString() ?? '',
      previewPath: previewPath,
      previewUrl: resolvedUrl,
      expiresAt: DateTime.tryParse(data['expiresAt']?.toString() ?? ''),
    );
  }

  String _resolvePreviewOpenUrl(String previewPath, String serverPreviewUrl) {
    final baseUri = Uri.tryParse(baseUrl);
    final isLocalBase =
        baseUri != null &&
        (baseUri.host == 'localhost' ||
            baseUri.host == '127.0.0.1' ||
            baseUri.host == '::1');
    if (previewPath.isNotEmpty && (isLocalBase || serverPreviewUrl.isEmpty)) {
      return normalizeUrl(previewPath);
    }
    if (serverPreviewUrl.isNotEmpty) {
      return serverPreviewUrl;
    }
    return normalizeUrl(previewPath);
  }

  Future<List<RepostPolicyItem>> listRepostPolicies() async {
    final res = await _get('/api/admin/repost/policies');
    final list = jsonDecode(res.body) as List<dynamic>? ?? [];
    return list.map((e) => RepostPolicyItem.fromMap(_map(e))).toList();
  }

  Future<Map<String, dynamic>> repostStats() async {
    final res = await _get('/api/admin/repost/stats');
    return _map(jsonDecode(res.body));
  }

  Future<PageResult<Map<String, dynamic>>> listRepostLicenses({
    int page = 1,
    int pageSize = 20,
    int? status,
    String? keyword,
  }) async {
    final res = await _get(
      '/api/admin/repost/licenses',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null) 'status': '$status',
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      },
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostTokens({
    int page = 1,
    int pageSize = 20,
    int? status,
    String? tokenType,
    String? keyword,
  }) async {
    final res = await _get(
      '/api/admin/repost/tokens',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null) 'status': '$status',
        if (tokenType != null && tokenType.isNotEmpty) 'tokenType': tokenType,
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      },
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostReferrals({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/repost/referrals',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostUsers({
    int page = 1,
    int pageSize = 20,
    String? keyword,
    bool? banned,
  }) async {
    final res = await _get(
      '/api/admin/repost/users',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
        if (banned != null) 'banned': '$banned',
      },
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<Map<String, dynamic>> banRepostUser(
    int id, {
    String? reason,
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/repost/users/$id/ban',
      body: {if (reason != null && reason.isNotEmpty) 'reason': reason},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> unbanRepostUser(int id) async {
    final res = await _post(
      '/api/admin/repost/users/$id/unban',
      body: const {},
    );
    return _map(jsonDecode(res.body));
  }

  Future<PageResult<Map<String, dynamic>>> listRepostClickEvents({
    int page = 1,
    int pageSize = 20,
    String? refererCategory,
  }) async {
    final res = await _get(
      '/api/admin/repost/click-events',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (refererCategory != null && refererCategory.isNotEmpty)
          'refererCategory': refererCategory,
      },
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listSuspiciousReposts({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/repost/suspicious',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostAffiliateLinks({
    int page = 1,
    int pageSize = 20,
    int? status,
  }) async {
    final res = await _get(
      '/api/admin/repost/affiliate-links',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null) 'status': '$status',
      },
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostBlockedDomains({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/repost/blocked-domains',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<PageResult<Map<String, dynamic>>> listRepostRiskDevices({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/repost/risk-devices',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(res.body)),
      (item) => item,
    );
  }

  Future<void> revokeRepostLicense(int id, {String? stepUpToken}) async {
    await _post(
      '/api/admin/repost/licenses/$id/revoke',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<void> revokeRepostToken(int id, {String? stepUpToken}) async {
    await _post(
      '/api/admin/repost/tokens/$id/revoke',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<Map<String, dynamic>> checkRepostLicenseCompliance(int id) async {
    final res = await _post(
      '/api/admin/repost/licenses/$id/check',
      body: const {},
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> createRepostAffiliateLink({
    required String name,
    required String targetUrl,
    String? note,
  }) async {
    final res = await _post(
      '/api/admin/repost/affiliate-links',
      body: {
        'name': name,
        'targetUrl': targetUrl,
        if (note != null && note.isNotEmpty) 'note': note,
      },
    );
    return _map(jsonDecode(res.body));
  }

  Future<void> updateRepostAffiliateLinkStatus(int id, int status) async {
    await _post(
      '/api/admin/repost/affiliate-links/$id/status',
      body: {'status': status},
    );
  }

  Future<void> createRepostBlockedDomain({
    required String domain,
    String? reason,
  }) async {
    await _post(
      '/api/admin/repost/blocked-domains',
      body: {
        'domain': domain,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<void> unblockRepostDomain(int id) async {
    await _post(
      '/api/admin/repost/blocked-domains/$id/unblock',
      body: const {},
    );
  }

  Future<void> createRepostRiskDevice({
    required String deviceRiskId,
    String? reason,
  }) async {
    await _post(
      '/api/admin/repost/risk-devices',
      body: {
        'deviceRiskId': deviceRiskId,
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
  }

  Future<void> unblockRepostRiskDevice(int id) async {
    await _post('/api/admin/repost/risk-devices/$id/unblock', body: const {});
  }

  Future<PostTranslationResult> translatePost(
    int postId, {
    required String sourceLanguage,
    required String targetLanguage,
    required String title,
    required String summary,
    required String contentMarkdown,
  }) async {
    final res = await _post(
      '/api/admin/posts/$postId/translation',
      body: {
        'sourceLanguage': sourceLanguage,
        'targetLanguage': targetLanguage,
        'title': title,
        'summary': summary,
        'contentMarkdown': contentMarkdown,
      },
    );
    return PostTranslationResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PostTranslationResult> translatePostStream(
    int postId, {
    required String sourceLanguage,
    required String targetLanguage,
    required String title,
    required String summary,
    required String contentMarkdown,
    void Function(String message, int completedChunks, int totalChunks)?
    onProgress,
  }) async {
    final requestBaseUrl = normalizeBaseUrl(baseUrl);
    final uri = Uri.parse(
      '$requestBaseUrl/api/admin/posts/$postId/translation/stream',
    );
    final client = http.Client();
    try {
      final response = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('POST', uri);
          final headers = _headers(true);
          headers['Accept'] = 'text/event-stream';
          request.headers.addAll(headers);
          request.body = jsonEncode({
            'sourceLanguage': sourceLanguage,
            'targetLanguage': targetLanguage,
            'title': title,
            'summary': summary,
            'contentMarkdown': contentMarkdown,
          });
          return client.send(request);
        },
      );
      if (response.statusCode == 404 || response.statusCode == 405) {
        return await translatePost(
          postId,
          sourceLanguage: sourceLanguage,
          targetLanguage: targetLanguage,
          title: title,
          summary: summary,
          contentMarkdown: contentMarkdown,
        );
      }
      if (response.statusCode >= 400) {
        final body = await response.stream.bytesToString();
        throw Exception('AI 翻译失败: $body');
      }
      PostTranslationResult? finalResult;
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;
        String data = trimmed;
        if (trimmed.startsWith('data:')) {
          data = trimmed.substring(5).trim();
        }
        if (data.isEmpty || data == '[DONE]') continue;
        final decoded = jsonDecode(data);
        if (decoded is! Map<String, dynamic>) continue;
        final type = decoded['type'];
        if (type == 'error') {
          throw Exception(decoded['content'] ?? 'AI 翻译失败');
        }
        if (type == 'progress') {
          final message = decoded['message']?.toString() ?? '';
          final completed = (decoded['completedChunks'] as num?)?.toInt() ?? 0;
          final total = (decoded['totalChunks'] as num?)?.toInt() ?? 0;
          onProgress?.call(message, completed, total);
        } else if (type == 'result') {
          finalResult = PostTranslationResult.fromMap(_map(decoded['data']));
        }
      }
      if (finalResult == null) {
        throw Exception('AI 翻译流未返回结果');
      }
      return finalResult;
    } finally {
      client.close();
    }
  }

  Future<PostDetail> savePostTranslation(
    int postId, {
    required String targetLanguage,
    required String title,
    String? summary,
    required String contentMarkdown,
  }) async {
    final res = await _put(
      '/api/admin/posts/$postId/translation',
      body: {
        'targetLanguage': targetLanguage,
        'title': title,
        'summary': summary ?? '',
        'contentMarkdown': contentMarkdown,
      },
    );
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TranslationPageResult> listTranslations({
    required int page,
    required int pageSize,
    String targetLanguage = 'en-US',
    String? translationStatus,
    String? keyword,
    int? status,
  }) async {
    final query = {
      'page': '$page',
      'pageSize': '$pageSize',
      'targetLanguage': targetLanguage,
      if (translationStatus != null && translationStatus.isNotEmpty)
        'translationStatus': translationStatus,
      if (keyword != null && keyword.trim().isNotEmpty)
        'keyword': keyword.trim(),
      if (status != null) 'status': '$status',
    };
    final res = await _get('/api/admin/translations', query: query);
    return TranslationPageResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TranslationBatchStatus> submitTranslationTasks(
    List<int> postIds, {
    String targetLanguage = 'en-US',
    String? sourceLanguage,
    bool overwrite = false,
  }) async {
    final res = await _post(
      '/api/admin/translations/tasks',
      body: {
        'postIds': postIds,
        'targetLanguage': targetLanguage,
        if (sourceLanguage != null && sourceLanguage.isNotEmpty)
          'sourceLanguage': sourceLanguage,
        'overwrite': overwrite,
      },
    );
    return TranslationBatchStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TranslationBatchStatus> translationTaskBatch(String batchId) async {
    final res = await _get(
      '/api/admin/translations/tasks',
      query: {'batchId': batchId},
    );
    return TranslationBatchStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<AutoTranslationStatus> getAutoTranslationStatus() async {
    final res = await _get('/api/admin/translations/auto');
    return AutoTranslationStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<AutoTranslationStatus> setAutoTranslation({
    required bool enabled,
    String? targetLanguage,
  }) async {
    final res = await _post(
      '/api/admin/translations/auto',
      body: {
        'enabled': enabled,
        if (targetLanguage != null && targetLanguage.isNotEmpty)
          'targetLanguage': targetLanguage,
      },
    );
    return AutoTranslationStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TranslatePostOutcome> translatePostToTarget(
    int postId, {
    String targetLanguage = 'en-US',
    String? sourceLanguage,
    bool overwrite = false,
  }) async {
    final res = await _post(
      '/api/admin/translations/$postId/translate',
      body: {
        'targetLanguage': targetLanguage,
        if (sourceLanguage != null && sourceLanguage.isNotEmpty)
          'sourceLanguage': sourceLanguage,
        'overwrite': overwrite,
      },
    );
    return TranslatePostOutcome.fromMap(_map(jsonDecode(res.body)));
  }

  Future<BatchTranslateOutcome> batchTranslatePosts(
    List<int> postIds, {
    String targetLanguage = 'en-US',
    String? sourceLanguage,
    bool overwrite = false,
  }) async {
    final res = await _post(
      '/api/admin/translations/batch-translate',
      body: {
        'postIds': postIds,
        'targetLanguage': targetLanguage,
        if (sourceLanguage != null && sourceLanguage.isNotEmpty)
          'sourceLanguage': sourceLanguage,
        'overwrite': overwrite,
      },
    );
    return BatchTranslateOutcome.fromMap(_map(jsonDecode(res.body)));
  }

  Future<Map<String, dynamic>> discoverTopicsWithAi({
    int? providerId,
    int maxTopics = 10,
    String language = 'zh-CN',
    List<Map<String, dynamic>> seeds = const [],
  }) async {
    final res = await _post(
      '/api/admin/ai/topics/discover',
      body: {
        'providerId': ?providerId,
        'maxTopics': maxTopics,
        'language': language,
        'seeds': seeds,
      },
    );
    return _map(jsonDecode(res.body));
  }

  Stream<String> completeAiStream({
    int? providerId,
    required String prompt,
    String? systemPrompt,
  }) async* {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/ai/complete/stream');
    final client = http.Client();
    try {
      final response = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('POST', uri);
          final headers = _headers(true);
          headers['Accept'] = 'text/event-stream';
          request.headers.addAll(headers);
          request.body = jsonEncode({
            'providerId': ?providerId,
            'prompt': prompt,
            if (systemPrompt != null && systemPrompt.isNotEmpty)
              'systemPrompt': systemPrompt,
          });
          return client.send(request);
        },
      );
      if (response.statusCode >= 400) {
        final body = await response.stream.bytesToString();
        throw Exception('AI 写作失败: $body');
      }
      await for (final line
          in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith(':')) continue;

        String data = trimmed;
        if (trimmed.startsWith('data:')) {
          data = trimmed.substring(5).trim();
        }
        if (data.isEmpty || data == '[DONE]') continue;
        try {
          final decoded = jsonDecode(data);
          if (decoded is Map<String, dynamic>) {
            final type = decoded['type'];
            if (type == 'error') {
              throw Exception(decoded['content'] ?? 'AI 写作失败');
            }
            if (type == 'content' || type == 'text') {
              final content = decoded['content'] ?? decoded['text'] ?? '';
              if (content.isNotEmpty) {
                yield content.toString();
              }
              continue;
            }
            // Ignore other events such as 'start', 'ping', 'reasoning'
            continue;
          }
        } catch (e) {
          if (e is Exception && e.toString().contains('AI 写作失败')) {
            rethrow;
          }
          yield data;
        }
      }
    } finally {
      client.close();
    }
  }

  Future<AiCompletionResult> completeAi({
    int? providerId,
    required String prompt,
    String? systemPrompt,
  }) async {
    final buffer = StringBuffer();
    try {
      await for (final chunk in completeAiStream(
        providerId: providerId,
        prompt: prompt,
        systemPrompt: systemPrompt,
      )) {
        buffer.write(chunk);
      }
      final text = buffer.toString();
      if (text.isNotEmpty) {
        return AiCompletionResult(text: text, provider: 'AI', modelId: '');
      }
    } catch (_) {
      if (buffer.isNotEmpty) rethrow;
    }
    final res = await _post(
      '/api/admin/ai/complete',
      body: {
        'providerId': ?providerId,
        'prompt': prompt,
        if (systemPrompt != null && systemPrompt.isNotEmpty)
          'systemPrompt': systemPrompt,
      },
    );
    return AiCompletionResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> publishPost(int id, {bool sendArticleUpdate = false}) async =>
      _post(
        '/api/admin/posts/$id/publish',
        body: {'sendArticleUpdate': sendArticleUpdate},
        idempotencyKey: _newIdempotencyKey(),
      );

  Future<void> publishLatestDraftPost(
    int id, {
    bool sendArticleUpdate = false,
    int? channelGroupId,
    int? channelId,
  }) async => _post(
    '/api/admin/posts/$id/publish',
    body: {
      'sendArticleUpdate': sendArticleUpdate,
      'channelGroupId': channelGroupId,
      'channelId': channelId,
    },
    idempotencyKey: _newIdempotencyKey(),
  );

  Future<void> publishPostRevision(
    int postId,
    int revisionNumber, {
    bool sendArticleUpdate = false,
    int? channelGroupId,
    int? channelId,
  }) async => _post(
    '/api/admin/posts/$postId/revisions/$revisionNumber/publish',
    body: {
      'sendArticleUpdate': sendArticleUpdate,
      'channelGroupId': channelGroupId,
      'channelId': channelId,
    },
    idempotencyKey: _newIdempotencyKey(),
  );

  Future<String> issueAdminStepUp(String password) async {
    final res = await _post(
      '/api/admin/auth/step-up',
      body: {'password': password},
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    final stepUpToken = map['token']?.toString() ?? '';
    if (stepUpToken.isEmpty) {
      throw Exception('未取得高风险操作凭证');
    }
    return stepUpToken;
  }

  Future<Map<String, dynamic>> getMofhCallbackInfo() async {
    final res = await _get('/api/admin/mofh/callback-info');
    final map = _map(jsonDecode(res.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> testMofhConnection({String? domain}) async {
    final res = await _post(
      '/api/admin/mofh/test-connection',
      body: {
        if (domain != null && domain.trim().isNotEmpty) 'domain': domain.trim(),
      },
    );
    return _map(jsonDecode(res.body));
  }

  Future<List<Map<String, dynamic>>> listEmailChannels() async {
    final res = await _get('/api/admin/email-channels');
    final values = jsonDecode(res.body) as List<dynamic>;
    return values.map((value) => _map(value)).toList();
  }

  Future<void> createEmailChannel(Map<String, dynamic> values) async {
    await _post('/api/admin/email-channels', body: values);
  }

  Future<void> updateEmailChannel(int id, Map<String, dynamic> values) async {
    await _put('/api/admin/email-channels/$id', body: values);
  }

  Future<List<Map<String, dynamic>>> listEmailGroups() async {
    final res = await _get('/api/admin/email-routing/groups');
    return (jsonDecode(res.body) as List<dynamic>)
        .map((value) => _map(value))
        .toList();
  }

  Future<void> createEmailGroup(Map<String, dynamic> values) async {
    await _post('/api/admin/email-routing/groups', body: values);
  }

  Future<void> replaceEmailGroupMembers(
    int groupId,
    List<Map<String, dynamic>> members,
  ) async {
    await _put(
      '/api/admin/email-routing/groups/$groupId/members',
      body: {'members': members},
    );
  }

  Future<List<Map<String, dynamic>>> listEmailRoutes() async {
    final res = await _get('/api/admin/email-routing/routes');
    return (jsonDecode(res.body) as List<dynamic>)
        .map((value) => _map(value))
        .toList();
  }

  Future<void> updateEmailRoute(
    String scenario,
    Map<String, dynamic> values,
  ) async {
    await _put('/api/admin/email-routing/routes/$scenario', body: values);
  }

  Future<List<Map<String, dynamic>>> listEmailTemplates() async {
    final res = await _get('/api/admin/email-templates');
    return (jsonDecode(res.body) as List<dynamic>)
        .map((value) => _map(value))
        .toList();
  }

  Future<List<Map<String, dynamic>>> listSystemEmailTemplates() async {
    final res = await _get('/api/admin/email-templates/system');
    return (jsonDecode(res.body) as List<dynamic>)
        .map((value) => _map(value))
        .toList();
  }

  Future<Map<String, dynamic>> previewSystemEmailTemplate(
    String templateKey,
  ) async {
    final res = await _get(
      '/api/admin/email-templates/system/${Uri.encodeComponent(templateKey)}/preview',
    );
    return _map(jsonDecode(res.body));
  }

  Future<void> createEmailTemplate(Map<String, dynamic> values) async {
    await _post('/api/admin/email-templates', body: values);
  }

  Future<void> updateEmailTemplate(int id, Map<String, dynamic> values) async {
    await _put('/api/admin/email-templates/$id', body: values);
  }

  Future<void> deleteEmailTemplate(int id) async {
    await _delete('/api/admin/email-templates/$id');
  }

  Future<String> previewEmailTemplate(int id) async {
    final res = await _get('/api/admin/email-templates/$id/preview');
    return res.body;
  }

  Future<void> testEmailTemplate(int id, String recipientAddress) async {
    await _post(
      '/api/admin/email-templates/$id/test',
      body: {'recipientAddress': recipientAddress},
    );
  }

  Future<List<Map<String, dynamic>>> listEmailCampaigns() async {
    final res = await _get('/api/admin/email-campaigns');
    return (jsonDecode(res.body) as List<dynamic>)
        .map((value) => _map(value))
        .toList();
  }

  Future<void> createEmailCampaign(
    Map<String, dynamic> values, {
    required String stepUpToken,
  }) async {
    await _post(
      '/api/admin/email-campaigns',
      body: values,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<PaginatedEmailDeliveryResult> listEmailDeliveries({
    int page = 1,
    String? status,
  }) async {
    final query = <String, String>{
      'page': '$page',
      if (status != null && status.isNotEmpty) 'status': status,
    };
    final res = await _get('/api/admin/email-deliveries', query: query);
    return PaginatedEmailDeliveryResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> retryEmailDelivery(int deliveryId) async {
    await _post(
      '/api/admin/email-deliveries/$deliveryId/retry',
      body: const {},
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<int> failPendingEmailDeliveries({required String stepUpToken}) async {
    final res = await _post(
      '/api/admin/email-deliveries/fail-pending',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    final map = _map(jsonDecode(res.body));
    return (map['failedCount'] as num?)?.toInt() ?? 0;
  }

  Future<void> testEmailChannel(
    int channelId,
    String recipientAddress, {
    String? stepUpToken,
  }) async {
    await _post(
      '/api/admin/email-channels/$channelId/test',
      body: {'recipientAddress': recipientAddress},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<void> deletePost(int id) async => _delete('/api/admin/posts/$id');

  Future<void> triggerAiSummary(int id) async =>
      _post('/api/admin/posts/$id/ai-summary/trigger', body: const {});

  Future<List<PostRevisionItem>> listPostRevisions(int postId) async {
    final res = await _get('/api/admin/posts/$postId/revisions');
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => PostRevisionItem.fromMap(_map(e))).toList();
  }

  Future<PostDetail> getPostRevision(int postId, int revisionNumber) async {
    final res = await _get(
      '/api/admin/posts/$postId/revisions/$revisionNumber',
    );
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PostDetail> activatePostRevision(
    int postId,
    int revisionNumber,
  ) async {
    final res = await _post(
      '/api/admin/posts/$postId/revisions/$revisionNumber/activate',
      body: const {},
    );
    return PostDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<MediaListResult> listMedia({
    int page = 1,
    int pageSize = 20,
    bool unreferenced = false,
    bool failedOnly = false,
    int? mediaType,
  }) async {
    final res = await _get(
      '/api/admin/media',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        'unreferenced': unreferenced ? 'true' : 'false',
        'failedOnly': failedOnly ? 'true' : 'false',
        if (mediaType != null) 'mediaType': '$mediaType',
      },
    );
    final map = _normalizeMediaListMap(_map(jsonDecode(res.body)));
    return MediaListResult.fromMap(map);
  }

  Future<MediaItem> findMedia(String url) async {
    final res = await _get('/api/admin/media/find', query: {'url': url});
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(res.body))),
    );
  }

  Future<MediaScanResult> scanMedia() async {
    final res = await _post('/api/admin/media/scan', body: {});
    return MediaScanResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<MediaItem> retryMedia(int id) async {
    final res = await _post('/api/admin/media/$id/retry', body: {});
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(res.body))),
    );
  }

  Future<MediaItem> scanMediaVirus(int id) async {
    final res = await _post('/api/admin/media/$id/virus-scan', body: {});
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(res.body))),
    );
  }

  Future<int> batchRetryMedia() async {
    final res = await _post('/api/admin/media/batch-retry', body: {});
    final map = _map(jsonDecode(res.body));
    return ((map['successCount'] ?? map['retriedCount']) as num?)?.toInt() ?? 0;
  }

  Future<Uint8List> previewProtectedImage(int id, String stepUpToken) async {
    final site = baseUrl;
    final generation = _sessionContextGeneration;
    final ticket = await _post(
      '/api/admin/media/$id/original-download-ticket',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    final path = _map(jsonDecode(ticket.body))['downloadPath'];
    if (path is! String ||
        !RegExp(r'^/api/admin/media/download/[A-Za-z0-9_-]+$').hasMatch(path) ||
        site != baseUrl ||
        generation != _sessionContextGeneration) {
      throw StateError('无效的媒体下载凭证');
    }
    final response = await _get(path, noCache: true);
    if (site != baseUrl ||
        generation != _sessionContextGeneration ||
        response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('image/') ||
        response.bodyBytes.isEmpty) {
      throw StateError('无法读取受保护图片');
    }
    return response.bodyBytes;
  }

  Future<MediaItem> getMediaItem(int id) async {
    final res = await _get('/api/admin/media/$id');
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(res.body))),
    );
  }

  Future<MediaItem> uploadMedia({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/media/upload');
    final detected = mimeType ?? 'application/octet-stream';
    final parts = detected.split('/');
    final contentType = parts.length == 2
        ? MediaType(parts[0], parts[1])
        : MediaType('application', 'octet-stream');
    final response = await _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () async {
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(_headers(true, json: false));
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: fileName,
            contentType: contentType,
          ),
        );
        return http.Response.fromStream(await request.send());
      },
      authFailureAsSessionExpired: true,
    );
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(response.body))),
    );
  }

  Future<MediaUploadSession> initiateMediaUploadSession({
    required String fileName,
    required String mimeType,
    required int totalSize,
  }) async {
    final res = await _post(
      '/api/admin/media/upload/session',
      body: {
        'fileName': fileName,
        'mimeType': mimeType,
        'totalSize': totalSize,
      },
    );
    return MediaUploadSession.fromMap(_map(jsonDecode(res.body)));
  }

  Future<MediaUploadSession> getMediaUploadSession(String uploadId) async {
    final res = await _get('/api/admin/media/upload/session/$uploadId');
    return MediaUploadSession.fromMap(_map(jsonDecode(res.body)));
  }

  Future<MediaUploadSession> uploadMediaChunk({
    required String uploadId,
    required int chunkIndex,
    required Uint8List bytes,
    void Function(int sentBytes)? onChunkProgress,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse(
      '$requestBaseUrl/api/admin/media/upload/session/$uploadId/chunk/$chunkIndex',
    );
    const int transferBlockSize = 64 * 1024;
    int reportedSent = 0;
    final response = await _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () async {
        final request = http.StreamedRequest('PUT', uri);
        request.headers.addAll(_headers(true, json: false));
        request.headers['Content-Type'] = 'application/octet-stream';
        request.contentLength = bytes.length;
        final responseFuture = request.send().timeout(
          const Duration(minutes: 30),
        );
        try {
          int sent = 0;
          while (sent < bytes.length) {
            final end = (sent + transferBlockSize).clamp(0, bytes.length);
            request.sink.add(bytes.sublist(sent, end));
            sent = end;
            if (sent > reportedSent) {
              reportedSent = sent;
              onChunkProgress?.call(sent);
            }
          }
          await request.sink.close();
          return await http.Response.fromStream(await responseFuture);
        } catch (_) {
          await request.sink.close();
          rethrow;
        }
      },
      authFailureAsSessionExpired: true,
    );
    return MediaUploadSession.fromMap(_map(jsonDecode(response.body)));
  }

  Future<MediaItem> completeMediaUpload(String uploadId) async {
    final client = createAdminHttpClient();
    try {
      final requestBaseUrl = baseUrl;
      final uri = Uri.parse(
        '$requestBaseUrl/api/admin/media/upload/session/$uploadId/complete',
      );
      final response = await _sendWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () => client
            .post(
              uri,
              headers: _headers(true),
              body: jsonEncode(const <String, dynamic>{}),
            )
            .timeout(const Duration(minutes: 10)),
        authFailureAsSessionExpired: true,
      );
      return MediaItem.fromMap(
        _normalizeMediaItemMap(_map(jsonDecode(response.body))),
      );
    } finally {
      client.close();
    }
  }

  Future<MediaItem> uploadMediaResumable({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    final session = await initiateMediaUploadSession(
      fileName: fileName,
      mimeType: mimeType,
      totalSize: bytes.length,
    );
    final completedChunks = <int>{...session.uploadedChunks};
    int uploadedBytes = 0;
    for (final chunkIndex in completedChunks) {
      final start = chunkIndex * session.chunkSize;
      final end = (start + session.chunkSize).clamp(0, bytes.length);
      if (start < end) uploadedBytes += end - start;
    }
    onProgress?.call(bytes.isEmpty ? 0 : uploadedBytes / bytes.length);

    for (int chunkIndex = 0; chunkIndex < session.chunkCount; chunkIndex++) {
      if (completedChunks.contains(chunkIndex)) continue;
      final start = chunkIndex * session.chunkSize;
      final end = (start + session.chunkSize).clamp(0, bytes.length);
      final chunk = bytes.sublist(start, end);
      await uploadMediaChunk(
        uploadId: session.uploadId,
        chunkIndex: chunkIndex,
        bytes: chunk,
        onChunkProgress: (sentBytes) {
          onProgress?.call((uploadedBytes + sentBytes) / bytes.length);
        },
      );
      uploadedBytes += chunk.length;
      onProgress?.call(uploadedBytes / bytes.length);
    }
    return completeMediaUpload(session.uploadId);
  }

  Future<PageResult<UserListItem>> listUsers({
    int page = 1,
    int pageSize = 20,
    String? keyword,
  }) async {
    final res = await _get(
      '/api/admin/users',
      noCache: true,
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if ((keyword?.isNotEmpty ?? false)) 'keyword': keyword!,
      },
    );
    final map = _map(jsonDecode(res.body));
    return PageResult.fromMap(map, (item) => UserListItem.fromMap(item));
  }

  Future<UserListItem> updateUser(
    int id, {
    String? username,
    String? email,
    String? avatar,
    String? nickname,
    String? phone,
    int? status,
    String? roleName,
    String? password,
  }) async {
    final payload = <String, dynamic>{};
    if (username != null) payload['username'] = username;
    if (email != null) payload['email'] = email;
    if (avatar != null) payload['avatar'] = avatar;
    if (nickname != null) payload['nickname'] = nickname;
    if (phone != null) payload['phone'] = phone;
    if (status != null) payload['status'] = status;
    if (roleName != null) payload['roleName'] = roleName;
    if (password != null && password.isNotEmpty) payload['password'] = password;
    final res = await _put('/api/admin/users/$id', body: payload);
    final updated = UserListItem.fromMap(_map(jsonDecode(res.body)));
    final expectedUsername = username?.trim();
    if (expectedUsername != null && updated.username != expectedUsername) {
      throw Exception('服务器未保存新用户名，请确认管理后台服务已更新');
    }
    return updated;
  }

  // ==================== 钱包管理 API ====================

  Future<WalletInfo> getUserWallet(int userId) async {
    final res = await _get('/api/admin/users/$userId/wallet');
    return WalletInfo.fromMap(_map(jsonDecode(res.body)));
  }

  Future<WalletTransactionHistory> getUserWalletTransactions({
    required int userId,
    required int page,
    required int pageSize,
  }) async {
    final res = await _get(
      '/api/admin/users/$userId/wallet/transactions',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    return WalletTransactionHistory.fromMap(_map(jsonDecode(res.body)));
  }

  Future<WalletInfo> adjustUserWallet(
    int userId, {
    required int newBalance,
    String? description,
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/users/$userId/wallet/adjust',
      body: {'newBalance': newBalance, 'description': description ?? '管理员手动调整'},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return WalletInfo.fromMap(_map(jsonDecode(res.body)));
  }

  Future<InventorySnapshot> getUserInventory(int userId) async {
    final res = await _get('/api/admin/users/$userId/inventory');
    return InventorySnapshot.fromMap(_map(jsonDecode(res.body)));
  }

  Future<InventorySnapshot> grantUserInventoryItem(
    int userId, {
    required int storeItemId,
    required int quantity,
    String reason = 'ADMIN',
    required String stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/users/$userId/inventory/grant',
      body: {
        'storeItemId': storeItemId,
        'quantity': quantity,
        'reason': reason,
      },
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return InventorySnapshot.fromMap(_map(jsonDecode(res.body)));
  }

  Future<List<PermissionRoleItem>> listRoles() async {
    final res = await _get('/api/admin/permissions/roles');
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => PermissionRoleItem.fromMap(_map(e))).toList();
  }

  Future<PermissionRoleItem> createRole(PermissionRoleRequest request) async {
    final res = await _post(
      '/api/admin/permissions/roles',
      body: request.toCreateJson(),
    );
    return PermissionRoleItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PermissionRoleItem> updateRole(
    String name,
    PermissionRoleRequest request,
  ) async {
    final res = await _put(
      '/api/admin/permissions/roles/$name',
      body: request.toUpdateJson(),
    );
    return PermissionRoleItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteRole(String name) async {
    await _delete('/api/admin/permissions/roles/$name');
  }

  Future<List<CategoryItem>> listCategories() async {
    final res = await _get('/api/admin/categories');
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => CategoryItem.fromMap(_map(e))).toList();
  }

  Future<CategoryItem> createCategory(CategoryCreateRequest request) async {
    final res = await _post('/api/admin/categories', body: request.toJson());
    return CategoryItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<CategoryItem> updateCategory(
    int id,
    CategoryUpdateRequest request,
  ) async {
    final res = await _put('/api/admin/categories/$id', body: request.toJson());
    return CategoryItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteCategory(int id) async {
    await _delete('/api/admin/categories/$id');
  }

  Future<void> reScanCategories() async {
    await _post('/api/admin/categories/re-scan', body: const {});
  }

  Future<List<TagItem>> listTags() async {
    final res = await _get('/api/admin/tags');
    final list = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return list.map((e) => TagItem.fromMap(_map(e))).toList();
  }

  Future<TagItem> createTag(TagCreateRequest request) async {
    final res = await _post('/api/admin/tags', body: request.toJson());
    return TagItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TagItem> updateTag(int id, TagUpdateRequest request) async {
    final res = await _put('/api/admin/tags/$id', body: request.toJson());
    return TagItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteTag(int id) async {
    await _delete('/api/admin/tags/$id');
  }

  Future<DatabaseStorageReport> getDatabaseStorage({
    String? schema,
    String? search,
    int limit = 200,
  }) async {
    final query = <String, String>{'limit': '$limit'};
    if (schema != null && schema.trim().isNotEmpty) {
      query['schema'] = schema.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final uri = Uri(
      path: '/api/admin/database/storage',
      queryParameters: query,
    );
    final res = await _get(uri.toString());
    return DatabaseStorageReport.fromMap(_map(jsonDecode(res.body)));
  }

  Future<Map<String, dynamic>> databaseMigrate() async {
    final res = await _post('/api/admin/database/migrate', body: {});
    final map = _map(jsonDecode(res.body));
    return map;
  }

  Future<Map<String, dynamic>> databaseSeed() async {
    final res = await _post('/api/admin/database/seed', body: {});
    final map = _map(jsonDecode(res.body));
    return map;
  }

  Future<Map<String, dynamic>> testImportConnection(
    Map<String, dynamic> body, {
    required String stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/import/test-connection',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> analyzeImportDatabase(
    Map<String, dynamic> body, {
    required String stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/import/analyze',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> analyzeImportSqlFile({
    required String fileName,
    required Uint8List bytes,
    required String stepUpToken,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl/api/admin/import/analyze-sql');
    final idempotencyKey = _newIdempotencyKey();
    final response = await _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () async {
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(
          _headers(
            true,
            json: false,
            stepUpToken: stepUpToken,
            idempotencyKey: idempotencyKey,
          ),
        );
        request.files.add(
          http.MultipartFile.fromBytes('file', bytes, filename: fileName),
        );
        return http.Response.fromStream(await request.send());
      },
      authFailureAsSessionExpired: true,
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> getImportAnalysis(String analysisId) async {
    final res = await _get('/api/admin/import/analysis/$analysisId');
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> executeImport(
    Map<String, dynamic> body, {
    required String stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/import/execute-async',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> getImportJob(String jobId) async {
    final res = await _get('/api/admin/import/jobs/$jobId');
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> doImport(
    Map<String, dynamic> body, {
    required String stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/import',
      body: body,
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return _map(jsonDecode(res.body));
  }

  // ==================== 评论管理 API ====================

  Future<CommentListResult> listComments({
    required int page,
    required int pageSize,
    String? status,
    String? auditStatus,
    String? keyword,
    int? postId,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (status != null && status.isNotEmpty) query['status'] = status;
    if (auditStatus != null && auditStatus.isNotEmpty) {
      query['auditStatus'] = auditStatus;
    }
    if (keyword != null && keyword.isNotEmpty) query['keyword'] = keyword;
    if (postId != null) query['postId'] = '$postId';
    final res = await _get('/api/admin/comments', query: query);
    return CommentListResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> updateComment(
    int id, {
    required int status,
    bool sendEmailNotification = true,
  }) async {
    await _put(
      '/api/admin/comments/$id',
      body: {'status': status, 'sendEmailNotification': sendEmailNotification},
    );
  }

  Future<void> deleteComment(int id) async {
    await _delete('/api/admin/comments/$id');
  }

  Future<CommentItem> auditComment(int id) async {
    final res = await _post('/api/admin/comments/$id/audit', body: {});
    return CommentItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<CommentItem> abortCommentAudit(int id) async {
    final res = await _post('/api/admin/comments/$id/audit/abort', body: {});
    return CommentItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<CommentBatchResult> batchComments({
    required List<int> ids,
    required String action,
    bool sendEmailNotification = true,
  }) async {
    final res = await _post(
      '/api/admin/comments/batch',
      body: {
        'ids': ids,
        'action': action,
        'sendEmailNotification': sendEmailNotification,
      },
    );
    return CommentBatchResult.fromMap(_map(jsonDecode(res.body)));
  }

  // ==================== Outbox API ====================

  Future<PaginatedAdminOutboxResult> listAdminOutbox({
    int page = 1,
    int pageSize = 20,
    String? status,
    String? eventType,
    String? traceId,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'pageSize': '$pageSize',
      if (status != null && status.isNotEmpty) 'status': status,
      if (eventType != null && eventType.isNotEmpty) 'eventType': eventType,
      if (traceId != null && traceId.isNotEmpty) 'traceId': traceId,
    };
    final response = await _get('/api/admin/outbox', query: query);
    return PaginatedAdminOutboxResult.fromMap(_map(jsonDecode(response.body)));
  }

  Future<AdminOutboxItem> replayAdminOutbox(int id) async {
    final response = await _post('/api/admin/outbox/$id/replay', body: {});
    final map = _map(jsonDecode(response.body));
    return AdminOutboxItem.fromMap(_map(map['data']));
  }

  // ==================== 队列监控 API ====================

  Future<QueueMonitorOverview> getQueueMonitorOverview() async {
    final res = await _get('/api/admin/queues');
    return QueueMonitorOverview.fromMap(_map(jsonDecode(res.body)));
  }

  Future<List<QueueInfo>> listQueues() async {
    final overview = await getQueueMonitorOverview();
    return overview.queues;
  }

  Future<QueueInfo> getQueueInfo(String queueName) async {
    final res = await _get(
      '/api/admin/queues/${Uri.encodeComponent(queueName)}',
    );
    final map = _map(jsonDecode(res.body));
    return QueueInfo.fromMap(_map(map['data']));
  }

  Future<void> publishTestMessage(
    String queueName, {
    int? postId,
    int? commentId,
    int? priority,
    String? content,
  }) async {
    final body = <String, dynamic>{};
    if (postId != null) body['postId'] = postId;
    if (commentId != null) body['commentId'] = commentId;
    if (priority != null) body['priority'] = priority;
    if (content != null) body['content'] = content;
    await _post(
      '/api/admin/queues/${Uri.encodeComponent(queueName)}/publish',
      body: body,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  // ==================== 系统监控 API ====================

  Future<SystemMonitorInfo> getSystemMonitor() async {
    final res = await _get('/api/admin/system/monitor');
    return SystemMonitorInfo.fromMap(_map(jsonDecode(res.body)));
  }

  // ==================== CDN 缓存诊断 API ====================

  Future<Map<String, dynamic>> getCdnCacheStatus({
    String? targetBaseUrl,
  }) async {
    final response = await _get(
      '/api/admin/system/cdn-cache/status',
      query: (targetBaseUrl != null && targetBaseUrl.trim().isNotEmpty)
          ? {'baseUrl': targetBaseUrl.trim()}
          : null,
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> getCdnCacheRecommendations() async {
    final response = await _get('/api/admin/system/cdn-cache/recommendations');
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> probeCdnCachePath({
    String? targetBaseUrl,
    required String path,
    Map<String, String>? headers,
  }) async {
    final response = await _post(
      '/api/admin/system/cdn-cache/probe',
      body: {
        if (targetBaseUrl != null && targetBaseUrl.trim().isNotEmpty)
          'baseUrl': targetBaseUrl.trim(),
        'path': path,
        'headers': headers ?? {},
      },
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> getStaticHtmlCacheStatus() async {
    final response = await _get('/api/admin/system/cdn-cache/static/status');
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> toggleStaticHtmlCache(bool enabled) async {
    final response = await _post(
      '/api/admin/system/cdn-cache/static/toggle',
      body: {'enabled': enabled},
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> purgeStaticHtmlCache({
    String? key,
    String? path,
  }) async {
    final response = await _post(
      '/api/admin/system/cdn-cache/static/purge',
      body: {
        if (key != null && key.trim().isNotEmpty) 'key': key.trim(),
        if (path != null && path.trim().isNotEmpty) 'path': path.trim(),
      },
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> purgeAllStaticHtmlCache() async {
    final response = await _post(
      '/api/admin/system/cdn-cache/static/purge-all',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> startStaticCacheWarmup({
    bool includePjax = true,
  }) async {
    final response = await _post(
      '/api/admin/system/cdn-cache/static/warmup',
      body: {'includePjax': includePjax},
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> getStaticCacheWarmupStatus() async {
    final response = await _get(
      '/api/admin/system/cdn-cache/static/warmup/status',
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> cancelStaticCacheWarmup() async {
    final response = await _post(
      '/api/admin/system/cdn-cache/static/warmup/cancel',
      body: const {},
    );
    final map = _map(jsonDecode(response.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> seoGet(String path) async {
    final response = await _get('/api/admin/seo/$path');
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> articleMap(
    int postId, {
    String language = 'zh-cn',
    int depth = 2,
    int maxNodes = 80,
    int relatedPerNode = 4,
  }) async {
    final response = await _get(
      '/api/admin/seo/posts/$postId/article-map',
      query: {
        'language': language,
        'depth': '$depth',
        'maxNodes': '$maxNodes',
        'relatedPerNode': '$relatedPerNode',
      },
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> seoPost(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _post('/api/admin/seo/$path', body: body);
    return response.body.trim().isEmpty
        ? <String, dynamic>{}
        : _map(jsonDecode(response.body));
  }

  Future<void> seoDeleteRedirect(int id) async =>
      _delete('/api/admin/seo/redirects/$id');

  Future<AmpInfo> getAmpInfo() async {
    final res = await _get('/api/admin/system/amp');
    final map = _map(jsonDecode(res.body));
    return AmpInfo.fromMap(_map(map['data']));
  }

  Future<AmpCheckResult> checkAmpArticle({
    required String slug,
    String language = 'zh-cn',
  }) async {
    final res = await _post(
      '/api/admin/system/amp/check',
      body: {'slug': slug, 'language': language},
    );
    final map = _map(jsonDecode(res.body));
    return AmpCheckResult.fromMap(_map(map['data']));
  }

  Future<ClamAvStatus> getClamAvStatus() async {
    final res = await _get('/api/admin/system/security-services');
    final map = _map(jsonDecode(res.body));
    return ClamAvStatus.fromMap(_map(map['data']));
  }

  Future<ClamAvStatus> testClamAv() async {
    final res = await _post(
      '/api/admin/system/security-services/clamav/test',
      body: const {},
    );
    final map = _map(jsonDecode(res.body));
    return ClamAvStatus.fromMap(_map(map['data']));
  }

  Future<String> decryptError(
    String trackingText, {
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/system/decrypt-error',
      body: {'trackingText': trackingText},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    final map = _map(jsonDecode(res.body));
    return map['decrypted']?.toString() ?? '解密失败';
  }

  // ==================== 审计日志 API ====================

  Future<PaginatedAuditLogResult> listAuditLogs({
    int page = 1,
    int pageSize = 20,
    String? entityType,
    String? action,
    String? requestId,
  }) async {
    final query = {
      'page': '$page',
      'pageSize': '$pageSize',
      if (entityType != null && entityType.isNotEmpty) 'entityType': entityType,
      if (action != null && action.isNotEmpty) 'action': action,
      if (requestId != null && requestId.isNotEmpty) 'requestId': requestId,
    };
    final res = await _get('/api/admin/audit-logs', query: query);
    return PaginatedAuditLogResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<Map<String, dynamic>> getHoneypotStats({
    String? from,
    String? to,
  }) async {
    final query = <String, String>{};
    if (from != null) query['from'] = from;
    if (to != null) query['to'] = to;
    final response = await _get(
      '/api/admin/security/honeypot/stats',
      query: query,
    );
    return _map(jsonDecode(response.body));
  }

  Future<PageResult<Map<String, dynamic>>> listHoneypotEvents({
    int page = 1,
    int pageSize = 20,
    String? ruleKey,
    String? action,
    String? clientIp,
    String? from,
    String? to,
  }) async {
    final query = <String, String>{'page': '$page', 'pageSize': '$pageSize'};
    if (ruleKey != null && ruleKey.isNotEmpty) query['ruleKey'] = ruleKey;
    if (action != null && action.isNotEmpty) query['action'] = action;
    if (clientIp != null && clientIp.isNotEmpty) query['clientIp'] = clientIp;
    if (from != null) query['from'] = from;
    if (to != null) query['to'] = to;
    final response = await _get(
      '/api/admin/security/honeypot/events',
      query: query,
    );
    return PageResult<Map<String, dynamic>>.fromMap(
      _map(jsonDecode(response.body)),
      (item) => item,
    );
  }

  Future<Map<String, dynamic>> getHoneypotEventDetail(int id) async {
    final response = await _get('/api/admin/security/honeypot/events/$id');
    return _map(jsonDecode(response.body));
  }

  Future<List<Map<String, dynamic>>> listHoneypotRules() async {
    final response = await _get('/api/admin/security/honeypot/rules');
    final map = _map(jsonDecode(response.body));
    return (asDynamicList(map['items']) ?? [])
        .map((item) => _map(item))
        .toList();
  }

  Future<Map<String, dynamic>> updateHoneypotRule({
    required String ruleKey,
    required bool enabled,
    required String action,
  }) async {
    final response = await _put(
      '/api/admin/security/honeypot/rules/${Uri.encodeComponent(ruleKey)}',
      body: {'enabled': enabled, 'action': action},
    );
    return _map(jsonDecode(response.body));
  }

  // ==================== 系统设置 API ====================

  Future<List<SystemSetting>> listSystemSettings({String? group}) async {
    final query = {if (group != null && group.isNotEmpty) 'group': group};
    final res = await _get(
      '/api/admin/settings',
      query: query,
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    final list = (map['data'] as List<dynamic>? ?? []);
    return list.map((e) => SystemSetting.fromMap(_map(e))).toList();
  }

  Future<SystemSetting> updateSystemSetting(
    String key,
    dynamic value, {
    String? reason,
    String? stepUpToken,
  }) async {
    final res = await _put(
      '/api/admin/settings/$key',
      body: {'configValue': value, 'reason': reason},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    return SystemSetting.fromMap(_map(map['data']));
  }

  Future<void> confirmSystemSetting(String key, {String? stepUpToken}) async {
    await _post(
      '/api/admin/settings/$key/confirm',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<void> rollbackSystemSetting(String key, {String? stepUpToken}) async {
    await _post(
      '/api/admin/settings/$key/rollback',
      body: const {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<List<SystemSettingHistory>> listSystemSettingHistory(
    String key,
  ) async {
    final res = await _get(
      '/api/admin/settings/$key/history',
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    final list = (map['data'] as List<dynamic>? ?? []);
    return list.map((e) => SystemSettingHistory.fromMap(_map(e))).toList();
  }

  Future<SystemSetting> getSystemSetting(String key) async {
    final res = await _get(
      '/api/admin/settings/$key',
      authFailureAsSessionExpired: false,
    );
    final map = _map(jsonDecode(res.body));
    return SystemSetting.fromMap(_map(map['data']));
  }

  Future<Map<String, dynamic>> inspectClientIp() async {
    final res = await _get('/api/admin/settings/client-ip/inspect');
    final map = _map(jsonDecode(res.body));
    return _map(map['data']);
  }

  Future<Map<String, dynamic>> simulateClientIp({
    required String remoteIp,
    required String headerValue,
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/settings/client-ip/simulate',
      body: {'remoteIp': remoteIp, 'headerValue': headerValue},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    final map = _map(jsonDecode(res.body));
    return _map(map['data']);
  }

  Future<void> applyAuditSettingValue(
    String key,
    dynamic value, {
    String? stepUpToken,
  }) async {
    await _post(
      '/api/admin/settings/apply-audit-value',
      body: {'key': key, 'value': value},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  // ==================== 主题管理 API ====================

  /// 列出可用主题（内置 + DB 自定义 + 文件系统扫描）。
  Future<List<Map<String, dynamic>>> listThemes() async {
    final res = await _get('/api/admin/settings/themes');
    final map = _map(jsonDecode(res.body));
    final list = (map['data'] as List<dynamic>? ?? []);
    return list.map((e) => _map(e)).toList();
  }

  /// 强制重新扫描主题文件系统。
  Future<List<Map<String, dynamic>>> scanThemes() async {
    final res = await _post('/api/admin/settings/themes/scan', body: const {});
    final map = _map(jsonDecode(res.body));
    final list = (map['data'] as List<dynamic>? ?? []);
    return list.map((e) => _map(e)).toList();
  }

  /// 上传主题包（CSS 文件或 zip/tar.gz/tar.xz/tar.zst 主题包）。
  /// [filename] 决定后端按包解压还是按裸 CSS 写入。
  Future<Map<String, dynamic>> uploadTheme({
    required String id,
    required Uint8List bytes,
    String? filename,
  }) async {
    final uri = Uri.parse('$baseUrl/api/admin/settings/themes/upload');
    final response = await _sendWithSessionRecovery(
      requestBaseUrl: baseUrl,
      send: () async {
        final request = http.MultipartRequest('POST', uri);
        request.headers.addAll(_headers(true, json: false));
        request.files.add(http.MultipartFile.fromBytes('id', utf8.encode(id)));
        final name = filename ?? '$id.css';
        request.files.add(
          http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: name,
            contentType: _contentTypeForThemeFile(name),
          ),
        );
        return http.Response.fromStream(await request.send());
      },
      authFailureAsSessionExpired: true,
    );
    return _map(jsonDecode(response.body));
  }

  /// 删除主题（默认/内置主题后端拒绝）。
  Future<void> deleteTheme(String id) async {
    await _delete('/api/admin/settings/themes/$id');
  }

  /// 激活主题（未知/禁用/文件缺失后端回退默认并报 400）。
  Future<void> activateTheme(String id) async {
    await _post(
      '/api/admin/settings/themes/$id/activate',
      body: const {},
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  MediaType _contentTypeForThemeFile(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.css')) return MediaType('text', 'css');
    if (lower.endsWith('.zip')) return MediaType('application', 'zip');
    if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
      return MediaType('application', 'gzip');
    }
    if (lower.endsWith('.tar.xz')) return MediaType('application', 'x-xz');
    if (lower.endsWith('.tar.zst') || lower.endsWith('.tzst')) {
      return MediaType('application', 'zstd');
    }
    return MediaType('application', 'octet-stream');
  }

  Future<Map<String, dynamic>> getElasticsearchStatus() async {
    final response = await _get('/api/admin/elasticsearch/status');
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> testElasticsearchConnection() async {
    final response = await _post(
      '/api/admin/elasticsearch/test-connection',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> repairElasticsearchLogAlias() async {
    final response = await _post(
      '/api/admin/elasticsearch/repair-log-alias',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> applyElasticsearchIndexConfiguration() async {
    final response = await _post(
      '/api/admin/elasticsearch/apply-index-configuration',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> updateElasticsearchSynonyms(
    dynamic synonyms,
  ) async {
    final response = await _put(
      '/api/admin/elasticsearch/synonyms',
      body: {'synonyms': synonyms},
      authFailureAsSessionExpired: false,
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> rebuildElasticsearchIndex() async {
    final response = await _post(
      '/api/admin/elasticsearch/rebuild',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<Map<String, dynamic>> syncElasticsearchIndex() async {
    final response = await _post(
      '/api/admin/elasticsearch/posts/reindex-all',
      body: const {},
    );
    return _map(jsonDecode(response.body));
  }

  Future<List<String>> analyzeElasticsearchText(String text) async {
    final response = await _post(
      '/api/admin/elasticsearch/analyze',
      body: {'text': text},
    );
    Map<String, dynamic> responseBody = _map(jsonDecode(response.body));
    List<dynamic> rawTokens = responseBody['tokens'] as List<dynamic>? ?? [];
    return rawTokens.map((token) => token.toString()).toList();
  }

  Future<PostListResult> listPostsByCategory({
    required int categoryId,
    int page = 1,
    int pageSize = 10,
    String? keyword,
    String sortBy = 'id',
  }) async {
    final query = {
      'page': '$page',
      'pageSize': '$pageSize',
      'categoryId': '$categoryId',
      'sortBy': sortBy,
      if ((keyword?.isNotEmpty ?? false)) 'keyword': keyword!,
    };
    final res = await _get('/api/admin/posts', query: query);
    final map = _map(jsonDecode(res.body));
    final list = (map['items'] as List<dynamic>? ?? [])
        .map((e) => PostItem.fromMap(_map(e)))
        .toList();
    return PostListResult(
      items: list,
      total: (map['total'] as num?)?.toInt() ?? 0,
      page: (map['page'] as num?)?.toInt() ?? 1,
      pageSize: (map['pageSize'] as num?)?.toInt() ?? pageSize,
    );
  }

  // Store Items API
  Future<PageResult<StoreItem>> getStoreItems({
    int page = 1,
    int pageSize = 20,
    String? name,
    String? type,
  }) async {
    final queryParams = {
      'page': page.toString(),
      'pageSize': pageSize.toString(),
    };
    if (name != null && name.isNotEmpty) queryParams['name'] = name;
    if (type != null && type.isNotEmpty) queryParams['type'] = type;

    final res = await _get('/api/admin/store', query: queryParams);
    return PageResult<StoreItem>.fromMap(
      _map(jsonDecode(res.body)),
      (m) => StoreItem.fromMap(m),
    );
  }

  Future<StoreItem> getStoreItem(int id) async {
    final res = await _get('/api/admin/store/$id');
    return StoreItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<StoreItem> createStoreItem(StoreItemRequest request) async {
    final res = await _post('/api/admin/store', body: request.toJson());
    return StoreItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<StoreItem> updateStoreItem(int id, StoreItemRequest request) async {
    final res = await _put('/api/admin/store/$id', body: request.toJson());
    return StoreItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteStoreItem(int id) async {
    await _delete('/api/admin/store/$id');
  }

  // ==================== Links API ====================

  Future<void> createLink(LinkCreateRequest request) async {
    await _post('/api/admin/links', body: request.toJson());
  }

  Future<void> updateLink(int id, LinkCreateRequest request) async {
    await _put('/api/admin/links/$id', body: request.toJson());
  }

  Future<LinkMetaResponse> parseLinkMeta(String url) async {
    final res = await _post('/api/admin/links/parse-meta', body: {'url': url});
    return LinkMetaResponse.fromMap(_map(jsonDecode(res.body)));
  }

  Future<PageResult<AdminLinkItem>> listLinks({
    int page = 1,
    int pageSize = 20,
    int? type,
    int? excludeType,
    List<int>? excludeTypes,
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'pageSize': pageSize.toString(),
      if (type != null) 'type': type.toString(),
      if (excludeType != null) 'excludeType': excludeType.toString(),
      if (excludeTypes != null && excludeTypes.isNotEmpty)
        'excludeTypes': excludeTypes.join(','),
    };
    final res = await _get('/api/admin/links', query: query);
    return PageResult<AdminLinkItem>.fromMap(
      _map(jsonDecode(res.body)),
      AdminLinkItem.fromMap,
    );
  }

  Future<AdminLinkItem?> findArticleLink(String url) async {
    try {
      final res = await _get(
        '/api/admin/links/article-link',
        query: {'url': url},
      );
      return AdminLinkItem.fromMap(_map(jsonDecode(res.body)));
    } catch (error) {
      if (error is UnauthorizedException) {
        rethrow;
      }
      return null;
    }
  }

  Future<List<LinkReferenceItem>> listLinkReferences(int id) async {
    final res = await _get('/api/admin/links/$id/references');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => LinkReferenceItem.fromMap(_map(e))).toList();
  }

  Future<LinkCheckJobItem> checkLink(
    int id, {
    bool sendEmailNotification = true,
  }) async {
    final res = await _post(
      '/api/admin/links/$id/check',
      body: {'sendEmailNotification': sendEmailNotification},
    );
    return LinkCheckJobItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<Map<String, dynamic>> previewLinkSiteUpdateNotice({
    int? linkId,
    String? subject,
    String? adminNote,
  }) async {
    final res = await _post(
      '/api/admin/links/notify-site-update/preview',
      query: linkId == null ? null : {'linkId': linkId.toString()},
      body: {'subject': ?subject, 'adminNote': ?adminNote},
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> notifyLinkSiteUpdate(
    int id, {
    String? subject,
    String? adminNote,
    bool sendEmailNotification = true,
  }) async {
    final res = await _post(
      '/api/admin/links/$id/notify-site-update',
      body: {
        if (subject != null && subject.trim().isNotEmpty)
          'subject': subject.trim(),
        if (adminNote != null && adminNote.trim().isNotEmpty)
          'adminNote': adminNote.trim(),
        'sendEmailNotification': sendEmailNotification,
      },
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> notifyBatchLinkSiteUpdate({
    List<int>? linkIds,
    String? subject,
    String? adminNote,
    bool sendEmailNotification = true,
  }) async {
    final res = await _post(
      '/api/admin/links/notify-site-update',
      body: {
        if (linkIds != null && linkIds.isNotEmpty) 'linkIds': linkIds,
        if (subject != null && subject.trim().isNotEmpty)
          'subject': subject.trim(),
        if (adminNote != null && adminNote.trim().isNotEmpty)
          'adminNote': adminNote.trim(),
        'sendEmailNotification': sendEmailNotification,
      },
    );
    return _map(jsonDecode(res.body));
  }

  Future<LinkCheckJobItem> getLinkCheckJob(int id, String jobId) async {
    final res = await _get('/api/admin/links/$id/check-jobs/$jobId');
    return LinkCheckJobItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> reviewLinkApplication(
    int id, {
    required bool approved,
    String? note,
    bool sendEmailNotification = true,
  }) async {
    await _post(
      '/api/admin/links/$id/review',
      body: {
        'approved': approved,
        if (note != null && note.isNotEmpty) 'note': note,
        'sendEmailNotification': sendEmailNotification,
      },
    );
  }

  Future<List<LinkMonitorLogItem>> listLinkMonitorLogs(int linkId) async {
    final res = await _get(
      '/api/admin/links/monitor-logs',
      query: {'linkId': linkId.toString(), 'page': '1', 'pageSize': '50'},
    );
    final responseBody = _map(jsonDecode(res.body));
    final items = responseBody['items'] as List? ?? [];
    return items.map((item) => LinkMonitorLogItem.fromMap(_map(item))).toList();
  }

  Future<void> deleteLink(int id) async {
    await _delete('/api/admin/links/$id');
  }

  // ==================== Region Management API ====================

  Future<List<RegionRule>> listRegionRules() async {
    final res = await _get('/api/admin/regions');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => RegionRule.fromJson(_map(e))).toList();
  }

  Future<RegionRule> createRegionRule(RegionRule rule) async {
    final res = await _post('/api/admin/regions', body: rule.toJson());
    return RegionRule.fromJson(_map(jsonDecode(res.body)));
  }

  Future<RegionRule> updateRegionRule(int id, RegionRule rule) async {
    final res = await _put('/api/admin/regions/$id', body: rule.toJson());
    return RegionRule.fromJson(_map(jsonDecode(res.body)));
  }

  Future<void> deleteRegionRule(int id) async {
    await _delete('/api/admin/regions/$id');
  }

  Future<List<RegionLanguageSetting>> listRegionLanguages() async {
    final res = await _get('/api/admin/regions/languages');
    final list = jsonDecode(res.body) as List;
    return list.map((e) => RegionLanguageSetting.fromJson(_map(e))).toList();
  }

  Future<RegionLanguageSetting> updateRegionLanguage(
    String region,
    String defaultLanguage,
  ) async {
    final res = await _put(
      '/api/admin/regions/languages/$region',
      body: {'defaultLanguage': defaultLanguage},
    );
    return RegionLanguageSetting.fromJson(_map(jsonDecode(res.body)));
  }

  Future<MediaItem> updateMedia(
    int id, {
    List<String>? visibilityRegions,
    List<String>? hiddenRegions,
    List<String>? syncStorageClasses,
    List<String>? skipStorageClasses,
  }) async {
    final res = await _patch(
      '/api/admin/media/$id',
      body: {
        // ignore: use_null_aware_elements
        if (visibilityRegions != null) 'visibilityRegions': visibilityRegions,
        // ignore: use_null_aware_elements
        if (hiddenRegions != null) 'hiddenRegions': hiddenRegions,
        // ignore: use_null_aware_elements
        if (syncStorageClasses != null)
          'syncStorageClasses': syncStorageClasses,
        // ignore: use_null_aware_elements
        if (skipStorageClasses != null)
          'skipStorageClasses': skipStorageClasses,
      },
    );
    return MediaItem.fromMap(
      _normalizeMediaItemMap(_map(jsonDecode(res.body))),
    );
  }

  // ==================== Storage Management API ====================

  Future<List<StorageClassItem>> listStorageClasses() async {
    final res = await _get('/api/admin/storage/classes');
    final rawList = (jsonDecode(res.body) as List<dynamic>? ?? []);
    final List<StorageClassItem> items = [];
    for (int i = 0; i < rawList.length; i++) {
      final element = rawList[i];
      final item = StorageClassItem.fromMap(_map(element));
      items.add(item);
    }
    return items;
  }

  Future<StorageClassItem> createStorageClass(StorageClassItem request) async {
    final res = await _post(
      '/api/admin/storage/classes',
      body: request.toCreateJson(),
    );
    return StorageClassItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<StorageClassItem> updateStorageClass(
    int id,
    StorageClassItem request,
  ) async {
    final res = await _put(
      '/api/admin/storage/classes/$id',
      body: request.toUpdateJson(),
    );
    return StorageClassItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteStorageClass(int id) async {
    await _delete('/api/admin/storage/classes/$id');
  }

  Future<StorageTestResult> testStorageClass(String name) async {
    final res = await _post('/api/admin/storage/classes/test/$name', body: {});
    return StorageTestResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<StorageSyncStatus> getStorageSyncStatus({
    int page = 0,
    int size = 20,
  }) async {
    final res = await _get(
      '/api/admin/storage/sync/status',
      query: {'page': page.toString(), 'size': size.toString()},
    );
    return StorageSyncStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<MediaSyncDetail> getSyncDetail(int mediaId) async {
    final res = await _get('/api/admin/storage/sync/detail/$mediaId');
    return MediaSyncDetail.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> triggerStorageSync(int mediaId) async {
    await _post('/api/admin/storage/sync/trigger/$mediaId', body: {});
  }

  Future<void> triggerBatchStorageSync() async {
    await _post('/api/admin/storage/sync/batch-trigger', body: {});
  }

  Future<void> restoreEncryptedStorageBackup({
    required int mediaId,
    required String storageClassName,
    required String variantType,
    required String stepUpToken,
  }) async {
    await _post(
      '/api/admin/storage/sync/restore/$mediaId',
      body: {'storageClassName': storageClassName, 'variantType': variantType},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  // ==================== Image Processing Config API ====================

  Future<List<ImageProcessingConfigItem>> listImageProcessingConfigs() async {
    final res = await _get('/api/admin/storage/image-processing/configs');
    final rawList = (jsonDecode(res.body) as List<dynamic>? ?? []);
    final List<ImageProcessingConfigItem> items = [];
    for (int i = 0; i < rawList.length; i++) {
      final element = rawList[i];
      final item = ImageProcessingConfigItem.fromMap(_map(element));
      items.add(item);
    }
    return items;
  }

  Future<ImageProcessingConfigItem> updateImageProcessingConfig(
    ImageProcessingConfigItem request,
  ) async {
    final res = await _put(
      '/api/admin/storage/image-processing/configs',
      body: request.toJson(),
    );
    return ImageProcessingConfigItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<List<ImageProcessingMetadata>> getImageProcessingMetadata() async {
    final res = await _get(
      '/api/admin/storage/image-processing/configs/metadata',
    );
    final rawList = (jsonDecode(res.body) as List<dynamic>? ?? []);
    return rawList
        .map((e) => ImageProcessingMetadata.fromMap(_map(e)))
        .toList();
  }

  Future<Map<String, dynamic>> testImageProcessingTool(String testUrl) async {
    final res = await _post(testUrl, body: {});
    return _map(jsonDecode(res.body));
  }

  // ==================== Dead Letter Queue API ====================

  Future<List<DeadLetterMessageItem>> listDeadLetterMessages({
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/storage/dead-letter',
      query: {'page': '$page', 'pageSize': '$pageSize'},
    );
    final map = _map(jsonDecode(res.body));
    final rawList = (map['items'] as List<dynamic>? ?? []);
    final List<DeadLetterMessageItem> items = [];
    for (int i = 0; i < rawList.length; i++) {
      final element = rawList[i];
      final item = DeadLetterMessageItem.fromMap(_map(element));
      items.add(item);
    }
    return items;
  }

  Future<void> retryDeadLetterMessage(int id) async {
    await _post('/api/admin/storage/dead-letter/$id/retry', body: {});
  }

  // ==================== Edge Nodes API ====================

  Future<List<EdgeNode>> listEdgeNodes() async {
    final res = await _get('/api/admin/edge-nodes');
    final list = jsonDecode(res.body) as List<dynamic>;
    return list.map((e) => EdgeNode.fromJson(_map(e))).toList();
  }

  Future<EdgeNodeConnectionResult> connectEdgeNode({
    required String nodeId,
    required String nodeName,
    required BlogRegion region,
    required String targetUrl,
    required String username,
    required String password,
    String? externalUrl,
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/edge-nodes/connect',
      body: {
        'nodeId': nodeId.trim(),
        'nodeName': nodeName.trim(),
        'region': region.code,
        'targetUrl': targetUrl.trim(),
        'username': username.trim(),
        'password': password,
        if (externalUrl != null && externalUrl.trim().isNotEmpty)
          'externalUrl': externalUrl.trim(),
      },
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return EdgeNodeConnectionResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<Map<String, dynamic>> probeEdgeNode(String targetUrl) async {
    final res = await _get(
      '/api/admin/edge-nodes/connect/probe',
      query: {'targetUrl': targetUrl.trim()},
    );
    return _map(jsonDecode(res.body));
  }

  Future<EdgeNode> createEdgeNode(
    EdgeNode node, {
    String? nodeIp,
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/edge-nodes',
      body: {
        'nodeId': node.nodeId,
        'nodeName': node.name,
        'region': node.region.code,
        'connectionType': node.connectionType.name,
        'edgeGrpcPort': node.edgeGrpcPort,
        if (node.externalUrl != null && node.externalUrl!.isNotEmpty)
          'externalUrl': node.externalUrl,
        if (node.apiUrl != null && node.apiUrl!.isNotEmpty)
          'apiUrl': node.apiUrl,
        if (nodeIp != null && nodeIp.isNotEmpty) 'nodeIp': nodeIp,
      },
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return EdgeNode.fromJson(_map(jsonDecode(res.body)));
  }

  Future<EdgeNode> updateEdgeNode(
    String nodeId,
    EdgeNode node, {
    String? stepUpToken,
  }) async {
    final res = await _put(
      '/api/admin/edge-nodes/$nodeId',
      body: node.toJson(),
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return EdgeNode.fromJson(_map(jsonDecode(res.body)));
  }

  Future<void> deleteEdgeNode(String nodeId, {String? stepUpToken}) async {
    await _delete(
      '/api/admin/edge-nodes/$nodeId',
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<void> toggleEdgeNode(
    String nodeId,
    bool enabled, {
    String? stepUpToken,
  }) async {
    await _put(
      '/api/admin/edge-nodes/$nodeId/toggle',
      query: {'enabled': '$enabled'},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<EdgeNode> getEdgeNode(String nodeId) async {
    final res = await _get('/api/admin/edge-nodes/$nodeId');
    return EdgeNode.fromJson(_map(jsonDecode(res.body)));
  }

  Future<void> triggerEdgeNodeSync(
    String nodeId, {
    bool force = false,
    String? stepUpToken,
  }) async {
    await _post(
      '/api/admin/edge-nodes/$nodeId/sync',
      body: {},
      query: {'force': force.toString()},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
  }

  Future<EdgeSyncStatus?> getEdgeNodeSyncStatus(String nodeId) async {
    final res = await _get('/api/admin/edge-nodes/$nodeId/sync-status');
    if (res.body.isEmpty || res.body == 'null') return null;
    final map = _map(jsonDecode(res.body));
    if (map.isEmpty) return null;
    return EdgeSyncStatus.fromMap(map);
  }

  Future<EdgeNodeDataStatus> getEdgeNodeDataStatus(String nodeId) async {
    final res = await _get('/api/admin/edge-nodes/$nodeId/data-status');
    return EdgeNodeDataStatus.fromMap(_map(jsonDecode(res.body)));
  }

  Future<EdgeNodeAvailabilityHistory> getEdgeNodeAvailabilityHistory(
    String nodeId, {
    int days = 30,
  }) async {
    final res = await _get(
      '/api/admin/edge-nodes/$nodeId/availability-history?days=$days',
    );
    return EdgeNodeAvailabilityHistory.fromMap(_map(jsonDecode(res.body)));
  }

  Future<WespApiEgressConfig> getWespApiEgressConfig() async {
    final res = await _get('/api/admin/edge-nodes/api-egress');
    return WespApiEgressConfig.fromMap(_map(jsonDecode(res.body)));
  }

  Future<WespApiEgressConfig> updateWespApiEgressConfig(
    Map<String, WespEgressRouteConfig> routes, {
    String? stepUpToken,
  }) async {
    final encodedRoutes = <String, dynamic>{};
    routes.forEach((key, value) {
      encodedRoutes[key] = value.toJson();
    });
    final res = await _put(
      '/api/admin/edge-nodes/api-egress',
      body: {'routes': encodedRoutes},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return WespApiEgressConfig.fromMap(_map(jsonDecode(res.body)));
  }

  Future<WespEgressProbeResult> probeWespNodeEgress(
    String nodeId, {
    String? stepUpToken,
  }) async {
    final res = await _post(
      '/api/admin/edge-nodes/$nodeId/egress-probe',
      body: {},
      stepUpToken: stepUpToken,
      idempotencyKey: _newIdempotencyKey(),
    );
    return WespEgressProbeResult.fromMap(_map(jsonDecode(res.body)));
  }

  // ==================== Node Certificate API ====================

  Future<EdgeNode> issueEdgeNodeCertificate(String nodeId) async {
    final res = await _post(
      '/api/admin/edge-nodes/$nodeId/issue-certificate',
      body: {},
    );
    return EdgeNode.fromJson(_map(jsonDecode(res.body)));
  }

  Future<Uint8List> downloadDeploymentZip(
    String nodeId, {
    String? imageReference,
    String imageVariant = 'native-micro',
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = _deploymentZipUri(
      nodeId,
      imageReference: imageReference,
      imageVariant: imageVariant,
    );
    final res = await _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () => http.get(uri, headers: _headers(true)),
      authFailureAsSessionExpired: true,
    );
    return res.bodyBytes;
  }

  Future<Uint8List> downloadDeploymentZipWithProgress(
    String nodeId, {
    String? imageReference,
    String imageVariant = 'native-micro',
    void Function(double progress)? onProgress,
    void Function(String status)? onStatus,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = _deploymentZipUri(
      nodeId,
      imageReference: imageReference,
      imageVariant: imageVariant,
    );
    final client = http.Client();
    try {
      onStatus?.call('正在生成部署包...');
      final streamedResponse = await _sendStreamWithSessionRecovery(
        requestBaseUrl: requestBaseUrl,
        send: () {
          final request = http.Request('GET', uri);
          request.headers.addAll(_headers(true));
          return client.send(request);
        },
      );

      if (streamedResponse.statusCode < 200 ||
          streamedResponse.statusCode >= 300) {
        final errorBody = await streamedResponse.stream.bytesToString();
        final mockResponse = http.Response(
          errorBody,
          streamedResponse.statusCode,
        );
        _check(mockResponse, authFailureAsSessionExpired: true);
      }

      final contentLength = streamedResponse.contentLength ?? 0;
      final bytesBuilder = BytesBuilder();
      int received = 0;

      onStatus?.call('正在下载 (0%)');

      await for (final chunk in streamedResponse.stream) {
        bytesBuilder.add(chunk);
        received = received + chunk.length;
        if (contentLength > 0 && onProgress != null) {
          double ratio = received / contentLength;
          onProgress(ratio > 1.0 ? 1.0 : ratio);
          int percent = (ratio * 100).toInt();
          onStatus?.call('正在下载 ($percent%)');
        }
      }

      onProgress?.call(1.0);
      onStatus?.call('下载完成');
      return bytesBuilder.toBytes();
    } finally {
      client.close();
    }
  }

  Uri _deploymentZipUri(
    String nodeId, {
    String? imageReference,
    required String imageVariant,
  }) {
    final queryParameters = <String, String>{'variant': imageVariant};
    if (imageReference != null && imageReference.trim().isNotEmpty) {
      queryParameters['image'] = imageReference.trim();
    }

    return Uri.parse(
      '$baseUrl/api/admin/edge-nodes/$nodeId/deployment-zip',
    ).replace(queryParameters: queryParameters);
  }

  Future<void> revokeEdgeNodeCertificate(String nodeId) async {
    await _put(
      '/api/admin/edge-nodes/$nodeId',
      body: {'certificateRevoked': true},
    );
  }

  Future<void> deleteDeadLetterMessage(int id) async {
    await _delete('/api/admin/storage/dead-letter/$id');
  }

  // ==================== Internal Helpers ====================

  Future<http.Response> _get(
    String path, {
    Map<String, String>? query,
    bool noCache = false,
    bool authFailureAsSessionExpired = true,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse(
      '$requestBaseUrl$path',
    ).replace(queryParameters: query);
    return _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () => http.get(
        uri,
        headers: {
          ..._headers(true),
          if (noCache) 'Cache-Control': 'no-cache, no-store, max-age=0',
          if (noCache) 'Pragma': 'no-cache',
        },
      ),
      authFailureAsSessionExpired: authFailureAsSessionExpired,
    );
  }

  Future<http.Response> _post(
    String path, {
    required Map<String, dynamic> body,
    Map<String, String>? query,
    bool auth = true,
    bool authFailureAsSessionExpired = true,
    String? stepUpToken,
    String? idempotencyKey,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse(
      '$requestBaseUrl$path',
    ).replace(queryParameters: query);
    return _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () => http.post(
        uri,
        headers: _headers(
          auth,
          stepUpToken: stepUpToken,
          idempotencyKey: idempotencyKey,
        ),
        body: jsonEncode(body),
      ),
      auth: auth,
      authFailureAsSessionExpired: authFailureAsSessionExpired,
    );
  }

  Future<http.Response> _put(
    String path, {
    Map<String, dynamic> body = const {},
    Map<String, String>? query,
    String? stepUpToken,
    String? idempotencyKey,
    bool authFailureAsSessionExpired = true,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse(
      '$requestBaseUrl$path',
    ).replace(queryParameters: query);
    return _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () => http.put(
        uri,
        headers: _headers(
          true,
          stepUpToken: stepUpToken,
          idempotencyKey: idempotencyKey,
        ),
        body: jsonEncode(body),
      ),
      authFailureAsSessionExpired: authFailureAsSessionExpired,
    );
  }

  Future<http.Response> _patch(
    String path, {
    Map<String, dynamic> body = const {},
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl$path');
    return _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () =>
          http.patch(uri, headers: _headers(true), body: jsonEncode(body)),
      authFailureAsSessionExpired: true,
    );
  }

  Future<http.Response> _delete(
    String path, {
    String? stepUpToken,
    String? idempotencyKey,
  }) async {
    final requestBaseUrl = baseUrl;
    final uri = Uri.parse('$requestBaseUrl$path');
    return _sendWithSessionRecovery(
      requestBaseUrl: requestBaseUrl,
      send: () => http.delete(
        uri,
        headers: _headers(
          true,
          stepUpToken: stepUpToken,
          idempotencyKey: idempotencyKey,
        ),
      ),
      authFailureAsSessionExpired: true,
    );
  }

  Future<http.Response> _sendWithSessionRecovery({
    required String requestBaseUrl,
    required Future<http.Response> Function() send,
    required bool authFailureAsSessionExpired,
    bool auth = true,
  }) async {
    final sessionContextGeneration = _sessionContextGeneration;
    http.Response response;
    bool recoveredOnce = false;
    try {
      response = await send();
    } on UnauthorizedException {
      if (sessionContextGeneration != _sessionContextGeneration) {
        rethrow;
      }
      final recovered = auth && await _recoverSession(requestBaseUrl);
      if (sessionContextGeneration != _sessionContextGeneration) {
        rethrow;
      }
      if (!recovered) {
        _notifySessionExpired();
        rethrow;
      }
      recoveredOnce = true;
      response = await send();
    }

    if (auth &&
        !recoveredOnce &&
        _isSessionAuthFailure(
          response,
          authFailureAsSessionExpired: authFailureAsSessionExpired,
        )) {
      if (sessionContextGeneration != _sessionContextGeneration) {
        throw UnauthorizedException('请求对应的登录会话已切换');
      }
      if (await _recoverSession(requestBaseUrl)) {
        response = await send();
      } else if (sessionContextGeneration != _sessionContextGeneration) {
        throw UnauthorizedException('请求对应的登录会话已切换');
      }
    }

    _check(response, authFailureAsSessionExpired: authFailureAsSessionExpired);
    return response;
  }

  Future<http.StreamedResponse> _sendStreamWithSessionRecovery({
    required String requestBaseUrl,
    required Future<http.StreamedResponse> Function() send,
  }) async {
    final sessionContextGeneration = _sessionContextGeneration;
    http.StreamedResponse response;
    try {
      response = await send();
    } on UnauthorizedException {
      if (sessionContextGeneration != _sessionContextGeneration) rethrow;
      final recovered = await _recoverSession(requestBaseUrl);
      if (sessionContextGeneration != _sessionContextGeneration) rethrow;
      if (!recovered) {
        _notifySessionExpired();
        rethrow;
      }
      response = await send();
      if (response.statusCode == 401) {
        final body = await response.stream.bytesToString();
        _check(
          http.Response(body, response.statusCode),
          authFailureAsSessionExpired: true,
        );
      }
      return response;
    }

    if (response.statusCode != 401) return response;
    final body = await response.stream.bytesToString();
    final failedResponse = http.Response(body, response.statusCode);
    if (sessionContextGeneration != _sessionContextGeneration) {
      throw UnauthorizedException('请求对应的登录会话已切换');
    }
    if (await _recoverSession(requestBaseUrl)) {
      if (sessionContextGeneration != _sessionContextGeneration) {
        throw UnauthorizedException('请求对应的登录会话已切换');
      }
      response = await send();
      if (response.statusCode == 401) {
        final retryBody = await response.stream.bytesToString();
        _check(
          http.Response(retryBody, response.statusCode),
          authFailureAsSessionExpired: true,
        );
      }
      return response;
    }
    if (sessionContextGeneration != _sessionContextGeneration) {
      throw UnauthorizedException('请求对应的登录会话已切换');
    }
    _check(failedResponse, authFailureAsSessionExpired: true);
    return response;
  }

  Future<bool> _recoverSession(String requestBaseUrl) async {
    final existingRecovery = _sessionRecoveryInFlight;
    if (existingRecovery != null) return existingRecovery;

    final recovery = onSessionRecovery;
    if (recovery == null) return false;

    final pending = Future<bool>(() async {
      try {
        return await recovery(requestBaseUrl);
      } catch (_) {
        return false;
      }
    });
    _sessionRecoveryInFlight = pending;
    try {
      return await pending;
    } finally {
      if (identical(_sessionRecoveryInFlight, pending)) {
        _sessionRecoveryInFlight = null;
      }
    }
  }

  bool _isSessionAuthFailure(
    http.Response response, {
    required bool authFailureAsSessionExpired,
  }) {
    if (response.statusCode != 401) return false;
    if (authFailureAsSessionExpired) return true;
    try {
      final code = _map(jsonDecode(response.body))['code']?.toString();
      return code == 'AUTH_TOKEN_INVALID' ||
          code == 'AUTH_ACCOUNT_INVALID' ||
          code == 'ADMIN_ROLE_REQUIRED';
    } catch (_) {
      return false;
    }
  }

  Map<String, String> _headers(
    bool auth, {
    bool json = true,
    String? stepUpToken,
    String? idempotencyKey,
  }) {
    final headers = <String, String>{};
    if (json) {
      headers['Content-Type'] = 'application/json';
      headers['Accept'] = 'application/json';
    }
    if (auth) {
      if (token == null || token!.isEmpty) {
        throw UnauthorizedException('登录已过期，请重新登录');
      }
      headers['Authorization'] = 'Bearer $token';
    }
    if (stepUpToken != null && stepUpToken.isNotEmpty) {
      headers['X-Admin-Step-Up'] = stepUpToken;
    }
    if (idempotencyKey != null && idempotencyKey.isNotEmpty) {
      headers['Idempotency-Key'] = idempotencyKey;
    }
    return headers;
  }

  String _newIdempotencyKey() {
    return '${DateTime.now().toUtc().microsecondsSinceEpoch}';
  }

  void _check(http.Response res, {required bool authFailureAsSessionExpired}) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;

    Map<String, dynamic> responseMap = {};
    String message = '请求失败(${res.statusCode})';
    try {
      responseMap = _map(jsonDecode(res.body));
      final m = responseMap['message']?.toString();
      if (m != null && m.isNotEmpty) message = m;
    } catch (_) {}

    if (res.statusCode == 428 && responseMap['code'] == 'INSTALL_REQUIRED') {
      throw InstallationRequiredException(message);
    }

    if (res.statusCode == 428 && responseMap['code'] == 'STEP_UP_REQUIRED') {
      onStepUpExpired?.call();
      throw StepUpRequiredException(
        message.isNotEmpty ? message : '高风险操作授权已失效，请重新输入管理员密码',
      );
    }

    final responseCode = responseMap['code']?.toString();
    final bearerTokenInvalid =
        responseCode == 'AUTH_TOKEN_INVALID' ||
        responseCode == 'AUTH_ACCOUNT_INVALID' ||
        responseCode == 'ADMIN_ROLE_REQUIRED';
    if (res.statusCode == 401 &&
        (authFailureAsSessionExpired || bearerTokenInvalid)) {
      _notifySessionExpired();
      throw UnauthorizedException('登录已过期，请重新登录');
    }
    throw Exception(message);
  }

  void _notifySessionExpired() {
    if (_sessionExpiredNotified) {
      return;
    }

    _sessionExpiredNotified = true;
    token = null;
    if (onSessionExpired != null) {
      onSessionExpired!();
    }
  }

  Map<String, dynamic> _map(Object? obj) {
    if (obj is Map<String, dynamic>) return obj;
    if (obj is Map) return obj.map((k, v) => MapEntry('$k', v));
    return {};
  }

  Map<String, dynamic> _normalizeMediaListMap(Map<String, dynamic> map) {
    final normalized = Map<String, dynamic>.from(map);
    final rawItems = normalized['items'];
    if (rawItems is List) {
      normalized['items'] = rawItems
          .map((e) => e is Map ? _normalizeMediaItemMap(_map(e)) : e)
          .toList();
    }
    return normalized;
  }

  Map<String, dynamic> _normalizeMediaItemMap(Map<String, dynamic> map) {
    final normalized = Map<String, dynamic>.from(map);
    normalized['url'] = normalizeUrl(normalized['url']?.toString());
    normalized['thumbnailUrl'] = normalizeUrl(
      normalized['thumbnailUrl']?.toString(),
    );
    normalized['previewUrl'] = normalizeUrl(
      normalized['previewUrl']?.toString(),
    );
    return normalized;
  }

  // ==================== 用户资料审核 API ====================

  Future<Map<String, dynamic>> fetchUserProfileReviews({
    String status = 'PENDING',
    String? keyword,
    int page = 1,
    int pageSize = 20,
  }) async {
    final res = await _get(
      '/api/admin/user-profile-reviews',
      query: {
        'status': status,
        if (keyword != null && keyword.trim().isNotEmpty)
          'keyword': keyword.trim(),
        'page': page.toString(),
        'pageSize': pageSize.toString(),
      },
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> fetchUserProfileReviewSummary() async {
    final res = await _get('/api/admin/user-profile-reviews/summary');
    return _map(jsonDecode(res.body));
  }

  Future<Uint8List?> fetchPendingAvatarBytes(int reviewId) async {
    try {
      final res = await _get(
        '/api/admin/user-profile-reviews/$reviewId/pending-avatar',
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return res.bodyBytes;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> approveUserProfileReview(
    int id, {
    String? note,
  }) async {
    final res = await _post(
      '/api/admin/user-profile-reviews/$id/approve',
      body: {if (note != null && note.trim().isNotEmpty) 'note': note.trim()},
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> rejectUserProfileReview(
    int id, {
    required String reason,
  }) async {
    final res = await _post(
      '/api/admin/user-profile-reviews/$id/reject',
      body: {'reason': reason.trim()},
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> aiAuditUserProfileReview(int id) async {
    final res = await _post(
      '/api/admin/user-profile-reviews/$id/ai-audit',
      body: const {},
    );
    return _map(jsonDecode(res.body));
  }

  Future<Map<String, dynamic>> batchUserProfileReviews({
    required List<int> ids,
    required String action,
    String? reason,
  }) async {
    final res = await _post(
      '/api/admin/user-profile-reviews/batch',
      body: {
        'ids': ids,
        'action': action,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return _map(jsonDecode(res.body));
  }

  String normalizeUrl(String? rawUrl) {
    if (rawUrl == null || rawUrl.trim().isEmpty) {
      return '';
    }
    final trimmed = rawUrl.trim();
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null && parsed.hasScheme) {
      return trimmed;
    }
    final base = Uri.parse(baseUrl);
    return base.resolve(trimmed).toString();
  }

  Future<String> fetchTextResource(String rawUrl) async {
    final fullUrl = normalizeUrl(rawUrl);
    if (fullUrl.isEmpty) {
      throw Exception('空的资源 URL');
    }
    final uri = Uri.parse(fullUrl);
    final client = createAdminHttpClient();
    try {
      final response = await client
          .get(uri, headers: _headers(false, json: false))
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('加载资源失败 (HTTP ${response.statusCode})');
      }
      return utf8.decode(response.bodyBytes, allowMalformed: true);
    } finally {
      client.close();
    }
  }

  Future<Uint8List> fetchBytesResource(String rawUrl) async {
    final fullUrl = normalizeUrl(rawUrl);
    if (fullUrl.isEmpty) {
      throw Exception('空的资源 URL');
    }
    final uri = Uri.parse(fullUrl);
    final client = createAdminHttpClient();
    try {
      final response = await client
          .get(uri, headers: _headers(false, json: false))
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('加载资源失败 (HTTP ${response.statusCode})');
      }
      return Uint8List.fromList(response.bodyBytes);
    } finally {
      client.close();
    }
  }

  // ==================== 广告管理 API ====================

  Future<List<AdItem>> listAds({
    String? keyword,
    bool? enabled,
    String? creativeType,
  }) async {
    final res = await _get(
      '/api/admin/ads',
      query: {
        if (keyword != null && keyword.trim().isNotEmpty)
          'keyword': keyword.trim(),
        if (enabled != null) 'enabled': enabled.toString(),
        if (creativeType != null && creativeType.trim().isNotEmpty)
          'creativeType': creativeType.trim(),
      },
    );
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map(
          (e) => AdItem.fromMap(_normalizeAdMap(Map<String, dynamic>.from(e))),
        )
        .toList();
  }

  Future<AdItem> createAd(Map<String, dynamic> payload) async {
    final res = await _post('/api/admin/ads', body: payload);
    return AdItem.fromMap(_normalizeAdMap(_map(jsonDecode(res.body))));
  }

  Future<AdItem> updateAd(int id, Map<String, dynamic> payload) async {
    final res = await _put('/api/admin/ads/$id', body: payload);
    return AdItem.fromMap(_normalizeAdMap(_map(jsonDecode(res.body))));
  }

  Future<void> deleteAd(int id) async {
    await _delete('/api/admin/ads/$id');
  }

  Future<List<AdPlacement>> listAdPlacements() async {
    final res = await _get('/api/admin/ads/placements');
    final decoded = jsonDecode(res.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map(
          (e) => AdPlacement.fromMap(
            _normalizePlacementMap(Map<String, dynamic>.from(e)),
          ),
        )
        .toList();
  }

  Future<AdPlacement> updateAdPlacement(
    String slotKey,
    Map<String, dynamic> payload,
  ) async {
    final res = await _put('/api/admin/ads/placements/$slotKey', body: payload);
    return AdPlacement.fromMap(
      _normalizePlacementMap(_map(jsonDecode(res.body))),
    );
  }

  Future<TextTemplateListResult> listTextTemplates({
    int page = 1,
    int pageSize = 24,
    String? keyword,
    String filter = 'all',
  }) async {
    final query = <String, String>{
      'page': page.toString(),
      'pageSize': pageSize.toString(),
      'filter': filter,
      if (keyword != null && keyword.trim().isNotEmpty)
        'keyword': keyword.trim(),
    };
    final res = await _get('/api/admin/text-templates', query: query);
    return TextTemplateListResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TextTemplateItem> getTextTemplate(int id) async {
    final res = await _get('/api/admin/text-templates/$id');
    return TextTemplateItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TextTemplateItem> createTextTemplate({
    required String name,
    String? slug,
    String? description,
    required String content,
  }) async {
    final res = await _post(
      '/api/admin/text-templates',
      body: {
        'name': name,
        if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        if (description != null) 'description': description.trim(),
        'content': content,
      },
    );
    return TextTemplateItem.fromMap(_map(jsonDecode(res.body)));
  }

  Future<TextTemplateUpdateResult> updateTextTemplate({
    required int id,
    required String name,
    String? slug,
    String? description,
    required String content,
  }) async {
    final res = await _put(
      '/api/admin/text-templates/$id',
      body: {
        'name': name,
        if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        if (description != null) 'description': description.trim(),
        'content': content,
      },
    );
    return TextTemplateUpdateResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<void> deleteTextTemplate(int id, {bool force = false}) async {
    await _delete(
      force
          ? '/api/admin/text-templates/$id?force=true'
          : '/api/admin/text-templates/$id',
    );
  }

  Future<TextTemplateScanResult> scanTextTemplates() async {
    final res = await _post('/api/admin/text-templates/scan', body: const {});
    return TextTemplateScanResult.fromMap(_map(jsonDecode(res.body)));
  }

  Future<({Uint8List bytes, String mimeType, String fileName})>
  downloadExternalImage(String imageUrl) async {
    final uri = Uri.parse(imageUrl.trim());
    if (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw Exception('仅支持 http/https 外链图片地址');
    }
    final client = createAdminHttpClient();
    try {
      final response = await client
          .get(
            uri,
            headers: const {
              'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
              'User-Agent':
                  'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) WindBlogAdmin/1.0',
            },
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('下载外链图片失败 (HTTP ${response.statusCode})');
      }
      final bytes = Uint8List.fromList(response.bodyBytes);
      if (bytes.isEmpty) {
        throw Exception('下载的图片内容为空');
      }
      final rawCt = (response.headers['content-type'] ?? '')
          .split(';')
          .first
          .trim()
          .toLowerCase();
      final mimeType = rawCt.startsWith('image/')
          ? rawCt
          : _inferImageMimeFromBytesOrPath(bytes, uri.path);
      final ext = _extensionForImageMime(mimeType);
      String baseName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last.trim()
          : '';
      baseName = baseName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      if (baseName.isEmpty || !baseName.contains('.')) {
        baseName = 'ad_banner_${DateTime.now().millisecondsSinceEpoch}.$ext';
      }
      return (bytes: bytes, mimeType: mimeType, fileName: baseName);
    } finally {
      client.close();
    }
  }

  String _inferImageMimeFromBytesOrPath(Uint8List bytes, String path) {
    if (bytes.length >= 4) {
      if (bytes[0] == 0x89 &&
          bytes[1] == 0x50 &&
          bytes[2] == 0x4E &&
          bytes[3] == 0x47) {
        return 'image/png';
      }
      if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
        return 'image/jpeg';
      }
      if (bytes[0] == 0x47 && bytes[1] == 0x49 && bytes[2] == 0x46) {
        return 'image/gif';
      }
      if (bytes.length >= 12 &&
          bytes[0] == 0x52 &&
          bytes[1] == 0x49 &&
          bytes[2] == 0x46 &&
          bytes[3] == 0x46 &&
          bytes[8] == 0x57 &&
          bytes[9] == 0x45 &&
          bytes[10] == 0x42 &&
          bytes[11] == 0x50) {
        return 'image/webp';
      }
    }
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.svg')) return 'image/svg+xml';
    if (lower.endsWith('.avif')) return 'image/avif';
    return 'image/png';
  }

  String _extensionForImageMime(String mime) {
    return switch (mime) {
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'image/svg+xml' => 'svg',
      'image/avif' => 'avif',
      _ => 'png',
    };
  }

  Map<String, dynamic> _normalizeAdMap(Map<String, dynamic> raw) {
    final normalized = Map<String, dynamic>.from(raw);
    final img = normalized['imageUrl']?.toString();
    if (img != null && img.isNotEmpty) {
      normalized['imageUrl'] = normalizeUrl(img);
    }
    return normalized;
  }

  Map<String, dynamic> _normalizePlacementMap(Map<String, dynamic> raw) {
    final normalized = Map<String, dynamic>.from(raw);
    if (normalized['items'] is List) {
      normalized['items'] = (normalized['items'] as List).map((item) {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final img = m['adImageUrl']?.toString();
          if (img != null && img.isNotEmpty) {
            m['adImageUrl'] = normalizeUrl(img);
          }
          return m;
        }
        return item;
      }).toList();
    }
    return normalized;
  }
}

class InstallationRequiredException implements Exception {
  InstallationRequiredException(this.message);

  final String message;

  @override
  String toString() => message;
}

class UnauthorizedException implements Exception {
  UnauthorizedException(this.message);
  final String message;
  @override
  String toString() => message;
}

class StepUpRequiredException implements Exception {
  StepUpRequiredException(this.message);
  final String message;
  @override
  String toString() => message;
}
