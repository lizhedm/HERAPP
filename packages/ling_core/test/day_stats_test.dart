// StatsService.compute 的组合行为，以及规则版本与 fixtures 一致。
// 单项规则的端点断言在 stats_test.dart 与 balance_test.dart。

import 'package:ling_core/ling_core.dart';
import 'package:test/test.dart';

import 'oracle.dart';

StatMessage _m(String who, num t, [MessageType type = MessageType.TEXT, String content = '嗯']) =>
    StatMessage(senderId: who, timestampSeconds: t, type: type, content: content);

void main() {
  const stats = StatsService();

  test('规则版本与 oracle fixtures 一致', () {
    expect(kRuleVersion, fixtureRuleVersion());
  });

  test('空日与仅系统消息的日期统计为空', () {
    for (final msgs in [<StatMessage>[], [_m('me', 0, MessageType.SYSTEM)]]) {
      final s = stats.compute(msgs, sides: ('me', 'ta'));
      expect(s.isEmpty, isTrue);
      expect(s.charCount, isNull);
      expect(s.segmentCount, isNull);
      expect(s.balance, isNull);
    }
  });

  test('一天的统计项与沟通比', () {
    final msgs = [
      _m('ta', 60, MessageType.TEXT, '你在干嘛'),
      _m('me', 0, MessageType.TEXT, ' 早 '),
      _m('me', 120, MessageType.STICKER, '<xml/>'),
      _m('ta', 150, MessageType.SYSTEM, '撤回了一条消息'),
      // 间隔 3600 秒，新段由 ta 发起。
      _m('ta', 3720, MessageType.TEXT, '晚安'),
      _m('me', 3780, MessageType.TEXT, '晚安呀'),
    ];
    final s = stats.compute(msgs, sides: ('me', 'ta'));
    expect(s.messageCount, 5);
    expect(s.charCount, 1 + 4 + 2 + 3);
    expect(s.countBySide, {'me': 3, 'ta': 2});
    expect(s.charsBySide, {'me': 4, 'ta': 6});
    expect(s.firstMessageAt, 0);
    expect(s.lastMessageAt, 3780);
    expect(s.segmentCount, 2);
    expect(s.longestSegmentLength, 3);
    // 换人回复的间隔：ta 60、me 60、me 60。
    expect(s.replyGapMedianSeconds, 60);
    // 投入 min(条数 80, 字数 80)=80，发起 1:1 得 100，响应中位 60:60 得 100，
    // 接续 me 1/1 与 ta 2/2 均为 1 得 100。0.30×80 + 0.25×100 + 0.25×100 + 0.20×100 = 94。
    expect(s.balance, 94);
  });

  test('同一秒的消息按 id 排序，与导出端一致', () {
    StatMessage m(String id, String who, num t) =>
        StatMessage(id: id, senderId: who, timestampSeconds: t, type: MessageType.TEXT, content: '嗯');
    final a = [m('1', 'me', 0), m('2', 'ta', 10), m('3', 'me', 10), m('4', 'ta', 40)];
    final b = [a[3], a[2], a[1], a[0]];
    final sa = stats.compute(a, sides: ('me', 'ta'));
    final sb = stats.compute(b, sides: ('me', 'ta'));
    expect(sb.replyGapMedianSeconds, sa.replyGapMedianSeconds);
    expect(sb.balance, sa.balance);
    // 按 id 排序后换人间隔为 10、0、30，中位数 10。
    expect(sa.replyGapMedianSeconds, 10);
  });

  test('ISO 周跨年归属', () {
    expect(TrendService.isoWeekOf(CalendarDate(2026, 12, 31)).key, '2026-W53');
    expect(TrendService.isoWeekOf(CalendarDate(2027, 1, 3)).key, '2026-W53');
    expect(TrendService.isoWeekOf(CalendarDate(2027, 1, 4)).key, '2027-W01');
    final w46 = TrendService.isoWeekOf(CalendarDate(2026, 11, 11));
    expect(w46.key, '2026-W46');
    expect(w46.monday, CalendarDate(2026, 11, 9));
    expect(w46.sunday, CalendarDate(2026, 11, 15));
  });
}
