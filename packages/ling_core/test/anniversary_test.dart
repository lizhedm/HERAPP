import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

void main() {
  const service = AnniversaryService();

  test('每周重复按间隔命中，目标日前不命中', () {
    const anniversary = Anniversary(
      id: 'weekly',
      name: '周纪念',
      targetDate: '2026-01-05',
      repeatUnit: AnniversaryRepeatUnit.WEEK,
      repeatInterval: 2,
    );
    expect(service.occursOn(anniversary, DateTime(2026, 1, 5)), isTrue);
    expect(service.occursOn(anniversary, DateTime(2026, 1, 12)), isFalse);
    expect(service.nextOnOrAfter(anniversary, DateTime(2026, 1, 6)),
        DateTime(2026, 1, 19));
  });

  test('月底与闰日重复以原目标日为锚点', () {
    const monthly = Anniversary(
      id: 'monthly',
      name: '月纪念',
      targetDate: '2026-01-31',
      repeatUnit: AnniversaryRepeatUnit.MONTH,
    );
    expect(service.nextOnOrAfter(monthly, DateTime(2026, 2, 1)),
        DateTime(2026, 2, 28));
    expect(service.nextOnOrAfter(monthly, DateTime(2026, 3, 1)),
        DateTime(2026, 3, 31));

    const yearly = Anniversary(
      id: 'yearly',
      name: '闰日',
      targetDate: '2024-02-29',
      repeatUnit: AnniversaryRepeatUnit.YEAR,
    );
    expect(service.nextOnOrAfter(yearly, DateTime(2025, 1, 1)),
        DateTime(2025, 2, 28));
    expect(service.nextOnOrAfter(yearly, DateTime(2028, 1, 1)),
        DateTime(2028, 2, 29));
  });

  test('不重复的过去日期保留最近发生日', () {
    const anniversary =
        Anniversary(id: 'once', name: '相识', targetDate: '2025-03-01');
    expect(service.nextOnOrAfter(anniversary, DateTime(2026, 1, 1)), isNull);
    expect(service.previousOnOrBefore(anniversary, DateTime(2026, 1, 1)),
        DateTime(2025, 3, 1));
  });

  test('农历九月二十八每年按当年农历转换为公历命中', () {
    const anniversary = Anniversary(
      id: 'lunar-1996',
      name: '纪念日',
      targetDate: '1996-09-28',
      calendar: CalendarSystem.LUNAR,
      repeatUnit: AnniversaryRepeatUnit.YEAR,
    );
    expect(service.nextOnOrAfter(anniversary, DateTime(2026, 1, 1)),
        DateTime(2026, 11, 6));
    expect(service.occursOn(anniversary, DateTime(2026, 11, 6)), isTrue);
    expect(service.occursOn(anniversary, DateTime(2026, 9, 28)), isFalse);
    expect(service.previousOnOrBefore(anniversary, DateTime(2026, 11, 6)),
        DateTime(2026, 11, 6));
  });

  test('农历闰月周年在下一次闰月超过两年时仍可找到', () {
    const anniversary = Anniversary(
      id: 'leap',
      name: '闰月纪念',
      targetDate: '2025-06-01',
      calendar: CalendarSystem.LUNAR,
      lunarLeapMonth: true,
      repeatUnit: AnniversaryRepeatUnit.YEAR,
    );
    final next = service.nextOnOrAfter(anniversary, DateTime(2026, 1, 1));
    expect(next, isNotNull);
    expect(next!.year, greaterThan(2028));
  });

  test('固定天数节点多选且不改变原有年度重复', () {
    const anniversary = Anniversary(
      id: 'milestones',
      name: '相识',
      targetDate: '2024-01-01',
      repeatUnit: AnniversaryRepeatUnit.YEAR,
      milestoneDays: [100, 200, 520],
    );
    expect(service.milestoneDate(anniversary, 100), DateTime(2024, 4, 10));
    expect(service.occursOn(anniversary, DateTime(2024, 4, 10)), isTrue);
    expect(service.occursOn(anniversary, DateTime(2024, 7, 19)), isTrue);
    expect(service.occursOn(anniversary, DateTime(2025, 1, 1)), isTrue);
    expect(service.nextOnOrAfter(anniversary, DateTime(2024, 4, 1)),
        DateTime(2024, 4, 10));
    expect(service.nextRegularOnOrAfter(anniversary, DateTime(2024, 4, 1)),
        DateTime(2025, 1, 1));
    expect(service.previousOnOrBefore(anniversary, DateTime(2024, 4, 11)),
        DateTime(2024, 4, 10));
  });

  test('农历固定天数以原始目标日的公历起点计算', () {
    const anniversary = Anniversary(
      id: 'lunar-milestone',
      name: '相识',
      targetDate: '1996-09-28',
      calendar: CalendarSystem.LUNAR,
      repeatUnit: AnniversaryRepeatUnit.YEAR,
      milestoneDays: [100],
    );
    expect(service.targetSolarDate(anniversary), DateTime(1996, 11, 8));
    expect(service.milestoneDate(anniversary, 100), DateTime(1997, 2, 16));
    expect(service.nextRegularOnOrAfter(anniversary, DateTime(2026, 1, 1)),
        DateTime(2026, 11, 6));
  });
}
