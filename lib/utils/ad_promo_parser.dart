part of 'package:windblog_admin_flutter/main.dart';

class ParsedAdPromo {
  const ParsedAdPromo({
    required this.title,
    required this.description,
    required this.targetUrl,
    required this.imageUrl,
    required this.creativeType,
    required this.ctaText,
  });

  final String title;
  final String description;
  final String targetUrl;
  final String imageUrl;
  final String creativeType;
  final String ctaText;
}

class DecodedDataUrlImage {
  const DecodedDataUrlImage({
    required this.bytes,
    required this.mimeType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String mimeType;
  final String fileName;
}

class AdPromoParser {
  static final RegExp _hrefRegex = RegExp(
    r'''href\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>]+))''',
    caseSensitive: false,
  );
  static final RegExp _imgSrcRegex = RegExp(
    r'''<img\b[^>]*\bsrc\s*=\s*(?:"([^"]+)"|'([^']+)'|([^\s>]+))''',
    caseSensitive: false,
  );
  static final RegExp _imgAltRegex = RegExp(
    r'''<img\b[^>]*\balt\s*=\s*(?:"([^"]*)"|'([^']*)')''',
    caseSensitive: false,
  );
  static final RegExp _mdImageRegex = RegExp(r'!\[([^\]]*)\]\((https?://[^\s)]+)\)');
  static final RegExp _mdLinkRegex = RegExp(r'\[([^\]]+)\]\((https?://[^\s)]+)\)');
  static final RegExp _urlRegex = RegExp(r'''https?://[^\s"'<>）)】\]，。；;]+''');
  static final RegExp _quotedBrandRegex = RegExp(r'[「【《]([^」】》]{2,28})[」】》]');
  static final RegExp _dataUrlRegex = RegExp(
    r'^data:(image/[a-zA-Z0-9.+-]+);base64,([A-Za-z0-9+/=\s]+)$',
    caseSensitive: false,
  );

  static ParsedAdPromo parse(String rawInput) {
    final input = rawInput.trim();
    if (input.isEmpty) {
      return const ParsedAdPromo(
        title: '',
        description: '',
        targetUrl: '',
        imageUrl: '',
        creativeType: 'TEXT_CARD',
        ctaText: '立即查看',
      );
    }

    String targetUrl = '';
    String imageUrl = '';
    String title = '';

    // 1. HTML <a> & <img>
    final hrefMatch = _hrefRegex.firstMatch(input);
    if (hrefMatch != null) {
      targetUrl = (hrefMatch.group(1) ?? hrefMatch.group(2) ?? hrefMatch.group(3) ?? '').trim();
    }
    final imgMatch = _imgSrcRegex.firstMatch(input);
    if (imgMatch != null) {
      imageUrl = (imgMatch.group(1) ?? imgMatch.group(2) ?? imgMatch.group(3) ?? '').trim();
    }
    final altMatch = _imgAltRegex.firstMatch(input);
    if (altMatch != null) {
      title = (altMatch.group(1) ?? altMatch.group(2) ?? '').trim();
    }

    // 2. Markdown image & link
    if (imageUrl.isEmpty) {
      final mdImg = _mdImageRegex.firstMatch(input);
      if (mdImg != null) {
        if (title.isEmpty) title = (mdImg.group(1) ?? '').trim();
        imageUrl = (mdImg.group(2) ?? '').trim();
      }
    }
    if (targetUrl.isEmpty) {
      final mdLink = _mdLinkRegex.firstMatch(input);
      if (mdLink != null) {
        if (title.isEmpty) title = (mdLink.group(1) ?? '').trim();
        targetUrl = (mdLink.group(2) ?? '').trim();
      }
    }

    // 3. Fallback: scan plain URLs
    final urls = _urlRegex.allMatches(input).map((m) => _cleanUrl(m.group(0) ?? '')).where((u) => u.isNotEmpty).toList();
    for (final url in urls) {
      if (imageUrl.isEmpty && _looksLikeImageUrl(url)) {
        imageUrl = url;
      } else if (targetUrl.isEmpty && url != imageUrl) {
        targetUrl = url;
      }
    }
    if (targetUrl.isEmpty && urls.isNotEmpty) {
      targetUrl = urls.first;
    }

    // 4. Clean visible text for title & description
    var plainText = input
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(_mdImageRegex, ' ')
        .replaceAllMapped(_mdLinkRegex, (m) => m.group(1) ?? '')
        .replaceAll(RegExp(r'(点击链接直达|直达链接|推广链接|访问地址|立即体验|传送门)[：:\s]*https?://\S+'), '')
        .replaceAll(_urlRegex, '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    plainText = plainText.replaceAll(RegExp(r'^[；;，,。:：\s]+|[；;，,:：\s]+$'), '').trim();

    // 5. Extract title if still empty
    if (title.isEmpty && plainText.isNotEmpty) {
      final brandMatch = _quotedBrandRegex.firstMatch(plainText);
      if (brandMatch != null) {
        title = brandMatch.group(1)!.trim();
      } else {
        final clauses = plainText
            .split(RegExp(r'[；;。\n！？!?]'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();
        if (clauses.isNotEmpty) {
          final first = clauses.first;
          title = first.length <= 36 ? first : '${first.substring(0, 34)}...';
        }
      }
    }
    if (title.isEmpty && targetUrl.isNotEmpty) {
      final host = Uri.tryParse(targetUrl)?.host ?? '';
      if (host.isNotEmpty) {
        title = '$host 推广';
      }
    }

    // 6. Determine creativeType
    final String creativeType;
    if (imageUrl.isNotEmpty && plainText.isEmpty) {
      creativeType = 'IMAGE';
    } else if (imageUrl.isNotEmpty && plainText.isNotEmpty) {
      creativeType = 'HYBRID';
    } else {
      creativeType = 'TEXT_CARD';
    }

    return ParsedAdPromo(
      title: title,
      description: plainText,
      targetUrl: targetUrl,
      imageUrl: imageUrl,
      creativeType: creativeType,
      ctaText: '立即查看',
    );
  }

  static bool isBase64ImageDataUrl(String raw) {
    return _dataUrlRegex.hasMatch(raw.trim());
  }

  static DecodedDataUrlImage? decodeBase64ImageDataUrl(String raw) {
    final trimmed = raw.trim();
    final match = _dataUrlRegex.firstMatch(trimmed);
    if (match == null) return null;
    final mimeType = match.group(1)!.toLowerCase();
    final b64Payload = match.group(2)!.replaceAll(RegExp(r'\s+'), '');
    final Uint8List bytes;
    try {
      bytes = base64Decode(b64Payload);
    } catch (_) {
      return null;
    }
    if (bytes.isEmpty) return null;
    final ext = switch (mimeType) {
      'image/jpeg' || 'image/jpg' => 'jpg',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'image/svg+xml' => 'svg',
      'image/avif' => 'avif',
      _ => 'png',
    };
    return DecodedDataUrlImage(
      bytes: bytes,
      mimeType: mimeType,
      fileName: 'ad_poster_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
  }

  static String _cleanUrl(String raw) {
    return raw.trim().replaceAll(RegExp(r'[.,;!?，。；！？）)】\]]+$'), '');
  }

  static bool _looksLikeImageUrl(String url) {
    final lower = url.toLowerCase().split('?').first;
    return lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.avif') ||
        lower.endsWith('.svg');
  }
}
