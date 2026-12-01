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
}
