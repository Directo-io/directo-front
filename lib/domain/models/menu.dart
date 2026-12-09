import 'package:equatable/equatable.dart';

/// Per-channel override for a menu item (price + visibility).
class ChannelPrice extends Equatable {
  const ChannelPrice({
    required this.channelId,
    required this.channelName,
    required this.price,
    required this.visible,
  });

  final String channelId;
  final String channelName;
  final double price;
  final bool visible;

  ChannelPrice copyWith({double? price, bool? visible}) {
    return ChannelPrice(
      channelId: channelId,
      channelName: channelName,
      price: price ?? this.price,
      visible: visible ?? this.visible,
    );
  }

  factory ChannelPrice.fromJson(Map<String, dynamic> json) {
    return ChannelPrice(
      channelId: json['channel_id'] as String,
      channelName: json['channel_name'] as String,
      price: (json['price'] as num).toDouble(),
      visible: json['visible'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'channel_id': channelId,
      'channel_name': channelName,
      'price': price,
      'visible': visible,
    };
  }

  @override
  List<Object?> get props => [channelId, channelName, price, visible];
}

enum ItemAvailabilityScope { available, todayOnly, untilResumed }

class MenuOption extends Equatable {
  const MenuOption({
    required this.id,
    required this.name,
    required this.priceDelta,
    required this.available,
    this.availabilityScope = ItemAvailabilityScope.available,
  });

  final String id;
  final String name;
  final double priceDelta;
  final bool available;
  final ItemAvailabilityScope availabilityScope;

  MenuOption copyWith({bool? available, ItemAvailabilityScope? availabilityScope}) {
    return MenuOption(
      id: id,
      name: name,
      priceDelta: priceDelta,
      available: available ?? this.available,
      availabilityScope: availabilityScope ?? this.availabilityScope,
    );
  }

  factory MenuOption.fromJson(Map<String, dynamic> json) {
    return MenuOption(
      id: json['id'] as String,
      name: json['name'] as String,
      priceDelta: (json['price_delta'] as num?)?.toDouble() ?? 0,
      available: json['available'] as bool? ?? true,
      availabilityScope: ItemAvailabilityScope.values.firstWhere(
        (e) => e.name == json['availability_scope'],
        orElse: () => ItemAvailabilityScope.available,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price_delta': priceDelta,
      'available': available,
      'availability_scope': availabilityScope.name,
    };
  }

  @override
  List<Object?> get props => [id, name, priceDelta, available, availabilityScope];
}

class MenuOptionGroup extends Equatable {
  const MenuOptionGroup({
    required this.id,
    required this.name,
    required this.minSelect,
    required this.maxSelect,
    required this.options,
  });

  final String id;
  final String name;
  final int minSelect;
  final int maxSelect;
  final List<MenuOption> options;

  MenuOptionGroup copyWith({List<MenuOption>? options}) {
    return MenuOptionGroup(
      id: id,
      name: name,
      minSelect: minSelect,
      maxSelect: maxSelect,
      options: options ?? this.options,
    );
  }

  factory MenuOptionGroup.fromJson(Map<String, dynamic> json) {
    return MenuOptionGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      minSelect: json['min_select'] as int? ?? 0,
      maxSelect: json['max_select'] as int? ?? 1,
      options: (json['options'] as List)
          .map((e) => MenuOption.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'min_select': minSelect,
      'max_select': maxSelect,
      'options': options.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, name, minSelect, maxSelect, options];
}

class MenuItem extends Equatable {
  const MenuItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.categoryId,
    required this.allergens,
    required this.tags,
    this.photoUrl,
    this.available = true,
    this.availabilityScope = ItemAvailabilityScope.available,
    this.channelPrices = const [],
    this.optionGroups = const [],
  });

  final String id;
  final String name;
  final String description;
  final double price;
  final String categoryId;
  final List<String> allergens;
  final List<String> tags;
  final String? photoUrl;
  final bool available;
  final ItemAvailabilityScope availabilityScope;
  final List<ChannelPrice> channelPrices;
  final List<MenuOptionGroup> optionGroups;

