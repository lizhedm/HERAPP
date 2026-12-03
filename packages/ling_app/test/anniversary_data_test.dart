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

  test('时间线合并同日小本本与纪念日，保留全部历史小本本并排除远期目标日', () {
    final groups = TimelineService().build(
      days: const [
        DayRecord(
          date: '2024-01-03',
          synced: true,
          messageCount: 1,
          note: '很久以前的小本本',
        ),
        DayRecord(
          date: '2026-12-15',
          synced: true,
          messageCount: 1,
          note: '今天的小本本',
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
    expect(groups[1].note!.note, '今天的小本本');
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

  test('时间线按当年公历日期展示农历周年并标注原农历日', () {
    const anniversary = core.Anniversary(
      id: 'lunar',
      name: '相识',
      targetDate: '1996-09-28',
      calendar: core.CalendarSystem.LUNAR,
      repeatUnit: core.AnniversaryRepeatUnit.YEAR,
    );
    final groups = const TimelineService().build(
      days: const [],
      anniversaries: const [anniversary],
      today: DateTime(2026, 11, 1),
    );
    expect(groups.first.date, '2026-11-06');
    expect(groups.first.anniversaries.single.daysFromToday, 5);
    expect(groups.last.date, '1996-11-08');
    expect(anniversary.targetDate, '1996-09-28');
  });

  test('旧版农历记录从公历存储值迁移为农历原值', () {
    final items = AnniversaryRepository.fromPage(
      const UserDataPage([
        UserDataRecord(
          entity: 'ANNIVERSARY',
          key: 'legacy',
          payload: {
            'name': '相识',
            'targetDate': '1996-11-08',
            'calendar': 'LUNAR',
            'repeatUnit': 'YEAR',
          },
          updatedAt: 1,
        ),
      ]),
    );
    expect(items.single.targetDate, '1996-09-28');
    expect(
      const core.AnniversaryService().nextOnOrAfter(
        items.single,
        DateTime(2026, 1, 1),
      ),
      DateTime(2026, 11, 6),
    );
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
    expect(groups.map((group) => group.date), ['2026-01-01', '2020-01-01']);
  });

  test('每周重复纪念日在未来90天内的每个发生日都进入时间线', () {
    final groups = const TimelineService().build(
      days: const [],
      anniversaries: const [
        core.Anniversary(
          id: 'weekly',
          name: '每周约会',
          targetDate: '2026-11-25',
          repeatUnit: core.AnniversaryRepeatUnit.WEEK,
        ),
      ],
      today: DateTime(2026, 12, 2),
    );
    expect(groups.length, 14);
    expect(groups.last.date, '2026-11-25');
    expect(groups.first.date, '2027-02-24');
    expect(
      groups.every((group) => group.anniversaries.single.item.id == 'weekly'),
      isTrue,
    );
  });

  test('有未来重复日时仍保留纪念日原始目标日', () {
    final groups = const TimelineService().build(
      days: const [],
      anniversaries: const [
        core.Anniversary(
          id: 'annual',
          name: '相识',
          targetDate: '2025-12-01',
          repeatUnit: core.AnniversaryRepeatUnit.YEAR,
        ),
      ],
      today: DateTime(2026, 11, 1),
    );
    expect(groups.map((group) => group.date), ['2026-12-01', '2025-12-01']);
  });

  test('重复日与固定天数节点重合时只显示同一纪念日一次', () {
    final groups = const TimelineService().build(
      days: const [],
      anniversaries: const [
        core.Anniversary(
          id: 'weekly-milestone',
          name: '相识',
          targetDate: '2026-11-25',
          repeatUnit: core.AnniversaryRepeatUnit.WEEK,
          milestoneDays: [7],
        ),
      ],
      today: DateTime(2026, 12, 2),
    );
    final today = groups.singleWhere((group) => group.date == '2026-12-02');
    expect(today.anniversaries, hasLength(1));
    expect(today.anniversaries.single.milestoneDays, 7);
  });

  test('时间线在不同日期分别展示已选固定天数节点', () {
    const item = core.Anniversary(
      id: 'milestones',
      name: '相识',
      targetDate: '2026-01-01',
      milestoneDays: [100, 200, 300],
    );
    final first = const TimelineService().build(
      days: const [],
      anniversaries: const [item],
      today: DateTime(2026, 4, 1),
    );
    expect(first.first.date, '2026-04-11');
    expect(first.first.anniversaries.single.milestoneDays, 100);
    expect(first.last.date, '2026-01-01');
    final second = const TimelineService().build(
      days: const [],
      anniversaries: const [item],
      today: DateTime(2026, 5, 1),
    );
    expect(second.first.date, '2026-07-20');
    expect(second.first.anniversaries.single.milestoneDays, 200);
    expect(second.last.date, '2026-01-01');
  });

  test('固定天数多选写入并从共享数据恢复', () async {
    final client = _AnniversaryClient();
    final saved = await AnniversaryRepository(client).save(
      const core.Anniversary(
        id: 'a',
        name: '相识',
        targetDate: '2026-01-01',
        milestoneDays: [100, 520],
      ),
    );
    expect(saved.milestoneDays, [100, 520]);
    expect((client.changes.single['payload'] as Map)['milestoneDays'], [
      100,
      520,
    ]);
    final loaded = AnniversaryRepository.fromPage(
      UserDataPage([
        UserDataRecord(
          entity: 'ANNIVERSARY',
          key: 'a',
          payload: (client.changes.single['payload'] as Map)
              .cast<String, Object?>(),
          updatedAt: saved.updatedAt,
        ),
      ]),
    );
    expect(loaded.single.milestoneDays, [100, 520]);
  });

  test('旧记录和异常节点数据按固定选项规范化读取', () {
    final items = AnniversaryRepository.fromPage(
      const UserDataPage([
        UserDataRecord(
          entity: 'ANNIVERSARY',
          key: 'old',
          payload: {'name': '旧记录', 'targetDate': '2026-01-01'},
          updatedAt: 1,
        ),
        UserDataRecord(
          entity: 'ANNIVERSARY',
          key: 'mixed',
          payload: {
            'name': '混合',
            'targetDate': '2026-01-01',
            'milestoneDays': [520, 520, 999, 100],
          },
          updatedAt: 2,
        ),
      ]),
    );
    expect(items.first.milestoneDays, isEmpty);
    expect(items.last.milestoneDays, [100, 520]);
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
