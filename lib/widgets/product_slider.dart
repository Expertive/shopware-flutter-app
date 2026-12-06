import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/utils/currency_formatter.dart';

class ProductSlider extends StatefulWidget {
  final List<dynamic> products;
  final double height;
  final String? title;
  final String? currencyIsoCode;

  const ProductSlider({
    super.key,
    required this.products,
    this.height = 250,
    this.title,
    this.currencyIsoCode,
  });

  @override
  State<ProductSlider> createState() => _ProductSliderState();
}

class _ProductSliderState extends State<ProductSlider> {
  final PageController _pageController = PageController(viewportFraction: 0.85);
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final validProducts = widget.products
        .whereType<Map>()
        .map((item) => item is Map<String, dynamic>
            ? item
            : Map<String, dynamic>.from(item))
        .toList();

    if (validProducts.isEmpty) {
      return const SizedBox.shrink();
    }

    final activePage = _currentPage < validProducts.length ? _currentPage : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.title != null && widget.title!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              widget.title!,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _pageController,
            physics: kIsWeb
                ? const PageScrollPhysics() // Web için daha smooth scroll
                : const BouncingScrollPhysics(), // Mobile için bounce effect
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: validProducts.length,
            itemBuilder: (context, index) {
              final product = validProducts[index];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8.0),
                child: _ProductSliderCard(
                  product: product,
                  index: index,
                  currencyIsoCode: widget.currencyIsoCode,
                ),
              );
            },
          ),
        ),
        // Page indicator
        if (validProducts.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              validProducts.length,
              (index) => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: activePage == index ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: activePage == index
                      ? Colors.blue
                      : Colors.grey.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProductSliderCard extends StatelessWidget {
  final Map<String, dynamic> product;
  final int index;
  final String? currencyIsoCode;

  const _ProductSliderCard({
    required this.product,
    required this.index,
    this.currencyIsoCode,
  });

  static double? _parseNum(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static double? _extractGrossPrice(dynamic rawPrice) {
    if (rawPrice is Map) {
      return _parseNum(rawPrice['gross']) ?? _parseNum(rawPrice['net']);
    }
    if (rawPrice is List) {
      for (final entry in rawPrice) {
        if (entry is Map) {
          final parsed = _parseNum(entry['gross']) ?? _parseNum(entry['net']);
          if (parsed != null) return parsed;
        }
      }
      return null;
    }
    return _parseNum(rawPrice);
  }

  @override
  Widget build(BuildContext context) {
    final productId = product['id']?.toString() ?? 'unknown';
    final rawImageUrl = product['imageUrl'];
    final imageUrl = rawImageUrl is String && rawImageUrl.trim().isNotEmpty
        ? rawImageUrl.trim()
        : null;
    final name = product['name']?.toString() ?? 'Product';
    final gross = _extractGrossPrice(product['price']);
    final priceText = CurrencyFormatter.format(
      gross,
      currencyIsoCode ?? AppConfig.currencyIsoCode,
    );

    return InkWell(
      onTap: () {
        if (productId != 'unknown') {
          context.go('/product/$productId');
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Hero(
        // index eklendi: aynı ürün birden fazla slider’da olsa bile Hero tag çakışmaz
        tag: 'product_slider_${productId}_$index',
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                spreadRadius: 0,
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Product image — flexible so info area never overflows
              Expanded(
                flex: 5,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      imageUrl != null
                          ? CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: Colors.grey[100],
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: Colors.grey[100],
                                child: const Icon(
                                  Icons.image,
                                  size: 48,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          : Container(
                              color: Colors.grey[100],
                              child: const Icon(
                                Icons.image,
                                size: 48,
                                color: Colors.grey,
                              ),
                            ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.3),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                priceText,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.shopping_cart,
                              size: 16,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
