import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_shop_app/core/api_client.dart';
import 'package:flutter_shop_app/core/config/app_config.dart';
import 'package:flutter_shop_app/core/models/product.dart';
import 'package:flutter_shop_app/core/services/dynamic_layout_service.dart';
import 'package:flutter_shop_app/core/services/shopware_api.dart';
import 'package:flutter_shop_app/core/services/storefront_session_service.dart';
import 'package:flutter_shop_app/core/storage.dart';
import 'package:flutter_shop_app/widgets/category_tile.dart';
import 'package:flutter_shop_app/widgets/product_card.dart';
import 'package:flutter_shop_app/widgets/product_slider.dart';

typedef _AdapterHandler = Future<ResponseBody> Function(
  RequestOptions options,
  Stream<Uint8List>? requestStream,
  Future<void>? cancelFuture,
);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this._handler);

  final _AdapterHandler _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options, requestStream, cancelFuture);

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Object body, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;
  late String savedBaseUrl;
  late String savedSalesChannelId;
  late String savedSecret;
  late String savedAccessKey;
  late String savedAppName;
  late String savedHomePageId;
  late String? savedLogoUrl;
  late String? savedCurrencyIsoCode;
  late String savedPrimaryColorHex;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    originalAdapter = ApiClient.instance.dio.httpClientAdapter;
    savedBaseUrl = AppConfig.baseUrl;
    savedSalesChannelId = AppConfig.mobileSalesChannelId;
    savedSecret = AppConfig.mobileAppSecret;
    savedAccessKey = AppConfig.salesChannelAccessKey;
    savedAppName = AppConfig.appName;
    savedHomePageId = AppConfig.defaultHomePageId;
    savedLogoUrl = AppConfig.logoUrl;
    savedCurrencyIsoCode = AppConfig.currencyIsoCode;
    savedPrimaryColorHex = AppConfig.primaryColorHex;
  });

  tearDown(() {
    ApiClient.instance.dio.httpClientAdapter = originalAdapter;
    AppConfig.update(
      newBaseUrl: savedBaseUrl,
      newSalesChannelId: savedSalesChannelId,
      newMobileAppSecret: savedSecret,
      newPrimaryColorHex: savedPrimaryColorHex,
    );
    AppConfig.salesChannelAccessKey = savedAccessKey;
    AppConfig.appName = savedAppName;
    AppConfig.defaultHomePageId = savedHomePageId;
    AppConfig.logoUrl = savedLogoUrl;
    AppConfig.currencyIsoCode = savedCurrencyIsoCode;
  });

  group('P0 #1 - ShopwareApi.getLayout', () {
    test('omits cache-busting _t and languageId query parameters', () async {
      await TokenStorage.instance.saveLanguageId('lang-de-1');

      Uri? capturedUri;
      Map<String, dynamic>? capturedHeaders;

      ApiClient.instance.dio.httpClientAdapter = _FakeHttpClientAdapter(
        (options, _, __) async {
          capturedUri = options.uri;
          capturedHeaders = Map<String, dynamic>.from(options.headers);
          return _jsonResponse({'type': 'Container', 'child': null});
        },
      );

      final layout = await ShopwareApi().getLayout('page-123');

      expect(layout['type'], 'Container');
      expect(capturedUri, isNotNull);
      expect(capturedUri!.path, endsWith('/store-api/flutter/layout/page-123'));
      expect(capturedUri!.queryParameters.containsKey('_t'), isFalse);
      expect(capturedUri!.queryParameters.containsKey('languageId'), isFalse);
      expect(capturedUri!.queryParameters, isEmpty);
      expect(capturedHeaders?['sw-language-id'], 'lang-de-1');
    });
  });

  group('Bootstrap fallback - ShopwareApi.bootstrapAccessKey', () {
    setUp(() {
      AppConfig.update(
        newBaseUrl: 'https://shop.example.com/',
        newSalesChannelId: '018f0000000000000000000000000001',
        newMobileAppSecret: 'test-secret',
      );
      AppConfig.salesChannelAccessKey = '';
    });

    test('falls back to /flutter/bootstrap only on 404', () async {
      final requestedPaths = <String>[];
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = _FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          expect(options.headers['X-Flutter-App-Secret'], 'test-secret');
          if (options.path == '/store-api/flutter/bootstrap') {
            return _jsonResponse({'error': 'Not found'}, statusCode: 404);
          }
          return _jsonResponse({'accessKey': 'SWSC_FALLBACK_KEY'});
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isTrue);
      expect(requestedPaths, [
        '/store-api/flutter/bootstrap',
        '/flutter/bootstrap',
      ]);
      expect(AppConfig.salesChannelAccessKey, 'SWSC_FALLBACK_KEY');
    });

    test('falls back to /flutter/bootstrap on connection error', () async {
      final requestedPaths = <String>[];
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = _FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          if (options.path == '/store-api/flutter/bootstrap') {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
              error: 'Socket failure',
            );
          }
          return _jsonResponse({'accessKey': 'SWSC_CONN_FALLBACK'});
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isTrue);
      expect(requestedPaths, [
        '/store-api/flutter/bootstrap',
        '/flutter/bootstrap',
      ]);
      expect(AppConfig.salesChannelAccessKey, 'SWSC_CONN_FALLBACK');
    });

    for (final status in [400, 403, 429]) {
      test('does not retry on HTTP $status and throws BootstrapException',
          () async {
        final requestedPaths = <String>[];
        final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
          ..httpClientAdapter = _FakeHttpClientAdapter((options, _, __) async {
            requestedPaths.add(options.path);
            return _jsonResponse(
              {
                'errors': [
                  {'detail': 'Rejected $status'}
                ]
              },
              statusCode: status,
            );
          });

        await expectLater(
          () => ShopwareApi().bootstrapAccessKey(client: mockDio),
          throwsA(
            isA<BootstrapException>()
                .having((e) => e.statusCode, 'statusCode', status)
                .having((e) => e.message, 'message', contains('$status')),
          ),
        );

        expect(requestedPaths, ['/store-api/flutter/bootstrap']);
      });
    }
  });

  group('P0 #2 - DynamicLayoutService GridView and CategoryList', () {
    testWidgets('renders GridView block with ProductCard children',
        (tester) async {
      AppConfig.currencyIsoCode = 'EUR';
      final json = {
        'type': 'GridView',
        'crossAxisCount': 2,
        'mainAxisSpacing': 8.0,
        'crossAxisSpacing': 8.0,
        'childAspectRatio': 0.75,
        'children': [
          {
            'type': 'ProductCard',
            'product': {
              'id': 'prod-1',
              'name': 'Espresso Grinder',
              'description': 'Steel burrs',
              'price': {'gross': 149.9, 'net': 125.97},
              'imageUrl': null,
              'available': true,
            },
          },
          {
            'type': 'ProductCard',
            'product': {
              'id': 'prod-2',
              'name': 'Unpriced Sample',
              'description': '',
              'price': {'gross': null, 'net': null},
              'imageUrl': null,
              'available': true,
            },
          },
        ],
      };

      final widget = DynamicLayoutService().buildChildForTest(json);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: widget),
          ),
        ),
      );

      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(ProductCard), findsNWidgets(2));
      expect(find.text('Espresso Grinder'), findsOneWidget);
      expect(find.text('Unpriced Sample'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
    });

    testWidgets('renders CategoryList block with nullable imageUrl categories',
        (tester) async {
      final json = {
        'type': 'CategoryList',
        'categories': [
          {
            'id': 'cat-1',
            'name': 'Coffee Beans',
            'description': 'Fresh roast',
            'imageUrl': null,
            'parentId': 'root',
          },
          {
            'id': 'cat-2',
            'name': 'Accessories',
            'description': '',
            'imageUrl': null,
            'parentId': 'root',
          },
        ],
      };

      final widget = DynamicLayoutService().buildChildForTest(json);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: widget),
          ),
        ),
      );

      expect(find.byType(CategoryTile), findsNWidgets(2));
      expect(find.text('Coffee Beans'), findsOneWidget);
      expect(find.text('Accessories'), findsOneWidget);
    });
  });

  group('P0 #3 & #4 - Product.fromJson and ProductSlider', () {
    test('parses plugin product with top-level imageUrl and null price', () {
      final product = Product.fromJson({
        'id': 'p-1',
        'name': 'Plugin Product',
        'description': '<p>Clean &amp; fast</p>',
        'price': {'gross': null, 'net': null},
        'imageUrl': 'https://shop.example.com/media/p1.png',
        'available': true,
      });

      expect(product.id, 'p-1');
      expect(product.imageUrl, 'https://shop.example.com/media/p1.png');
      expect(product.price, isNull);
    });

    test('handles null cover.media.url, List price, and Map categories', () {
      final product = Product.fromJson({
        'id': 'p-2',
        'name': 'Core Product',
        'cover': {
          'media': {'url': null},
        },
        'price': [
          {'gross': 29.95, 'net': 25.17},
        ],
        'categories': [
          {'id': 'cat-map-1', 'name': 'Clothing'},
          'cat-str-2',
        ],
      });

      expect(product.imageUrl, isNull);
      expect(product.price, 29.95);
      expect(product.categories, ['cat-map-1', 'cat-str-2']);
    });

    testWidgets(
        'ProductSlider shows "-" for unpriced products and formats priced currency without hardcoded €',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductSlider(
              currencyIsoCode: 'USD',
              products: [
                {
                  'id': 'p-unpriced',
                  'name': 'No Price Item',
                  'imageUrl': null,
                  'price': {'gross': null, 'net': null},
                },
                {
                  'id': 'p-priced',
                  'name': 'Dollar Coffee Mug',
                  'imageUrl': null,
                  'price': {'gross': 12.5},
                },
                'invalid-non-map-entry',
              ],
            ),
          ),
        ),
      );

      expect(find.text('No Price Item'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
      expect(find.textContaining('0.00'), findsNothing);
      expect(find.textContaining('€'), findsNothing);
      expect(find.text(r'$12.50'), findsOneWidget);
    });

    testWidgets('ProductSlider formats active USD price as \$12.50',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductSlider(
              currencyIsoCode: 'USD',
              products: [
                {
                  'id': 'p-priced',
                  'name': 'USD Item',
                  'imageUrl': null,
                  'price': {'gross': 12.5},
                },
              ],
            ),
          ),
        ),
      );

      expect(find.text(r'$12.50'), findsOneWidget);
    });
  });

  group('P0 #5 - Config refresh preserves user session & locale', () {
    test('getFlutterConfig keeps sw-context-token, language, currency, locale',
        () async {
      await TokenStorage.instance.saveContextToken('ctx-user-123');
      await TokenStorage.instance.saveLanguageId('lang-tr-456');
      await TokenStorage.instance.saveCurrencyId('curr-try-789');
      await TokenStorage.instance.saveLocaleTag('tr-TR');

      AppConfig.appName = 'Old App Name';
      AppConfig.defaultHomePageId = '';

      ApiClient.instance.dio.httpClientAdapter = _FakeHttpClientAdapter(
        (options, _, __) async {
          expect(options.path, '/store-api/flutter/config');
          return _jsonResponse({
            'appName': 'New Shop Name',
            'primaryColor': '#2E7D32',
            'pages': {'home': 'cms-home-999'},
          });
        },
      );

      final config = await ShopwareApi().getFlutterConfig(forceRefresh: true);

      expect(config['appName'], 'New Shop Name');
      expect(AppConfig.appName, 'New Shop Name');
      expect(AppConfig.defaultHomePageId, 'cms-home-999');
      expect(await TokenStorage.instance.loadContextToken(), 'ctx-user-123');
      expect(await TokenStorage.instance.loadLanguageId(), 'lang-tr-456');
      expect(await TokenStorage.instance.loadCurrencyId(), 'curr-try-789');
      expect(await TokenStorage.instance.loadLocaleTag(), 'tr-TR');
    });
  });

  group('P0 #6 - StorefrontSessionService origin check & JS escaping', () {
    final service = StorefrontSessionService.instance;

    test('validates storefront origin strictly', () {
      const httpsBase = 'https://shop.example.com/';
      const httpBase = 'http://shop.example.com/';

      expect(
        service.isAllowedStorefrontOrigin(
          'https://shop.example.com/account/login',
          baseUrl: httpsBase,
        ),
        isTrue,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'https://shop.example.com/account/login',
          baseUrl: httpBase,
        ),
        isTrue,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'https://evil.example.com/account/login',
          baseUrl: httpsBase,
        ),
        isFalse,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'https://notshop.example.com/account/login',
          baseUrl: httpsBase,
        ),
        isFalse,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'http://shop.example.com/account/login',
          baseUrl: httpsBase,
        ),
        isFalse,
      );
      expect(
        service.isAllowedStorefrontOrigin(
          'javascript:alert(1)',
          baseUrl: httpsBase,
        ),
        isFalse,
      );
    });

    test('escapeJs escapes quotes, backslashes, newlines, and U+2028/U+2029',
        () {
      const raw = "a\\b'c\"d\ne\rf\u2028g\u2029h";
      final escaped = service.escapeJs(raw);

      expect(
        escaped,
        r'''a\\b\'c\"d\ne\rf\u2028g\u2029h''',
      );
    });
  });
}
