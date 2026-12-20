import 'package:flutter_test/flutter_test.dart';
import 'package:windblog_admin_flutter/main.dart';

void main() {
  group('AdPromoParser', () {
    test('parses HTML anchor + img banner snippet', () {
      const raw =
          '<a href="https://z-pay.cn/?uid=22048"><img src="https://z-pay.cn/member/images/banner1.png"></a>';
      final parsed = AdPromoParser.parse(raw);
      expect(parsed.targetUrl, 'https://z-pay.cn/?uid=22048');
      expect(parsed.imageUrl, 'https://z-pay.cn/member/images/banner1.png');
      expect(parsed.creativeType, 'IMAGE');
      expect(parsed.title, isNotEmpty);
    });

    test('parses plain promotional copy with URL', () {
      const raw =
          '解决个人收款痛点，是个人站长收款的最佳解决方案；正规商户渠道，100%支付成功率，安全合法；点击链接直达：https://z-pay.cn/?uid=22048';
      final parsed = AdPromoParser.parse(raw);
      expect(parsed.targetUrl, 'https://z-pay.cn/?uid=22048');
      expect(parsed.imageUrl, isEmpty);
      expect(parsed.creativeType, 'TEXT_CARD');
      expect(parsed.title, contains('解决个人收款痛点'));
      expect(parsed.description, contains('100%支付成功率'));
      expect(parsed.description, isNot(contains('https://z-pay.cn/?uid=22048')));
    });

    test('parses conversational copy with quoted brand name', () {
      const raw =
          '有没有个人站长可以用的支付接口？可以看一下「ZPAY支付」哦，费率低至0.8%，平台特色：无需营业执照，个人站长也可以无忧收款；资金即时到账，保障您的资金安全；点击链接直达：https://z-pay.cn/?uid=22048';
      final parsed = AdPromoParser.parse(raw);
      expect(parsed.targetUrl, 'https://z-pay.cn/?uid=22048');
      expect(parsed.title, 'ZPAY支付');
      expect(parsed.creativeType, 'TEXT_CARD');
      expect(parsed.description, contains('费率低至0.8%'));
    });

    test('decodes valid base64 image data URL', () {
      const dataUrl =
          'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
      expect(AdPromoParser.isBase64ImageDataUrl(dataUrl), isTrue);
      final decoded = AdPromoParser.decodeBase64ImageDataUrl(dataUrl);
      expect(decoded, isNotNull);
      expect(decoded!.mimeType, 'image/png');
      expect(decoded.fileName, endsWith('.png'));
      expect(decoded.bytes.isNotEmpty, isTrue);
    });
  });
}
