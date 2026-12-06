import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_shop_app/core/api_client.dart';
import 'package:flutter_shop_app/core/config/app_config.dart';
import 'package:flutter_shop_app/core/services/shopware_api.dart';
import 'package:flutter_shop_app/core/storage.dart';

import 'helpers/fake_http_adapter.dart';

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
    ShopwareApi().bootstrapClientFactory = null;
  });

  tearDown(() {
    ApiClient.instance.dio.httpClientAdapter = originalAdapter;
    ShopwareApi().bootstrapClientFactory = null;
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

  group('ShopwareApi.bootstrapAccessKey', () {
    setUp(() {
      AppConfig.update(
        newBaseUrl: 'https://shop.example.com/',
        newSalesChannelId: '018f0000000000000000000000000001',
        newMobileAppSecret: 'secret-xyz',
      );
      AppConfig.salesChannelAccessKey = '';
      ApiClient.instance.dio.options.headers.remove('sw-access-key');
    });

    test('returns false without network calls when credentials are incomplete',
        () async {
      AppConfig.mobileSalesChannelId = '';
      var callCount = 0;
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
          callCount++;
          return jsonResponse({'accessKey': 'unused'});
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isFalse);
      expect(callCount, 0);

      AppConfig.mobileSalesChannelId = '018f0000000000000000000000000001';
      AppConfig.mobileAppSecret = '';

      final okNoSecret =
          await ShopwareApi().bootstrapAccessKey(client: mockDio);
      expect(okNoSecret, isFalse);
      expect(callCount, 0);
    });

    test(
        'succeeds with 200 flat {salesChannelId, accessKey} on /store-api/flutter/bootstrap and sends secret only in header',
        () async {
      final requestedPaths = <String>[];
      RequestOptions? capturedOptions;

      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          capturedOptions = options;
          return jsonResponse({
            'salesChannelId': '018f0000000000000000000000000001',
            'accessKey': 'SWSC_FLAT_KEY',
          });
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isTrue);
      expect(requestedPaths, ['/store-api/flutter/bootstrap']);
      expect(
        capturedOptions?.queryParameters['salesChannelId'],
        '018f0000000000000000000000000001',
      );
      expect(capturedOptions?.queryParameters.containsKey('secret'), isFalse);
      expect(
        capturedOptions?.queryParameters.containsKey('appSecret'),
        isFalse,
      );
      expect(
        capturedOptions?.headers['X-Flutter-App-Secret'],
        'secret-xyz',
      );
      expect(AppConfig.salesChannelAccessKey, 'SWSC_FLAT_KEY');
      expect(
        ApiClient.instance.dio.options.headers['sw-access-key'],
        'SWSC_FLAT_KEY',
      );
    });

    test('succeeds with 200 nested {data: {accessKey}} wrapper', () async {
      final requestedPaths = <String>[];
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          return jsonResponse({
            'data': {'accessKey': 'SWSC_NESTED_KEY'},
          });
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isTrue);
      expect(requestedPaths, ['/store-api/flutter/bootstrap']);
      expect(AppConfig.salesChannelAccessKey, 'SWSC_NESTED_KEY');
    });

    test('falls back to /flutter/bootstrap on 404', () async {
      final requestedPaths = <String>[];
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          if (options.path == '/store-api/flutter/bootstrap') {
            return jsonResponse({'error': 'Not found'}, statusCode: 404);
          }
          return jsonResponse({'accessKey': 'SWSC_LEGACY_KEY'});
        });

      final ok = await ShopwareApi().bootstrapAccessKey(client: mockDio);

      expect(ok, isTrue);
      expect(requestedPaths, [
        '/store-api/flutter/bootstrap',
        '/flutter/bootstrap',
      ]);
      expect(AppConfig.salesChannelAccessKey, 'SWSC_LEGACY_KEY');
    });

    test('throws BootstrapException(404) when both bootstrap routes return 404',
        () async {
      final requestedPaths = <String>[];
      final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
        ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
          requestedPaths.add(options.path);
          return jsonResponse({'error': 'Channel missing'}, statusCode: 404);
        });

      await expectLater(
        () => ShopwareApi().bootstrapAccessKey(client: mockDio),
        throwsA(
          isA<BootstrapException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', contains('Channel missing')),
        ),
      );

      expect(requestedPaths, [
        '/store-api/flutter/bootstrap',
        '/flutter/bootstrap',
      ]);
    });

    for (final status in [400, 403, 429]) {
      test(
          'throws BootstrapException($status) WITHOUT retrying /flutter/bootstrap',
          () async {
        final requestedPaths = <String>[];
        final mockDio = Dio(BaseOptions(baseUrl: AppConfig.baseUrl))
          ..httpClientAdapter = FakeHttpClientAdapter((options, _, __) async {
            requestedPaths.add(options.path);
            return jsonResponse(
              {
                'errors': [
                  {'detail': 'Rejected $status'}
                ],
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

  group('ShopwareApi.getLayout', () {
    test('omits _t and languageId query params while sending sw-language-id header',
        () async {
      await TokenStorage.instance.saveLanguageId('lang-de-123');
      Uri? capturedUri;
      Map<String, dynamic>? capturedHeaders;

      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (options, _, __) async {
          capturedUri = options.uri;
          capturedHeaders = Map<String, dynamic>.from(options.headers);
          return jsonResponse({
            'type': 'SingleChildScrollView',
            'child': {
              'type': 'Column',
              'children': [
                {'type': 'Text', 'data': 'Welcome'},
              ],
            },
          });
        },
      );

      final result = await ShopwareApi().getLayout('home-page-1');

      expect(result['type'], 'SingleChildScrollView');
      expect((result['child'] as Map)['type'], 'Column');
      expect(capturedUri?.path, endsWith('/store-api/flutter/layout/home-page-1'));
      expect(capturedUri?.queryParameters, isEmpty);
      expect(capturedHeaders?['sw-language-id'], 'lang-de-123');
    });

    test('parses JSON string payload and returns empty map on 404', () async {
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (_, __, ___) async => textResponse('{"type":"Container","height":0}'),
      );

      final parsed = await ShopwareApi().getLayout('page-str');
      expect(parsed['type'], 'Container');
      expect(parsed['height'], 0);

      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (_, __, ___) async => jsonResponse({'error': 'Not found'}, statusCode: 404),
      );

      final empty = await ShopwareApi().getLayout('missing-page');
      expect(empty, isEmpty);
    });
  });

  group('ShopwareApi.getFlutterConfig & session preservation', () {
    test(
        'preserves sw-context-token, sw-language-id, sw-currency-id, and app-locale-tag across config updates',
        () async {
      await TokenStorage.instance.saveContextToken('user-ctx-token-abc');
      await TokenStorage.instance.saveLanguageId('lang-tr-1');
      await TokenStorage.instance.saveCurrencyId('curr-try-2');
      await TokenStorage.instance.saveLocaleTag('tr-TR');

      AppConfig.update(
        newBaseUrl: 'https://shop.example.com/',
        newPrimaryColorHex: '#1976D2',
      );
      AppConfig.appName = 'Old App';
      AppConfig.defaultHomePageId = 'old-home';

      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (options, _, __) async {
          expect(options.path, '/store-api/flutter/config');
          return jsonResponse({
            'appName': 'Updated Shop Brand',
            'apiBaseUrl': 'https://localhost:8000/',
            'primaryColor': '#0D47A1',
            'logoUrl': 'https://shop.example.com/media/logo.png',
            'pages': {'home': 'new-home-id'},
          });
        },
      );

      final config = await ShopwareApi().getFlutterConfig(forceRefresh: true);

      expect(config['appName'], 'Updated Shop Brand');
      expect(config['apiBaseUrl'], 'https://shop.example.com/');
      expect(AppConfig.baseUrl, 'https://shop.example.com/');
      expect(AppConfig.appName, 'Updated Shop Brand');
      expect(AppConfig.defaultHomePageId, 'new-home-id');
      expect(AppConfig.primaryColorHex, '#0D47A1');
      expect(AppConfig.logoUrl, 'https://shop.example.com/media/logo.png');

      expect(await TokenStorage.instance.loadContextToken(), 'user-ctx-token-abc');
      expect(await TokenStorage.instance.loadLanguageId(), 'lang-tr-1');
      expect(await TokenStorage.instance.loadCurrencyId(), 'curr-try-2');
      expect(await TokenStorage.instance.loadLocaleTag(), 'tr-TR');
    });
  });

  group('ShopwareApi.getProductsFromStream', () {
    test('returns empty list cleanly for empty stream {products: [], total: 0}',
        () async {
      Uri? capturedUri;
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (options, _, __) async {
          capturedUri = options.uri;
          return jsonResponse({'products': <dynamic>[], 'total': 0});
        },
      );

      final items =
          await ShopwareApi().getProductsFromStream('stream-empty-1', limit: 12);

      expect(items, isEmpty);
      expect(
        capturedUri?.path,
        endsWith('/store-api/flutter/products/stream/stream-empty-1'),
      );
      expect(capturedUri?.queryParameters['limit'], '12');
    });

    test('parses valid stream products and skips malformed entries', () async {
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (_, __, ___) async => jsonResponse({
          'products': [
            {
              'id': 'p-1',
              'name': 'Unpriced Pour-Over',
              'price': {'gross': null, 'net': null},
              'imageUrl': null,
            },
            'not-a-map',
            42,
          ],
          'total': 1,
        }),
      );

      final items = await ShopwareApi().getProductsFromStream('stream-1');

      expect(items, hasLength(1));
      expect(items.first['id'], 'p-1');
      expect(items.first['name'], 'Unpriced Pour-Over');
    });

    test('returns empty list on HTTP failure', () async {
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (_, __, ___) async => jsonResponse({'error': 'Server error'}, statusCode: 500),
      );

      final items = await ShopwareApi().getProductsFromStream('stream-err');
      expect(items, isEmpty);
    });
  });

  group('ShopwareApi.getSalesChannelContext', () {
    test('updates AppConfig.currencyIsoCode from context response', () async {
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (options, _, __) async {
          expect(options.path, '/store-api/context');
          return jsonResponse({
            'token': 'ctx-fresh-1',
            'currency': {'id': 'curr-1', 'isoCode': 'CHF'},
          });
        },
      );

      final ctx = await ShopwareApi().getSalesChannelContext();

      expect(ctx['token'], 'ctx-fresh-1');
      expect(AppConfig.currencyIsoCode, 'CHF');
      expect(await TokenStorage.instance.loadContextToken(), 'ctx-fresh-1');
    });
  });
}