  MenuItem copyWith({
    String? name,
    String? description,
    double? price,
    List<String>? allergens,
    List<String>? tags,
    String? photoUrl,
    bool? available,
    ItemAvailabilityScope? availabilityScope,
    List<ChannelPrice>? channelPrices,
    List<MenuOptionGroup>? optionGroups,
  }) {
    return MenuItem(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      categoryId: categoryId,
      allergens: allergens ?? this.allergens,
      tags: tags ?? this.tags,
      photoUrl: photoUrl ?? this.photoUrl,
      available: available ?? this.available,
      availabilityScope: availabilityScope ?? this.availabilityScope,
      channelPrices: channelPrices ?? this.channelPrices,
      optionGroups: optionGroups ?? this.optionGroups,
    );
  }

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      price: (json['price'] as num).toDouble(),
      categoryId: json['category_id'] as String,
      allergens: (json['allergens'] as List?)?.cast<String>() ?? const [],
      tags: (json['tags'] as List?)?.cast<String>() ?? const [],
      photoUrl: json['photo_url'] as String?,
      available: json['available'] as bool? ?? true,
      availabilityScope: ItemAvailabilityScope.values.firstWhere(
        (e) => e.name == json['availability_scope'],
        orElse: () => ItemAvailabilityScope.available,
      ),
      channelPrices: (json['channel_prices'] as List?)
              ?.map((e) => ChannelPrice.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      optionGroups: (json['option_groups'] as List?)
              ?.map((e) => MenuOptionGroup.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': price,
      'category_id': categoryId,
      'allergens': allergens,
      'tags': tags,
      'photo_url': photoUrl,
      'available': available,
      'availability_scope': availabilityScope.name,
      'channel_prices': channelPrices.map((e) => e.toJson()).toList(),
      'option_groups': optionGroups.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        description,
        price,
        categoryId,
        allergens,
        tags,
        photoUrl,
        available,
        availabilityScope,
        channelPrices,
        optionGroups,
      ];
}

class MenuCategory extends Equatable {
  const MenuCategory({
    required this.id,
    required this.name,
    required this.position,
    required this.items,
  });

  final String id;
  final String name;
  final int position;
  final List<MenuItem> items;

  MenuCategory copyWith({String? name, int? position, List<MenuItem>? items}) {
    return MenuCategory(
      id: id,
      name: name ?? this.name,
      position: position ?? this.position,
      items: items ?? this.items,
    );
  }

  factory MenuCategory.fromJson(Map<String, dynamic> json) {
    return MenuCategory(
      id: json['id'] as String,
      name: json['name'] as String,
      position: json['position'] as int? ?? 0,
      items: (json['items'] as List)
          .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': position,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, name, position, items];
}

class Menu extends Equatable {
  const Menu({
    required this.id,
    required this.brandId,
    required this.brandName,
    required this.categories,
    required this.updatedAt,
  });

  final String id;
  final String brandId;
  final String brandName;
  final List<MenuCategory> categories;
  final DateTime updatedAt;

  Menu copyWith({List<MenuCategory>? categories, DateTime? updatedAt}) {
    return Menu(
      id: id,
      brandId: brandId,
      brandName: brandName,
      categories: categories ?? this.categories,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Menu.fromJson(Map<String, dynamic> json) {
    return Menu(
      id: json['id'] as String,
      brandId: json['brand_id'] as String,
      brandName: json['brand_name'] as String,
      categories: (json['categories'] as List)
          .map((e) => MenuCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'brand_id': brandId,
      'brand_name': brandName,
      'categories': categories.map((e) => e.toJson()).toList(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [id, brandId, brandName, categories, updatedAt];
}

/// Result of an OCR / extraction from an uploaded menu file.
class ExtractedMenu extends Equatable {
  const ExtractedMenu({
    required this.id,
    required this.sourceFileName,
    required this.extractedAt,
    required this.categories,
  });

  final String id;
  final String sourceFileName;
  final DateTime extractedAt;
  final List<ExtractedCategory> categories;

  factory ExtractedMenu.fromJson(Map<String, dynamic> json) {
    return ExtractedMenu(
      id: json['id'] as String,
      sourceFileName: json['source_file_name'] as String,
      extractedAt: DateTime.parse(json['extracted_at'] as String),
      categories: (json['categories'] as List)
          .map((e) => ExtractedCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'source_file_name': sourceFileName,
      'extracted_at': extractedAt.toIso8601String(),
      'categories': categories.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, sourceFileName, extractedAt, categories];
}

class ExtractedCategory extends Equatable {
  const ExtractedCategory({
    required this.id,
    required this.name,
    required this.confidence,
    required this.items,
  });

  final String id;
  final String name;
  final double confidence; // 0..1
  final List<ExtractedItem> items;

  ExtractedCategory copyWith({String? name, List<ExtractedItem>? items}) {
    return ExtractedCategory(
      id: id,
      name: name ?? this.name,
      confidence: confidence,
      items: items ?? this.items,
    );
  }

  factory ExtractedCategory.fromJson(Map<String, dynamic> json) {
    return ExtractedCategory(
      id: json['id'] as String,
      name: json['name'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      items: (json['items'] as List)
          .map((e) => ExtractedItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'confidence': confidence,
      'items': items.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, name, confidence, items];
}

class ExtractedItem extends Equatable {
  const ExtractedItem({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.confidence,
  });

  final String id;
  final String name;
  final String description;
  final double price;
  final double confidence; // 0..1

  ExtractedItem copyWith({String? name, String? description, double? price}) {
    return ExtractedItem(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      confidence: confidence,
    );
  }

  factory ExtractedItem.fromJson(Map<String, dynamic> json) {
    return ExtractedItem(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      price: (json['price'] as num).toDouble(),
      confidence: (json['confidence'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'price': price,
      'confidence': confidence,
    };
  }

  @override
  List<Object?> get props => [id, name, description, price, confidence];
}
