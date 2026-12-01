import 'package:ling_core/ling_core.dart' as core;

import '../api/ling_client.dart';

class AnniversaryRepository {
  AnniversaryRepository(this.client);

  final LingClient client;
  static int _nextId = 0;
  int _lastStamp = 0;

  int _timestamp(int previous) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final stamp = [
      now,
      previous + 1,
      _lastStamp + 1,
    ].reduce((a, b) => a > b ? a : b);
    _lastStamp = stamp;
    return stamp;
  }

  Future<List<core.Anniversary>> load() async =>
      fromPage(await client.userData());

  static List<core.Anniversary> fromPage(UserDataPage page) {
    final items = <String, core.Anniversary>{};
    for (final record in page.records) {
      if (record.entity != 'ANNIVERSARY') continue;
      final payload = record.payload;
      if (payload['deleted'] == true) {
        items.remove(record.key);
        continue;
      }
      final name = payload['name'];
      final targetDate = payload['targetDate'];
      if (name is! String ||
          targetDate is! String ||
          DateTime.tryParse(targetDate) == null) {
        continue;
      }
      items[record.key] = core.Anniversary(
        id: record.key,
        name: name,
        targetDate: targetDate,
        calendar:
            core.enumByName(
              core.CalendarSystem.values,
              payload['calendar'] as String?,
            ) ??
            core.CalendarSystem.GREGORIAN,
        repeatUnit:
            core.enumByName(
              core.AnniversaryRepeatUnit.values,
              payload['repeatUnit'] as String?,
            ) ??
            core.AnniversaryRepeatUnit.NONE,
        repeatInterval: ((payload['repeatInterval'] as num?)?.toInt() ?? 1)
            .clamp(1, 1000),
        createdAt: (payload['createdAt'] as num?)?.toInt() ?? record.updatedAt,
        updatedAt: record.updatedAt,
      );
    }
    return items.values.toList()..sort(
      (a, b) => a.createdAt != b.createdAt
          ? a.createdAt.compareTo(b.createdAt)
          : a.id.compareTo(b.id),
    );
  }

  Future<core.Anniversary> save(core.Anniversary item) async {
    final name = item.name.trim();
    if (name.isEmpty || name.runes.length > 20) {
      throw const FormatException('事件名称需为 1-20 字');
    }
    if (DateTime.tryParse(item.targetDate) == null) {
      throw const FormatException('请选择目标日');
    }
    if (item.repeatInterval < 1) throw const FormatException('重复间隔必须为正整数');
    final stamp = _timestamp(item.updatedAt);
    final saved = core.Anniversary(
      id: item.id.isEmpty
          ? 'ann-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_nextId++}'
          : item.id,
      name: name,
      targetDate: item.targetDate,
      calendar: item.calendar,
      repeatUnit: item.repeatUnit,
      repeatInterval: item.repeatUnit == core.AnniversaryRepeatUnit.NONE
          ? 1
          : item.repeatInterval,
      createdAt: item.createdAt == 0 ? stamp : item.createdAt,
      updatedAt: stamp,
    );
    await _write(saved);
    return saved;
  }

  Future<void> delete(core.Anniversary item) => _write(
    core.Anniversary(
      id: item.id,
      name: item.name,
      targetDate: item.targetDate,
      calendar: item.calendar,
      repeatUnit: item.repeatUnit,
      repeatInterval: item.repeatInterval,
      createdAt: item.createdAt,
      updatedAt: _timestamp(item.updatedAt),
      deleted: true,
    ),
  );

  Future<void> _write(core.Anniversary item) => client.writeUserData([
    {
      'entity': 'ANNIVERSARY',
      'entityKey': item.id,
      'payload': {
        'name': item.name,
        'targetDate': item.targetDate,
        'calendar': item.calendar.name,
        'repeatUnit': item.repeatUnit.name,
        'repeatInterval': item.repeatInterval,
        'createdAt': item.createdAt,
        'deleted': item.deleted,
      },
      'updatedAt': item.updatedAt,
    },
  ]);
}
