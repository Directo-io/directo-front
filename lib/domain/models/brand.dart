import 'package:equatable/equatable.dart';

/// A restaurant brand (e.g. Woodi Pizza). Immutable domain model.
class Brand extends Equatable {
  const Brand({
    required this.id,
    required this.name,
    required this.locationId,
    required this.channels,
    required this.openingHours,
    required this.menuId,
    required this.isPaused,
    this.prepTimeOffsetMinutes = 0,
    this.autoAcceptEnabled = false,
    this.autoAcceptMaxOrderValue,
    this.logoUrl,
  });

  final String id;
  final String name;
  final String locationId;
  final List<Channel> channels;
  final Map<String, OpeningSlot> openingHours; // weekday key "0".."6"
  final String menuId;
  final bool isPaused;
  final int prepTimeOffsetMinutes;
  final bool autoAcceptEnabled;
  final double? autoAcceptMaxOrderValue;
  final String? logoUrl;

  Brand copyWith({
    String? id,
    String? name,
    String? locationId,
    List<Channel>? channels,
    Map<String, OpeningSlot>? openingHours,
    String? menuId,
    bool? isPaused,
    int? prepTimeOffsetMinutes,
    bool? autoAcceptEnabled,
    double? autoAcceptMaxOrderValue,
    String? logoUrl,
  }) {
    return Brand(
      id: id ?? this.id,
      name: name ?? this.name,
      locationId: locationId ?? this.locationId,
      channels: channels ?? this.channels,
      openingHours: openingHours ?? this.openingHours,
      menuId: menuId ?? this.menuId,
      isPaused: isPaused ?? this.isPaused,
      prepTimeOffsetMinutes: prepTimeOffsetMinutes ?? this.prepTimeOffsetMinutes,
      autoAcceptEnabled: autoAcceptEnabled ?? this.autoAcceptEnabled,
      autoAcceptMaxOrderValue: autoAcceptMaxOrderValue ?? this.autoAcceptMaxOrderValue,
      logoUrl: logoUrl ?? this.logoUrl,
    );
  }

  factory Brand.fromJson(Map<String, dynamic> json) {
    return Brand(
      id: json['id'] as String,
      name: json['name'] as String,
      locationId: json['location_id'] as String,
      channels: (json['channels'] as List)
          .map((e) => Channel.fromJson(e as Map<String, dynamic>))
          .toList(),
      openingHours: {
        for (final entry in (json['opening_hours'] as Map).entries)
          entry.key: OpeningSlot.fromJson(entry.value as Map<String, dynamic>),
      },
      menuId: json['menu_id'] as String,
      isPaused: json['is_paused'] as bool? ?? false,
      prepTimeOffsetMinutes: json['prep_time_offset_minutes'] as int? ?? 0,
      autoAcceptEnabled: json['auto_accept_enabled'] as bool? ?? false,
      autoAcceptMaxOrderValue: (json['auto_accept_max_order_value'] as num?)?.toDouble(),
      logoUrl: json['logo_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'location_id': locationId,
      'channels': channels.map((e) => e.toJson()).toList(),
      'opening_hours': openingHours.map((k, v) => MapEntry(k, v.toJson())),
      'menu_id': menuId,
      'is_paused': isPaused,
      'prep_time_offset_minutes': prepTimeOffsetMinutes,
      'auto_accept_enabled': autoAcceptEnabled,
      'auto_accept_max_order_value': autoAcceptMaxOrderValue,
      'logo_url': logoUrl,
    };
  }

  @override
  List<Object?> get props => [
        id,
        name,
        locationId,
        channels,
        openingHours,
        menuId,
        isPaused,
        prepTimeOffsetMinutes,
        autoAcceptEnabled,
        autoAcceptMaxOrderValue,
        logoUrl,
      ];
}

/// A sales channel for a brand (Directo site, Uber Eats, Deliveroo).
class Channel extends Equatable {
  const Channel({
    required this.id,
    required this.name,
    required this.provider, // 'directo' | 'uber' | 'deliveroo'
    required this.isPaused,
    this.autoAcceptEnabled = false,
    this.syncStatus = SyncStatus.synced,
    this.syncMessage,
  });

  final String id;
  final String name;
  final String provider;
  final bool isPaused;
  final bool autoAcceptEnabled;
  final SyncStatus syncStatus;
  final String? syncMessage;

  Channel copyWith({bool? isPaused, SyncStatus? syncStatus, String? syncMessage, bool? autoAcceptEnabled}) {
    return Channel(
      id: id,
      name: name,
      provider: provider,
      isPaused: isPaused ?? this.isPaused,
      autoAcceptEnabled: autoAcceptEnabled ?? this.autoAcceptEnabled,
      syncStatus: syncStatus ?? this.syncStatus,
      syncMessage: syncMessage ?? this.syncMessage,
    );
  }

  factory Channel.fromJson(Map<String, dynamic> json) {
    return Channel(
      id: json['id'] as String,
      name: json['name'] as String,
      provider: json['provider'] as String,
      isPaused: json['is_paused'] as bool? ?? false,
      autoAcceptEnabled: json['auto_accept_enabled'] as bool? ?? false,
      syncStatus: SyncStatus.values.firstWhere(
        (e) => e.name == json['sync_status'],
        orElse: () => SyncStatus.synced,
      ),
      syncMessage: json['sync_message'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'provider': provider,
      'is_paused': isPaused,
      'auto_accept_enabled': autoAcceptEnabled,
      'sync_status': syncStatus.name,
      'sync_message': syncMessage,
    };
  }

  @override
  List<Object?> get props => [id, name, provider, isPaused, autoAcceptEnabled, syncStatus, syncMessage];
}

enum SyncStatus { synced, pending, error }

class OpeningSlot extends Equatable {
  const OpeningSlot({
    required this.isOpen,
    required this.openTime, // "HH:mm"
    required this.closeTime, // "HH:mm"
  });

  final bool isOpen;
  final String openTime;
  final String closeTime;

  factory OpeningSlot.fromJson(Map<String, dynamic> json) {
    return OpeningSlot(
      isOpen: json['is_open'] as bool? ?? true,
      openTime: json['open_time'] as String? ?? '09:00',
      closeTime: json['close_time'] as String? ?? '23:00',
    );
  }

  Map<String, dynamic> toJson() {
    return {'is_open': isOpen, 'open_time': openTime, 'close_time': closeTime};
  }

  @override
  List<Object?> get props => [isOpen, openTime, closeTime];
}
