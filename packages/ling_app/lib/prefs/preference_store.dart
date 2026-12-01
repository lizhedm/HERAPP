import 'dart:convert';
import 'dart:typed_data';

import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../api/ling_client.dart';

/// 一条喜好。字段与需求 10.2 对齐，图片本期只记录是否有图。
class PreferenceItem {
  PreferenceItem({
    required this.id,
    required this.name,
    this.type = core.PreferenceType.LIKE,
    this.customCategoryId,
    this.category = core.PreferenceCategory.OTHER,
    this.stars = core.StarLevel.S3,
    this.note = '',
    this.common = core.CommonPreferenceStatus.INDEPENDENT,
    this.hasImage = false,
    this.imageId,
    this.imagePending = false,
    this.giftAdded = false,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  String name;
  core.PreferenceType type;
  String? customCategoryId;
  core.PreferenceCategory category;
  core.StarLevel stars;
  String note;
  core.CommonPreferenceStatus common;
  bool hasImage;
  String? imageId;
  bool imagePending;
  Uint8List? pendingImage;
  bool clearImage = false;
  String? removedImageId;
  bool giftAdded;
  int updatedAt;
  bool deleted;

  Map<String, Object?> toJson() => {
    'name': name,
    'type': type.name,
    'customCategoryId': customCategoryId,
    'category': category.name,
    'stars': stars.name,
    'note': note,
    'common': common.name,
    'hasImage': hasImage || imageId != null,
    'imageId': imageId,
    'giftAdded': giftAdded,
    'deleted': deleted,
  };

  static PreferenceItem fromRecord(
    String key,
    Map<String, Object?> json,
    int updatedAt,
  ) {
    return PreferenceItem(
      id: key,
      name: json['name'] as String? ?? '',
      customCategoryId: json['customCategoryId'] as String?,
      type:
          core.enumByName(
            core.PreferenceType.values,
            json['type'] as String?,
          ) ??
          core.PreferenceType.LIKE,
      category:
          core.enumByName(
            core.PreferenceCategory.values,
            json['category'] as String?,
          ) ??
          core.PreferenceCategory.OTHER,
      stars:
          core.enumByName(core.StarLevel.values, json['stars'] as String?) ??
          core.StarLevel.S3,
      note: json['note'] as String? ?? '',
      common:
          core.enumByName(
            core.CommonPreferenceStatus.values,
            json['common'] as String?,
          ) ??
          core.CommonPreferenceStatus.INDEPENDENT,
      hasImage: json['hasImage'] as bool? ?? false,
      imageId: json['imageId'] as String?,
      imagePending: json['imagePending'] == true,
      giftAdded: json['giftAdded'] as bool? ?? false,
      updatedAt: updatedAt,
      deleted: json['deleted'] as bool? ?? false,
    );
  }
}

/// 一条礼物。主列表隐藏已取消与已归档（需求 11.3）。
class GiftItem {
  GiftItem({
    required this.id,
    required this.name,
    this.preferenceId,
    this.sourceDeleted = false,
    this.imageId,
    this.imagePending = false,
    this.category = core.GiftCategory.OTHER,
    this.level = core.GiftLevel.SMALL,
    this.occasion = core.GiftOccasion.DAILY,
    this.budget = core.BudgetRange.PENDING,
    this.status = core.GiftStatus.IDEA,
    this.priority = core.Priority.MEDIUM,
    this.planDate,
    this.givenDate,
    this.note = '',
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  String name;
  String? preferenceId;
  bool sourceDeleted;
  String? imageId;
  bool imagePending;
  Uint8List? pendingImage;
  bool clearImage = false;
  String? removedImageId;
  core.GiftCategory category;
  core.GiftLevel level;
  core.GiftOccasion occasion;
  core.BudgetRange budget;
  core.GiftStatus status;
  core.Priority priority;
  String? planDate;
  String? givenDate;
  String note;
  int updatedAt;
  bool deleted;

  bool get archived =>
      status == core.GiftStatus.CANCELLED || status == core.GiftStatus.ARCHIVED;

  Map<String, Object?> toJson() => {
    'name': name,
    'preferenceId': preferenceId,
    'imageId': imageId,
    if (sourceDeleted) 'sourceDeleted': true,
    'category': category.name,
    'level': level.name,
    'occasion': occasion.name,
    'budget': budget.name,
    'status': status.name,
    'priority': priority.name,
    'planDate': planDate,
    'givenDate': givenDate,
    'note': note,
    'deleted': deleted,
  };

  static GiftItem fromRecord(
    String key,
    Map<String, Object?> json,
    int updatedAt,
  ) {
    return GiftItem(
      id: key,
      name: json['name'] as String? ?? '',
      preferenceId: json['preferenceId'] as String?,
      imageId: json['imageId'] as String?,
      imagePending: json['imagePending'] == true,
      sourceDeleted: json['sourceDeleted'] == true,
      category:
          core.enumByName(
            core.GiftCategory.values,
            json['category'] as String?,
          ) ??
          core.GiftCategory.OTHER,
      level:
          core.enumByName(core.GiftLevel.values, json['level'] as String?) ??
          core.GiftLevel.SMALL,
      occasion:
          core.enumByName(
            core.GiftOccasion.values,
            json['occasion'] as String?,
          ) ??
          core.GiftOccasion.DAILY,
      budget:
          core.enumByName(core.BudgetRange.values, json['budget'] as String?) ??
          core.BudgetRange.PENDING,
      status:
          core.enumByName(core.GiftStatus.values, json['status'] as String?) ??
          core.GiftStatus.IDEA,
      priority:
          core.enumByName(core.Priority.values, json['priority'] as String?) ??
          core.Priority.MEDIUM,
      planDate: json['planDate'] as String?,
      givenDate: json['givenDate'] as String?,
      note: json['note'] as String? ?? '',
      updatedAt: updatedAt,
      deleted: json['deleted'] as bool? ?? false,
    );
  }
}

class CustomPreferenceCategory {
  CustomPreferenceCategory({
    required this.id,
    required this.name,
    required this.updatedAt,
    this.deleted = false,
  });
  final String id;
  String name;
  int updatedAt;
  bool deleted;
  Map<String, Object?> toJson() => {'name': name, 'deleted': deleted};
  factory CustomPreferenceCategory.fromRecord(UserDataRecord record) =>
      CustomPreferenceCategory(
        id: record.key,
        name: record.payload['name'] as String? ?? '',
        updatedAt: record.updatedAt,
        deleted: record.payload['deleted'] == true,
      );
}

/// 喜好与礼物的本地副本。读取和保存都走后端用户资产接口。
class PreferenceStore extends ChangeNotifier {
  PreferenceStore(this.client) {
    client.addListener(_clientChanged);
  }
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    client.removeListener(_clientChanged);
    super.dispose();
  }

  Future<void> _clientChanged() async {
    if (client.storage == null || _disposed) return;
    final page = await client.localUserData();
    if (_disposed) return;
    for (final record in page.records) {
      if (record.entity == 'PREFERENCE_CATEGORY_CUSTOM') {
        final category = CustomPreferenceCategory.fromRecord(record);
        final index = categories.indexWhere((item) => item.id == record.key);
        if (index < 0)
          categories.add(category);
        else
          categories[index] = category;
      } else if (record.entity == 'PREFERENCE_ITEM') {
        final index = preferences.indexWhere((item) => item.id == record.key);
        final item = PreferenceItem.fromRecord(
          record.key,
          record.payload,
          record.updatedAt,
        );
        if (index < 0)
          preferences.add(item);
        else
          preferences[index] = item;
      } else if (record.entity == 'GIFT_ITEM') {
        final index = gifts.indexWhere((item) => item.id == record.key);
        final item = GiftItem.fromRecord(
          record.key,
          record.payload,
          record.updatedAt,
        );
        if (index < 0)
          gifts.add(item);
        else
          gifts[index] = item;
      }
    }
    notifyListeners();
  }

  final LingClient client;
  var _loaded = false;

  bool get loaded => _loaded;
  final List<CustomPreferenceCategory> categories = [];
  List<CustomPreferenceCategory> get visibleCategories =>
      categories.where((item) => !item.deleted).toList();
  String categoryLabel(PreferenceItem item) =>
      visibleCategories
          .where((category) => category.id == item.customCategoryId)
          .firstOrNull
          ?.name ??
      item.category.label;

  Future<void> saveCategory(CustomPreferenceCategory category) async {
    if (category.name.trim().isEmpty) throw ArgumentError('分类名称不能为空');
    category.name = category.name.trim();
    final index = categories.indexWhere((item) => item.id == category.id);
    if (index < 0)
      categories.add(category);
    else
      categories[index] = category;
    await _save(
      'PREFERENCE_CATEGORY_CUSTOM',
      category.id,
      category.toJson(),
      category.updatedAt,
    );
  }

  Future<void> deleteCategory(CustomPreferenceCategory category) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final changes = <Map<String, Object?>>[];
    for (final item in preferences.where(
      (item) => item.customCategoryId == category.id,
    )) {
      item.customCategoryId = null;
      item.category = core.PreferenceCategory.OTHER;
      item.updatedAt = stamp;
      changes.add({
        'entity': 'PREFERENCE_ITEM',
        'entityKey': item.id,
        'payload': item.toJson(),
        'updatedAt': stamp,
      });
    }
    category.deleted = true;
    category.updatedAt = stamp;
    changes.add({
      'entity': 'PREFERENCE_CATEGORY_CUSTOM',
      'entityKey': category.id,
      'payload': category.toJson(),
      'updatedAt': stamp,
    });
    await client.writeUserData(changes);
    if (!_disposed) notifyListeners();
  }

  final List<PreferenceItem> preferences = [];
  final List<GiftItem> gifts = [];

  Future<void> load() async {
    final page = await client.userData();
    categories.clear();
    preferences.clear();
    gifts.clear();
    for (final record in page.records) {
      if (record.entity == 'PREFERENCE_CATEGORY_CUSTOM') {
        final category = CustomPreferenceCategory.fromRecord(record);
        final index = categories.indexWhere((item) => item.id == record.key);
        if (index < 0)
          categories.add(category);
        else
          categories[index] = category;
      } else if (record.entity == 'PREFERENCE_ITEM') {
        preferences.add(
          PreferenceItem.fromRecord(
            record.key,
            record.payload,
            record.updatedAt,
          ),
        );
      } else if (record.entity == 'GIFT_ITEM') {
        gifts.add(
          GiftItem.fromRecord(record.key, record.payload, record.updatedAt),
        );
      }
    }
    _loaded = true;
    notifyListeners();
  }

  List<PreferenceItem> get visiblePreferences {
    final items = [
      for (final item in preferences)
        if (!item.deleted) item,
    ];
    items.sort((a, b) {
      final byStar = b.stars.value.compareTo(a.stars.value);
      return byStar != 0 ? byStar : b.updatedAt.compareTo(a.updatedAt);
    });
    return items;
  }

  List<GiftItem> visibleGifts({bool archived = false}) {
    final items = [
      for (final item in gifts)
        if (!item.deleted && item.archived == archived) item,
    ];
    items.sort((a, b) {
      if (a.planDate == null && b.planDate == null)
        return b.updatedAt.compareTo(a.updatedAt);
      if (a.planDate == null) return 1;
      if (b.planDate == null) return -1;
      return a.planDate!.compareTo(b.planDate!);
    });
    return items;
  }

  Future<void> savePreference(PreferenceItem item) => _save(
    'PREFERENCE_ITEM',
    item.id,
    item.toJson(),
    item.updatedAt,
    image: item.pendingImage,
    clearImage: item.clearImage || item.deleted,
    removedImageId: item.removedImageId ?? item.imageId,
  );

  Future<void> saveGift(GiftItem item) => _save(
    'GIFT_ITEM',
    item.id,
    item.toJson(),
    item.updatedAt,
    image: item.pendingImage,
    clearImage: item.clearImage || item.deleted,
    removedImageId: item.removedImageId ?? item.imageId,
  );

  Future<void> _save(
    String entity,
    String key,
    Map<String, Object?> payload,
    int updatedAt, {
    Uint8List? image,
    bool clearImage = false,
    String? removedImageId,
  }) async {
    if ((image != null || clearImage) && client.storage != null) {
      await client.queueUserData([
        {
          'entity': entity,
          'entityKey': key,
          'payload': payload,
          'updatedAt': updatedAt,
        },
      ]);
      if (clearImage) {
        await client.queueImageRemoval(entity, key, removedImageId);
      } else {
        await client.queueImage(entity, key, image!);
      }
      await client.flushPending();
      if (!_disposed) notifyListeners();
      return;
    }
    await client.writeUserData([
      {
        'entity': entity,
        'entityKey': key,
        'payload': payload,
        'updatedAt': updatedAt,
      },
    ]);
    if (!_disposed) notifyListeners();
  }

  String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  /// 测试里直接改列表后通知页面刷新。
  void notify() => notifyListeners();

  /// 测试注入已有数据，页面不再向后端拉取。
  void markLoaded() => _loaded = true;
}

/// 仅用于测试里构造记录，避免各处手写 JSON。
String preferenceJson(PreferenceItem item) => jsonEncode(item.toJson());
