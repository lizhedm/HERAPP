import 'dart:convert';

import '../api/ling_client.dart';
import '../timewall/time_wall_data.dart';

/// 日卡片上用户可编辑的部分，独立于评估结果回写（需求 3.11、4.7-4.9、8.2）。
class DayUserData {
  DayUserData({this.favorite = false, this.userSummary, this.note, this.highlightDeleted = false, this.manualHighlight = false, this.updatedAt = 0});

  final bool favorite;
  final String? userSummary;
  final String? note;

  /// 用户取消了高光标记。自动生成的高光在重新评估前保持删除。
  final bool highlightDeleted;

  /// 用户手动标记为高光，类型固定为综合高光（需求 8.2）。
  final bool manualHighlight;
  final int updatedAt;

  Map<String, Object?> toJson() => {
        'favorite': favorite,
        'userSummary': userSummary,
        'note': note,
        'highlightDeleted': highlightDeleted,
        'manualHighlight': manualHighlight,
      };

  static DayUserData fromPayload(Map<String, Object?> json, int updatedAt) => DayUserData(
        favorite: json['favorite'] as bool? ?? false,
        userSummary: json['userSummary'] as String?,
        note: json['note'] as String?,
        highlightDeleted: json['highlightDeleted'] as bool? ?? false,
        manualHighlight: json['manualHighlight'] as bool? ?? false,
        updatedAt: updatedAt,
      );

  /// 把用户编辑覆盖到聚合出的日期上。
  DayRecord apply(DayRecord day) {
    return day.copyWith(
      favorite: favorite,
      userSummary: userSummary,
      clearUserSummary: userSummary == null,
      note: note,
      clearNote: note == null || note!.trim().isEmpty,
      highlight: manualHighlight || (day.highlight && !highlightDeleted),
    );
  }
}

/// 读取并回写 DAY_CARD_USER_DATA。
class DayUserDataStore {
  DayUserDataStore(this.client);

  final LingClient client;
  final Map<String, DayUserData> byDate = {};

  Future<void> load() async {
    final page = await client.userData();
    byDate.clear();
    for (final record in page.records) {
      if (record.entity == 'DAY_CARD_USER_DATA') {
        byDate[record.key] = DayUserData.fromPayload(record.payload, record.updatedAt);
      }
    }
  }

  DayRecord apply(DayRecord day) => byDate[day.date]?.apply(day) ?? day;

  Future<void> save(DayRecord day, {bool? manualHighlight}) async {
    final previous = byDate[day.date];
    final data = DayUserData(
      favorite: day.favorite,
      userSummary: day.userSummary,
      note: day.note,
      highlightDeleted: !day.highlight,
      manualHighlight: manualHighlight ?? (day.highlight && !day.autoHighlight) || (previous?.manualHighlight ?? false) && day.highlight,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    byDate[day.date] = data;
    await client.writeUserData([
      {'entity': 'DAY_CARD_USER_DATA', 'entityKey': day.date, 'payload': data.toJson(), 'updatedAt': data.updatedAt},
    ]);
  }
}

/// 仅供测试核对回写内容。
String dayUserJson(DayUserData data) => jsonEncode(data.toJson());
