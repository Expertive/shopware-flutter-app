import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_shop_app/core/api_client.dart';
import 'package:flutter_shop_app/core/config/app_config.dart';
import 'package:flutter_shop_app/core/services/shopware_api.dart';
import 'package:flutter_shop_app/core/storage.dart';
import 'package:flutter_shop_app/screens/connection_setup_screen.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String savedBaseUrl;
  late String savedSalesChannelId;
  late String savedSecret;
  late String savedAccessKey;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    savedBaseUrl = AppConfig.baseUrl;
    savedSalesChannelId = AppConfig.mobileSalesChannelId;
    savedSecret = AppConfig.mobileAppSecret;
    savedAccessKey = AppConfig.salesChannelAccessKey;
    ShopwareApi().bootstrapClientFactory = null;
  });

  tearDown(() {
    ShopwareApi().bootstrapClientFactory = null;
    AppConfig.update(
      newBaseUrl: savedBaseUrl,
      newSalesChannelId: savedSalesChannelId,
      newMobileAppSecret: savedSecret,
    );
    AppConfig.salesChannelAccessKey = savedAccessKey;
    ApiClient.instance.dio.options.headers.remove('sw-access-key');
  });

  Widget buildSubject({VoidCallback? onConnected}) {
    return MaterialApp(
      home: ConnectionSetupScreen(onConnected: onConnected),
    );
  }

  Future<void> fillValidForm(WidgetTester tester) async {
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'https://shop.example.com/');
    await tester.enterText(
      fields.at(1),
      '018f0000000000000000000000000001',
    );
    await tester.enterText(fields.at(2), 'super-secret-value');
    await tester.ensureVisible(find.text('Connect & save'));
  }

  group('ConnectionSetupScreen', () {
    testWidgets('renders all connection fields and toggles secret visibility',
        (tester) async {
      await tester.pumpWidget(buildSubject());

      expect(find.text('Shopware base URL'), findsOneWidget);
      expect(find.text('Sales channel ID'), findsOneWidget);
      expect(find.text('Mobile app secret'), findsOneWidget);
      expect(find.text('Connect & save'), findsOneWidget);

      final secretFieldBefore = tester.widget<TextField>(
        find.descendant(
          of: find.byType(TextFormField).at(2),
          matching: find.byType(TextField),
        ),
      );
      expect(secretFieldBefore.obscureText, isTrue);

      await tester.tap(find.byIcon(Icons.visibility));
      await tester.pump();

      final secretFieldAfter = tester.widget<TextField>(
        find.descendant(
          of: find.byType(TextFormField).at(2),
          matching: find.byType(TextField),
        ),
      );
      expect(secretFieldAfter.obscureText, isFalse);
    });

    testWidgets('validates invalid URL and non-hex sales channel ID locally',
        (tester) async {
      var httpCalls = 0;
      ShopwareApi().bootstrapClientFactory = (options) => Dio(options)
        ..httpClientAdapter = FakeHttpClientAdapter((_, __, ___) async {
          httpCalls++;
          return jsonResponse({'accessKey': 'unused'});
        });

      await tester.pumpWidget(buildSubject());

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'not-a-valid-url');
      await tester.enterText(fields.at(1), 'bad-id');
      await tester.enterText(fields.at(2), '');
      await tester.ensureVisible(find.text('Connect & save'));
      await tester.tap(find.text('Connect & save'));
      await tester.pump();

      expect(find.text('Enter a valid URL'), findsOneWidget);
      expect(find.text('Must be a 32-character hex ID'), findsOneWidget);
      expect(find.text('Required'), findsOneWidget);
      expect(httpCalls, 0);
    });

    for (final status in [403, 429]) {
      testWidgets(
          'shows HTTP $status error without retrying /flutter/bootstrap on failure',
          (tester) async {
        final requestedPaths = <String>[];
        var connectedCalled = false;

        ShopwareApi().bootstrapClientFactory = (options) => Dio(options)
          ..httpClientAdapter = FakeHttpClientAdapter((req, _, __) async {
            requestedPaths.add(req.path);
            return jsonResponse(
              {
                'errors': [
                  {'detail': 'Server rejected $status'}
                ],
              },
              statusCode: status,
            );
          });

        await tester.pumpWidget(
          buildSubject(onConnected: () => connectedCalled = true),
        );
        await fillValidForm(tester);
        await tester.tap(find.text('Connect & save'));
        await tester.pumpAndSettle();

        expect(requestedPaths, ['/store-api/flutter/bootstrap']);
        expect(connectedCalled, isFalse);
        expect(find.textContaining('HTTP $status'), findsOneWidget);
        expect(find.textContaining('Server rejected $status'), findsOneWidget);
      });
    }

    testWidgets(
        'saves connection settings and invokes onConnected on 200 bootstrap success',
        (tester) async {
      var connectedCalled = false;

      ShopwareApi().bootstrapClientFactory = (options) => Dio(options)
        ..httpClientAdapter = FakeHttpClientAdapter((req, _, __) async {
          expect(req.path, '/store-api/flutter/bootstrap');
          expect(req.headers['X-Flutter-App-Secret'], 'super-secret-value');
          return jsonResponse({'accessKey': 'SWSC_UI_OK_KEY'});
        });

      await tester.pumpWidget(
        buildSubject(onConnected: () => connectedCalled = true),
      );
      await fillValidForm(tester);
      await tester.tap(find.text('Connect & save'));
      await tester.pumpAndSettle();

      expect(connectedCalled, isTrue);
      expect(AppConfig.salesChannelAccessKey, 'SWSC_UI_OK_KEY');
      final saved = await TokenStorage.instance.loadConnectionSettings(
        buildProfile: AppConfig.buildProfile,
      );
      expect(saved?['baseUrl'], 'https://shop.example.com/');
      expect(saved?['salesChannelId'], '018f0000000000000000000000000001');
      expect(saved?['appSecret'], 'super-secret-value');
    });
  });
}
