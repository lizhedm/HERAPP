import 'package:ling_core/ling_core.dart' as core;

import 'preference_store.dart';

/// 喜好筛选。任一维度为空表示该维度不限制，维度之间取交集（需求 10.8）。
class PreferenceFilter {
  Set<core.PreferenceType> types = {};
  Set<core.PreferenceCategory> categories = {};
  Set<String> customCategories = {};
  Set<core.StarLevel> stars = {};
  Set<core.CommonPreferenceStatus> commons = {};
  bool? giftAdded;
  bool? hasImage;

  bool get active =>
      types.isNotEmpty ||
      customCategories.isNotEmpty ||
      categories.isNotEmpty ||
      stars.isNotEmpty ||
      commons.isNotEmpty ||
      giftAdded != null ||
      hasImage != null;

  void reset() {
    types.clear();
    customCategories.clear();
    categories.clear();
    stars.clear();
    commons.clear();
    giftAdded = null;
    hasImage = null;
  }

  List<PreferenceItem> apply(List<PreferenceItem> items) {
    return [
      for (final item in items)
        if (_matches(item)) item,
    ];
  }

  bool _matches(PreferenceItem item) {
    if (types.isNotEmpty && !types.contains(item.type)) return false;
    if ((categories.isNotEmpty || customCategories.isNotEmpty) &&
        !(item.customCategoryId == null
            ? categories.contains(item.category)
            : customCategories.contains(item.customCategoryId)))
      return false;
    if (stars.isNotEmpty && !stars.contains(item.stars)) return false;
    if (commons.isNotEmpty && !commons.contains(item.common)) return false;
    if (giftAdded != null && item.giftAdded != giftAdded) return false;
    if (hasImage != null && item.hasImage != hasImage) return false;
    return true;
  }
}

/// 礼物筛选。主列表与归档视图共用，归档由调用方先分开（需求 11.6）。
class GiftFilter {
  Set<core.GiftStatus> statuses = {};
  Set<core.GiftCategory> categories = {};
  Set<core.Priority> priorities = {};
  Set<core.GiftLevel> levels = {};
  Set<core.GiftOccasion> occasions = {};
  Set<core.BudgetRange> budgets = {};
  bool? linked;

  bool get active =>
      statuses.isNotEmpty ||
      categories.isNotEmpty ||
      priorities.isNotEmpty ||
      levels.isNotEmpty ||
      occasions.isNotEmpty ||
      budgets.isNotEmpty ||
      linked != null;

  void reset() {
    statuses.clear();
    categories.clear();
    priorities.clear();
    levels.clear();
    occasions.clear();
    budgets.clear();
    linked = null;
  }

  List<GiftItem> apply(List<GiftItem> items) {
    return [
      for (final item in items)
        if ((statuses.isEmpty || statuses.contains(item.status)) &&
            (categories.isEmpty || categories.contains(item.category)) &&
            (priorities.isEmpty || priorities.contains(item.priority)) &&
            (levels.isEmpty || levels.contains(item.level)) &&
            (occasions.isEmpty || occasions.contains(item.occasion)) &&
            (budgets.isEmpty || budgets.contains(item.budget)) &&
            (linked == null || (item.preferenceId != null) == linked))
          item,
    ];
  }
}
