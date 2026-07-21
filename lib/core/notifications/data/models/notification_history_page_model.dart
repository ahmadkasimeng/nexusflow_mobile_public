import 'package:nexusflow_mobile/core/notifications/data/models/push_notification_payload_model.dart';

class NotificationHistoryPageModel {
  const NotificationHistoryPageModel({
    required this.items,
    required this.hasMore,
    this.page = 1,
    this.limit = 0,
  });

  final List<PushNotificationPayloadModel> items;
  final bool hasMore;
  final int page;
  final int limit;

  factory NotificationHistoryPageModel.fromJson(dynamic json) {
    final map = json is Map<String, dynamic>
        ? json
        : json is Map
        ? json.map((key, value) => MapEntry(key.toString(), value))
        : <String, dynamic>{};

    final rawItems = map['items'] is List ? map['items'] as List : const [];
    final items = rawItems
        .whereType<Object>()
        .map(_asStringMap)
        .where((value) => value.isNotEmpty)
        .map(_flattenHistoryItem)
        .map(PushNotificationPayloadModel.fromMap)
        .toList(growable: false);

    return NotificationHistoryPageModel(
      items: items,
      hasMore: map['hasMore'] == true,
      page: _asInt(map['page']) ?? 1,
      limit: _asInt(map['limit']) ?? items.length,
    );
  }

  static Map<String, dynamic> _asStringMap(Object? value) {
    if (value is Map<String, dynamic>) return Map<String, dynamic>.from(value);
    if (value is Map) {
      return value.map((key, value) => MapEntry(key.toString(), value));
    }
    return <String, dynamic>{};
  }

  static Map<String, dynamic> _flattenHistoryItem(Map<String, dynamic> item) {
    final nestedData = _asStringMap(item['data']);
    final topLevel = Map<String, dynamic>.from(item)..remove('data');

    return {
      ...nestedData,
      ...topLevel,
      if (topLevel['id'] != null) 'notification_id': topLevel['id'],
      if (topLevel['createdAt'] != null) 'created_at': topLevel['createdAt'],
    };
  }

  static int? _asInt(Object? value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }
}
