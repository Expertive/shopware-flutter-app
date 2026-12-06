import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_shop_app/core/services/storefront_session_service.dart';

void main() {
  final service = StorefrontSessionService.instance;

  group('StorefrontSessionService.isAllowedStorefrontOrigin', () {
    const httpsBase = 'https://example.com/';
    const httpBase = 'http://example.com/';

    test('accepts matching host, uppercase host, and explicit standard port',
        () {
      expect(
        service.isAllowedStorefrontOrigin(
          'https://example.com/account/login',
          baseUrl: httpsBase,
        ),
        isTrue,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'https://EXAMPLE.COM:443/account/login',
          baseUrl: httpsBase,
        ),
        isTrue,
      );
    });

    test('permits http -> https upgrade on port 443 and blocks https -> http downgrade',
        () {
      expect(
        service.isAllowedStorefrontOrigin(
          'https://example.com/account/login',
          baseUrl: httpBase,
        ),
        isTrue,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'https://example.com:8443/account/login',
          baseUrl: httpBase,
        ),
        isFalse,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'http://example.com/account/login',
          baseUrl: httpsBase,
        ),
        isFalse,
      );
    });

    test('rejects foreign hosts, suffix spoofing, custom ports, and non-HTTP schemes',
        () {
      const candidates = [
        'https://attacker.org/account/login',
        'https://evil-example.com/account/login',
        'https://example.com.attacker.org/account/login',
        'https://sub.example.com/account/login',
        'https://example.com:8443/account/login',
        'javascript:alert(1)',
        'file:///etc/passwd',
        'data:text/html,<h1>login</h1>',
        '',
        'not a url',
      ];

      for (final url in candidates) {
        expect(
          service.isAllowedStorefrontOrigin(url, baseUrl: httpsBase),
          isFalse,
          reason: 'Expected rejection for $url',
        );
      }
    });
  });

  group('StorefrontSessionService.escapeJs', () {
    test('escapes backslashes, quotes, newlines, NUL, and U+2028/U+2029', () {
      const input = "a\\b'c\"d\ne\rf\u2028g\u2029h\x00i";
      final escaped = service.escapeJs(input);

      expect(escaped, r'''a\\b\'c\"d\ne\rf\u2028g\u2029h\x00i''');
    });

    test('prevents breakout from single-quoted JS string literals', () {
      const payload = "'); alert(\"pwn\");\u2028\u2029//";
      final escaped = service.escapeJs(payload);

      expect(escaped, isNot(contains('\u2028')));
      expect(escaped, isNot(contains('\u2029')));
      expect(escaped, isNot(contains('\n')));
      expect(escaped, isNot(contains('\r')));
      expect(escaped.startsWith(r"\');"), isTrue);
    });
  });
}
