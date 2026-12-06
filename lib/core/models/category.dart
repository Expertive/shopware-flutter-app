class Category {
  final String id;
  final String name;
  final String description;
  final String? imageUrl;
  final String? parentId;
  final List<Category> children;
  final Map<String, dynamic>? additionalData;

  const Category({
    required this.id,
    required this.name,
    required this.description,
    this.imageUrl,
    this.parentId,
    this.children = const [],
    this.additionalData,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    final rawTranslated = json['translated'];
    final translated = rawTranslated is Map
        ? Map<String, dynamic>.from(rawTranslated)
        : const <String, dynamic>{};

    // Shopware Store API's response may contain null name.
    // We should use translated.name.
    String categoryName = '';
    if (json['name'] != null && json['name'].toString().isNotEmpty) {
      categoryName = json['name'].toString();
    } else if (translated.isNotEmpty) {
      categoryName = translated['name']?.toString() ?? '';
    }

    // For description, we use the same logic.
    String categoryDescription = '';
    if (json['description'] != null &&
        json['description'].toString().isNotEmpty) {
      categoryDescription = json['description'].toString();
    } else if (translated.isNotEmpty) {
      categoryDescription = translated['description']?.toString() ?? '';
    }

    // Normalize top-level imageUrl (empty/whitespace falls back to media.url)
    String? imageUrl;
    final rawImageUrl = json['imageUrl'];
    if (rawImageUrl is String && rawImageUrl.trim().isNotEmpty) {
      imageUrl = rawImageUrl.trim();
    }
    if (imageUrl == null && json['media'] is Map) {
      final media = Map<String, dynamic>.from(json['media'] as Map);
      final rawMediaUrl = media['url'];
      if (rawMediaUrl is String && rawMediaUrl.trim().isNotEmpty) {
        imageUrl = rawMediaUrl.trim();
      }
    }

    final parsedChildren = <Category>[];
    final rawChildren = json['children'];
    if (rawChildren is List) {
      for (final child in rawChildren) {
        if (child is Map) {
          parsedChildren.add(
            Category.fromJson(
              child is Map<String, dynamic>
                  ? child
                  : Map<String, dynamic>.from(child),
            ),
          );
        }
      }
    }

    final rawAdditionalData = json['additionalData'];
    final additionalData = rawAdditionalData is Map
        ? Map<String, dynamic>.from(rawAdditionalData)
        : null;

    return Category(
      id: json['id']?.toString() ?? '',
      name: categoryName,
      description: categoryDescription,
      imageUrl: imageUrl,
      parentId: json['parentId']?.toString(),
      children: parsedChildren,
      additionalData: additionalData,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'imageUrl': imageUrl,
      'parentId': parentId,
      'children': children.map((child) => child.toJson()).toList(),
      'additionalData': additionalData,
    };
  }

  Category copyWith({
    String? id,
    String? name,
    String? description,
    String? imageUrl,
    String? parentId,
    List<Category>? children,
    Map<String, dynamic>? additionalData,
  }) {
    return Category(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      parentId: parentId ?? this.parentId,
      children: children ?? this.children,
      additionalData: additionalData ?? this.additionalData,
    );
  }

  bool get isParent => parentId == null;
  bool get hasChildren => children.isNotEmpty;

  @override
  String toString() {
    return 'Category(id: $id, name: $name, hasChildren: $hasChildren)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Category && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
