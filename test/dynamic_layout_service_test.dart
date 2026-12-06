import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_shop_app/core/api_client.dart';
import 'package:flutter_shop_app/core/config/app_config.dart';
import 'package:flutter_shop_app/core/services/dynamic_layout_service.dart';
import 'package:flutter_shop_app/widgets/category_tile.dart';
import 'package:flutter_shop_app/widgets/product_card.dart';
import 'package:flutter_shop_app/widgets/product_slider.dart';

import 'helpers/fake_http_adapter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpClientAdapter originalAdapter;
  late String? savedCurrencyIsoCode;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    originalAdapter = ApiClient.instance.dio.httpClientAdapter;
    savedCurrencyIsoCode = AppConfig.currencyIsoCode;
    AppConfig.currencyIsoCode = 'EUR';
  });

  tearDown(() {
    ApiClient.instance.dio.httpClientAdapter = originalAdapter;
    AppConfig.currencyIsoCode = savedCurrencyIsoCode;
  });

  group('DynamicLayoutService container & primitive blocks', () {
    testWidgets('renders SingleChildScrollView with child and null child',
        (tester) async {
      final withChild = DynamicLayoutService().buildChildForTest({
        'type': 'SingleChildScrollView',
        'child': {
          'type': 'Text',
          'data': 'Scroll Body Text',
        },
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: withChild)));
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.text('Scroll Body Text'), findsOneWidget);

      final emptyScroll = DynamicLayoutService().buildChildForTest({
        'type': 'SingleChildScrollView',
        'child': null,
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: emptyScroll)));
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets('renders Column with mixed Map types cleanly', (tester) async {
      final rawUntypedMap = <dynamic, dynamic>{
        'type': 'Text',
        'data': 'Second Item',
        'style': {'fontSize': 14, 'fontWeight': 'bold'},
      };

      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'Column',
        'children': [
          {'type': 'Text', 'data': 'First Item'},
          rawUntypedMap,
          'ignored-non-map',
        ],
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byType(Column), findsOneWidget);
      expect(find.text('First Item'), findsOneWidget);
      expect(find.text('Second Item'), findsOneWidget);
    });

    testWidgets('renders Row including Container(height: 0) alongside Text',
        (tester) async {
      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'Row',
        'mainAxisAlignment': 'spaceBetween',
        'children': [
          {'type': 'Text', 'data': 'Left Column'},
          {'type': 'Container', 'height': 0},
          {'type': 'Text', 'data': 'Right Column'},
        ],
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byType(Row), findsOneWidget);
      expect(find.text('Left Column'), findsOneWidget);
      expect(find.text('Right Column'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'renders Container with height: 0 fallback for unsupported/form blocks',
        (tester) async {
      final widget = DynamicLayoutService().buildChildForTest({
        'key': 'zero-fallback',
        'type': 'Container',
        'height': 0,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                widget,
                const Text('After Fallback'),
              ],
            ),
          ),
        ),
      );

      final containerFinder = find.byWidgetPredicate(
        (w) => w is Container && w.constraints?.maxHeight == 0,
      );
      expect(containerFinder, findsOneWidget);
      expect(tester.getSize(containerFinder).height, 0);
      expect(find.text('After Fallback'), findsOneWidget);
    });

    testWidgets('renders empty Container for unknown block type without throwing',
        (tester) async {
      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'UnsupportedCustomBlock',
        'payload': 'ignored',
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byType(Container), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('DynamicLayoutService Shopware plugin blocks', () {
    testWidgets(
        'renders GridView (product-listing) from List and PHP associative Map children',
        (tester) async {
      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'GridView',
        'crossAxisCount': 3,
        'mainAxisSpacing': 8.0,
        'crossAxisSpacing': 8.0,
        'childAspectRatio': 0.75,
        'children': {
          '0': {
            'type': 'ProductCard',
            'product': {
              'id': 'prod-grid-1',
              'name': 'Pour-Over Kettle',
              'description': 'Gooseneck',
              'price': {'gross': 79.0, 'net': 66.39},
              'imageUrl': null,
              'available': true,
            },
          },
          '2': {
            'type': 'ProductCard',
            'product': {
              'id': 'prod-grid-2',
              'name': 'Tasting Spoon',
              'description': '',
              'price': {'gross': null, 'net': null},
              'imageUrl': null,
              'available': true,
            },
          },
        },
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: widget),
          ),
        ),
      );

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
      expect(find.byType(ProductCard), findsNWidgets(2));
      expect(find.text('Pour-Over Kettle'), findsOneWidget);
      expect(find.text('Tasting Spoon'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
    });

    testWidgets(
        'renders CategoryList (category-navigation) with nullable imageUrl',
        (tester) async {
      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'CategoryList',
        'categories': [
          {
            'id': 'cat-1',
            'name': 'Espresso',
            'description': 'Rich roast',
            'imageUrl': null,
            'parentId': 'root',
          },
          {
            'id': 'cat-2',
            'name': 'Grinders',
            'description': '',
            'imageUrl': null,
            'parentId': 'root',
          },
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: widget),
          ),
        ),
      );

      expect(find.byType(CategoryTile), findsNWidgets(2));
      expect(find.text('Espresso'), findsOneWidget);
      expect(find.text('Grinders'), findsOneWidget);
    });

    testWidgets(
        'renders ProductSlider with priced, unpriced {gross: null}, and malformed items',
        (tester) async {
      AppConfig.currencyIsoCode = 'USD';
      final widget = DynamicLayoutService().buildChildForTest({
        'type': 'ProductSlider',
        'title': 'Featured Picks',
        'height': 250,
        'products': [
          {
            'id': 'p-priced',
            'name': 'Ceramic Mug',
            'price': {'gross': 18.5, 'net': 15.55},
            'imageUrl': null,
          },
          {
            'id': 'p-unpriced',
            'name': 'Hidden Price Gift',
            'price': {'gross': null, 'net': null},
            'imageUrl': null,
          },
          'malformed-entry',
        ],
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byType(ProductSlider), findsOneWidget);
      expect(find.text('Featured Picks'), findsOneWidget);
      expect(find.text('Ceramic Mug'), findsOneWidget);
      expect(find.text(r'$18.50'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
      expect(find.textContaining('0.00'), findsNothing);
    });

    testWidgets(
        'renders ImageText array children cleanly when imageUrl is empty fallback',
        (tester) async {
      final imageTextJson = {
        'type': 'Container',
        'padding': '8,8,8,8',
        'child': {
          'type': 'Column',
          'children': [
            {
              'type': 'NetworkImage',
              'imageUrl': '',
              'fit': 'cover',
              'height': 140,
            },
            {
              'type': 'Text',
              'data': 'Roasted daily in small batches.',
            },
          ],
        },
      };

      final widget = DynamicLayoutService().buildChildForTest(imageTextJson);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));

      expect(find.byIcon(Icons.image_not_supported), findsOneWidget);
      expect(find.text('Roasted daily in small batches.'), findsOneWidget);
    });

    test(
        'ImageText with non-empty imageUrl builds CachedNetworkImage and Text inside Column',
        () {
      final imageTextJson = {
        'type': 'Container',
        'padding': '8,8,8,8',
        'child': {
          'type': 'Column',
          'children': [
            {
              'type': 'NetworkImage',
              'imageUrl': 'https://shop.example.com/banner.jpg',
              'fit': 'cover',
              'height': 180,
            },
            {
              'type': 'Text',
              'data': 'Summer Blend Story',
            },
          ],
        },
      };

      final built = DynamicLayoutService().buildChildForTest(imageTextJson);
      expect(built, isA<Container>());
      final outer = built as Container;
      expect(outer.child, isA<Column>());
      final column = outer.child! as Column;
      expect(column.children, hasLength(2));
      expect(column.children[0], isA<CachedNetworkImage>());
      final cachedImage = column.children[0] as CachedNetworkImage;
      expect(cachedImage.imageUrl, 'https://shop.example.com/banner.jpg');
      expect(cachedImage.fit, BoxFit.cover);
      expect(cachedImage.height, 180);
      expect(column.children[1], isA<Text>());
      expect((column.children[1] as Text).data, 'Summer Blend Story');
    });

    testWidgets(
        'loadLayout renders complete CMS response fetched from mocked /store-api/flutter/layout',
        (tester) async {
      ApiClient.instance.dio.httpClientAdapter = FakeHttpClientAdapter(
        (options, _, __) async {
          expect(options.path, '/store-api/flutter/layout/cms-home-1');
          return jsonResponse({
            'type': 'SingleChildScrollView',
            'child': {
              'type': 'Column',
              'children': [
                {'type': 'Container', 'height': 0},
                {'type': 'Text', 'data': 'CMS Heading'},
                {
                  'type': 'CategoryList',
                  'categories': [
                    {'id': 'c1', 'name': 'Tea', 'imageUrl': null},
                  ],
                },
                {
                  'type': 'GridView',
                  'children': [
                    {
                      'type': 'ProductCard',
                      'product': {
                        'id': 'p1',
                        'name': 'Matcha Tin',
                        'price': {'gross': 24.0, 'net': 20.17},
                        'imageUrl': null,
                      },
                    },
                  ],
                },
              ],
            },
          });
        },
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FutureBuilder<Widget?>(
                future: DynamicLayoutService().loadLayout('cms-home-1', context),
                builder: (_, snapshot) => snapshot.data ?? const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('CMS Heading'), findsOneWidget);
      expect(find.byType(CategoryTile), findsOneWidget);
      expect(find.text('Tea'), findsOneWidget);
      expect(find.byType(GridView), findsOneWidget);
      expect(find.text('Matcha Tin'), findsOneWidget);
    });
  });
}
