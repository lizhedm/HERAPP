import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/memory/anniversary_data.dart';
import 'package:ling_app/memory/anniversary_repository.dart';
import 'package:ling_app/api/ling_client.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_core/ling_core.dart' as core;

void main() {
  test('纪念日新增和删除复用同一个共享实体键', () async {
    final client = _AnniversaryClient();
    final repository = AnniversaryRepository(client);
    final created = await repository.save(
      const core.Anniversary(
        id: '',
        name: '相识',
        targetDate: '2026-12-25',
        calendar: core.CalendarSystem.LUNAR,
        repeatUnit: core.AnniversaryRepeatUnit.YEAR,
      ),
    );
    expect(created.id, isNotEmpty);
    expect(client.changes.single['entity'], 'ANNIVERSARY');
    expect((client.changes.single['payload'] as Map)['calendar'], 'LUNAR');
    await repository.delete(created);
    expect(client.changes.last['entityKey'], created.id);
    expect((client.changes.last['payload'] as Map)['deleted'], true);
  });

  test('连续编辑及删除使用严格递增的回写时间戳', () async {
    final client = _AnniversaryClient();
    final repository = AnniversaryRepository(client);
    final updated = await repository.save(
      core.Anniversary(
        id: 'same',
        name: '改名',
        targetDate: '2026-12-25',
        updatedAt: DateTime.now().millisecondsSinceEpoch + 10000,
      ),
    );
    expect(
      updated.updatedAt,
      greaterThan(DateTime.now().millisecondsSinceEpoch + 9000),
    );
    await repository.delete(updated);
    expect(client.changes.last['updatedAt'], greaterThan(updated.updatedAt));
  });

  test('时间线合并同日备注与纪念日，保留全部历史备注并排除远期目标日', () {
    final groups = TimelineService().build(
      days: const [
        DayRecord(
          date: '2024-01-03',
          synced: true,
          messageCount: 1,
          note: '很久以前的备注',
        ),
        DayRecord(
          date: '2026-12-15',
          synced: true,
          messageCount: 1,
          note: '今天的备注',
        ),
        DayRecord(date: '2026-12-14', synced: true, messageCount: 1),
      ],
      anniversaries: const [
        core.Anniversary(id: 'same', name: '相识', targetDate: '2026-12-15'),
        core.Anniversary(id: 'soon', name: '旅行', targetDate: '2027-01-01'),
        core.Anniversary(id: 'far', name: '远期', targetDate: '2027-05-01'),
        core.Anniversary(id: 'past', name: '过去', targetDate: '2025-02-01'),
      ],
      today: DateTime(2026, 12, 1),
    );

    expect(groups.map((group) => group.date), [
      '2027-01-01',
      '2026-12-15',
      '2025-02-01',
      '2024-01-03',
    ]);
    expect(groups[1].note!.note, '今天的备注');
    expect(groups[1].anniversaries.single.item.name, '相识');
    expect(groups[0].anniversaries.single.daysFromToday, 31);
    expect(groups[2].anniversaries.single.daysFromToday, lessThan(0));
  });

  test('农历正月初一转换为同一日公历并能反向展示', () {
    final solar = AnniversaryCalendar.toSolar(2026, 1, 1);
    expect(solar, DateTime(2026, 2, 17));
    final lunar = AnniversaryCalendar.fromSolar(solar);
    expect((lunar.year, lunar.month, lunar.day), (2026, 1, 1));
  });

  test('已有历史发生日的重复纪念日，在下一次发生日超出窗口时显示最近一次', () {
    final groups = const TimelineService().build(
      days: const [],
      anniversaries: const [
        core.Anniversary(
          id: 'annual',
          name: '相识',
          targetDate: '2020-01-01',
          repeatUnit: core.AnniversaryRepeatUnit.YEAR,
        ),
      ],
      today: DateTime(2026, 2, 1),
    );
    expect(groups.single.date, '2026-01-01');
  });
}

class _AnniversaryClient extends LingClient {
  _AnniversaryClient()
    : super(baseUrl: 'https://fixture.test', token: 'fixture');

  final changes = <Map<String, Object?>>[];

  @override
  Future<void> writeUserData(List<Map<String, Object?>> batch) async {
    changes.addAll(batch);
  }
}
