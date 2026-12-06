import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_shop_app/core/config/app_config.dart';
import 'package:flutter_shop_app/core/models/category.dart';
import 'package:flutter_shop_app/core/models/product.dart';

void main() {
  late String savedBaseUrl;

  setUp(() {
    savedBaseUrl = AppConfig.baseUrl;
    AppConfig.update(newBaseUrl: 'https://shop.example.com/');
  });

  tearDown(() {
    AppConfig.update(newBaseUrl: savedBaseUrl);
  });

  group('Product.fromJson edge cases', () {
    test('prefers top-level imageUrl over cover.media.url and normalizes paths',
        () {
      final withBoth = Product.fromJson({
        'id': 'p-1',
        'name': 'Item',
        'imageUrl': '/media/plugin-image.png',
        'cover': {
          'media': {'url': 'https://cdn.example.com/fallback.png'},
        },
      });

      expect(
        withBoth.imageUrl,
        'https://shop.example.com/media/plugin-image.png',
      );

      final emptyTopFallsBack = Product.fromJson({
        'id': 'p-2',
        'name': 'Item 2',
        'imageUrl': '   ',
        'cover': {
          'media': {'url': 'media/relative-cover.jpg'},
        },
      });

      expect(
        emptyTopFallsBack.imageUrl,
        'https://shop.example.com/media/relative-cover.jpg',
      );
    });

    test('handles null/empty cover.media.url and malformed cover cleanly', () {
      final nullMediaUrl = Product.fromJson({
        'id': 'p-3',
        'cover': {
          'media': {'url': null},
        },
      });
      expect(nullMediaUrl.imageUrl, isNull);

      final emptyMediaUrl = Product.fromJson({
        'id': 'p-4',
        'cover': {
          'media': {'url': ''},
        },
      });
      expect(emptyMediaUrl.imageUrl, isNull);

      final badCoverType = Product.fromJson({
        'id': 'p-5',
        'cover': 'invalid-string',
      });
      expect(badCoverType.imageUrl, isNull);
    });

    test('parses price across calculatedPrice, Map, List, scalar, and null',
        () {
      expect(
        Product.fromJson({
          'id': '1',
          'calculatedPrice': {'unitPrice': 42.5},
          'price': {'gross': 99},
        }).price,
        42.5,
      );

      expect(
        Product.fromJson({
          'id': '2',
          'price': {'gross': 19.99, 'net': 16.8},
        }).price,
        19.99,
      );

      expect(
        Product.fromJson({
          'id': '3',
          'price': {'gross': null, 'net': 14.5},
        }).price,
        14.5,
      );

      expect(
        Product.fromJson({
          'id': '4',
          'price': {'gross': null, 'net': null},
        }).price,
        isNull,
      );

      expect(
        Product.fromJson({
          'id': '5',
          'price': [
            {'gross': 29.95, 'net': 25.17},
          ],
        }).price,
        29.95,
      );

      expect(
        Product.fromJson({
          'id': '6',
          'price': <dynamic>[],
        }).price,
        isNull,
      );

      expect(
        Product.fromJson({
          'id': '7',
          'price': '12.34',
        }).price,
        12.34,
      );
    });

    test('parses categories as List<String>, List<Map>, mixed, or non-List',
        () {
      expect(
        Product.fromJson({
          'id': 'c1',
          'categories': ['cat-a', 'cat-b'],
        }).categories,
        ['cat-a', 'cat-b'],
      );

      expect(
        Product.fromJson({
          'id': 'c2',
          'categories': [
            {'id': 'cat-1', 'name': 'One'},
            {'id': ''},
            'cat-2',
            123,
          ],
        }).categories,
        ['cat-1', 'cat-2'],
      );

      expect(
        Product.fromJson({
          'id': 'c3',
          'categories': 'not-a-list',
        }).categories,
        isEmpty,
      );
    });

    test('strips HTML description, applies translated fallbacks, preserves null price in toJson',
        () {
      final product = Product.fromJson({
        'id': 'p-meta',
        'name': null,
        'description': null,
        'translated': {
          'name': 'Translated Roast',
          'description': '<p>Notes of <b>cocoa</b> &amp; almond</p>',
        },
        'stock': 7,
        'price': {'gross': null, 'net': null},
      });

      expect(product.name, 'Translated Roast');
      expect(product.description, 'Notes of cocoa &amp; almond');
      expect(product.availableStock, 7);
      expect(product.toJson()['price'], {'gross': null});
    });
  });

  group('Category.fromJson edge cases', () {
    test('handles nullable/empty imageUrl and falls back cleanly to media.url',
        () {
      expect(
        Category.fromJson({
          'id': 'cat-1',
          'name': 'Coffee',
          'imageUrl': null,
        }).imageUrl,
        isNull,
      );

      expect(
        Category.fromJson({
          'id': 'cat-2',
          'name': 'Coffee',
          'imageUrl': '   ',
          'media': {'url': 'https://shop.example.com/media/cat.jpg'},
        }).imageUrl,
        'https://shop.example.com/media/cat.jpg',
      );

      expect(
        Category.fromJson({
          'id': 'cat-3',
          'name': 'Coffee',
          'imageUrl': '',
          'media': {'url': ''},
        }).imageUrl,
        isNull,
      );
    });

    test(
        'handles translated fallbacks with dynamic maps and parses nested children safely',
        () {
      final untypedTranslated = <dynamic, dynamic>{
        'name': 'Brewing Gear',
        'description': 'Drippers and filters',
      };

      final cat = Category.fromJson({
        'id': 'cat-root',
        'name': '',
        'description': null,
        'translated': untypedTranslated,
        'parentId': null,
        'children': [
          <dynamic, dynamic>{
            'id': 'cat-child-1',
            'name': 'V60',
            'imageUrl': null,
            'parentId': 'cat-root',
          },
          'malformed-child-entry',
        ],
      });

      expect(cat.name, 'Brewing Gear');
      expect(cat.description, 'Drippers and filters');
      expect(cat.isParent, isTrue);
      expect(cat.hasChildren, isTrue);
      expect(cat.children, hasLength(1));
      expect(cat.children.first.id, 'cat-child-1');
      expect(cat.children.first.parentId, 'cat-root');
    });
  });
}
