import '../config/app_config.dart';

class Product {
  final String id;
  final String name;
  final String description;
  final double? price;
  final String? imageUrl;
  final bool available;
  final List<String> categories;
  final Map<String, dynamic>? additionalData;
  final int? availableStock; // Stok miktarı

  const Product({
    required this.id,
    required this.name,
    required this.description,
    this.price,
    this.imageUrl,
    required this.available,
    this.categories = const [],
    this.additionalData,
    this.availableStock,
  });

  static double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static String? _normalizeImageUrl(dynamic raw) {
    if (raw is! String) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final base = AppConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$base$path';
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    // Parse price from Store API (calculatedPrice or price list) or plugin map
    double? price;
    final calculatedPrice = json['calculatedPrice'];
    final rawPrice = json['price'];
    if (calculatedPrice is Map) {
      price = _parseDouble(calculatedPrice['unitPrice']);
    } else if (rawPrice is Map) {
      price = _parseDouble(rawPrice['gross']) ?? _parseDouble(rawPrice['net']);
    } else if (rawPrice is List) {
      for (final entry in rawPrice) {
        if (entry is Map) {
          price = _parseDouble(entry['gross']) ?? _parseDouble(entry['net']);
          if (price != null) break;
        }
      }
    } else {
      price = _parseDouble(rawPrice);
    }

    // Prefer top-level imageUrl (plugin format), then fall back to cover.media.url
    String? imageUrl = _normalizeImageUrl(json['imageUrl']);
    if (imageUrl == null) {
      final cover = json['cover'];
      if (cover is Map) {
        final media = cover['media'];
        if (media is Map) {
          imageUrl = _normalizeImageUrl(media['url']);
        }
      }
    }

    final rawTranslated = json['translated'];
    final translated = rawTranslated is Map
        ? Map<String, dynamic>.from(rawTranslated)
        : const <String, dynamic>{};

    // Strip HTML from description (check translated fallback)
    String description = json['description']?.toString() ??
        translated['description']?.toString() ??
        '';
    if (description.isNotEmpty) {
      // Simple HTML stripping (for production, use html package)
      description = description
          .replaceAll(RegExp(r'<[^>]*>'), ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
    }

    // Get stock information
    final availableStock = (json['availableStock'] as num?)?.toInt() ??
        (json['stock'] as num?)?.toInt();

    final name =
        json['name']?.toString() ?? translated['name']?.toString() ?? '';

    final categories = <String>[];
    final rawCategories = json['categories'];
    if (rawCategories is List) {
      for (final entry in rawCategories) {
        if (entry is String && entry.isNotEmpty) {
          categories.add(entry);
        } else if (entry is Map) {
          final catId = entry['id']?.toString();
          if (catId != null && catId.isNotEmpty) {
            categories.add(catId);
          }
        }
      }
    }

    return Product(
      id: json['id']?.toString() ?? '',
      name: name,
      description: description,
      price: price,
      imageUrl: imageUrl,
      available: json['available'] is bool ? json['available'] as bool : true,
      categories: categories,
      additionalData: json,
      availableStock: availableStock,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': {'gross': price},
      'imageUrl': imageUrl,
      'available': available,
      'categories': categories,
      'additionalData': additionalData,
      'availableStock': availableStock,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    String? description,
    double? price,
    String? imageUrl,
    bool? available,
    List<String>? categories,
    Map<String, dynamic>? additionalData,
    int? availableStock,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      available: available ?? this.available,
      categories: categories ?? this.categories,
      additionalData: additionalData ?? this.additionalData,
      availableStock: availableStock ?? this.availableStock,
    );
  }

  @override
  String toString() {
    return 'Product(id: $id, name: $name, price: $price, available: $available)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Product && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
