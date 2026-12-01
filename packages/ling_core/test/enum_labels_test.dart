// 枚举成员与需求文档 14 章逐名对照。成员集合来自 tests/check_enums.py 生成的 enum_snapshot.json。
// check_enums.py 对中文成员只比较数量，逐名与顺序在此断言。

import 'dart:convert';
import 'dart:io';

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

void main() {
  final snapshot =
      jsonDecode(File('../../tests/enum_snapshot.json').readAsStringSync())
          as Map<String, dynamic>;
  final docEnums = (snapshot['enums'] as Map).cast<String, dynamic>();

  List<String> docMembers(String name) =>
      ((docEnums[name] as Map)['members'] as List).cast<String>();

  // 需求文档以中文或数字列出成员的枚举，代码以 label 承载文档取值。
  final labelled = <String, List<String>>{
    'PreferenceCategory': [for (final v in PreferenceCategory.values) v.label],
    'StarLevel': [for (final v in StarLevel.values) v.label],
    'GiftCategory': [for (final v in GiftCategory.values) v.label],
    'GiftOccasion': [for (final v in GiftOccasion.values) v.label],
    'BudgetRange': [for (final v in BudgetRange.values) v.label],
    'EmotionType': [for (final v in EmotionType.values) v.label],
    'MessageType': [for (final v in MessageType.values) v.label],
  };

  for (final entry in labelled.entries) {
    test('${entry.key} 的 label 与需求文档逐项一致', () {
      expect(entry.value, docMembers(entry.key));
    });
  }

  test('CalendarSystem 的成员名与需求文档逐项一致', () {
    expect([for (final value in CalendarSystem.values) value.name],
        docMembers('CalendarSystem'));
  });

  test('中文枚举可按 label 反查', () {
    for (final v in EmotionType.values) {
      expect(EmotionType.fromLabel(v.label), v);
    }
    for (final v in GiftCategory.values) {
      expect(GiftCategory.fromLabel(v.label), v);
    }
    expect(EmotionType.fromLabel('不存在'), isNull);
  });

  test('消息类型按成员名解析，未知类型归入 OTHER', () {
    expect(MessageType.parse('VOICE'), MessageType.VOICE);
    expect(MessageType.parse('NEW_TYPE'), MessageType.OTHER);
    expect(MessageType.parse(null), MessageType.OTHER);
  });
}
