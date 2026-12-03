import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import 'marks.dart';
import 'month_view.dart';
import 'time_wall_data.dart';

DesignPage designYears(
  List<YearSummary> years,
  ValueChanged<int> open,
  VoidCallback? settings,
) {
  final page = DesignPage('years');
  page.html =
      designHeader('时间墙') +
      '<div class="content readable">${years.isEmpty ? page.empty('还没有聊天记录', '同步完成后，聊天记录会按年月展示。', '查看同步状态', settings) : years.map((year) {
              return '<article class="yearcard" role="button" tabindex="0" ${page.action(() => open(year.year))}>'
                  '<span class="yc-y num">${year.year}</span><div class="yc-main">'
                  '<p>有记录 ${year.monthsWithRecords} 个月 · 共 ${year.totalDays} 天</p>'
                  '<div class="yc-nums">${_number('平均总分', year.averageOverall)}${_number('平均亲密度', year.averageIntimacy)}</div>'
                  '<div class="yc-spark" aria-hidden="true">${List.generate(12, (index) {
                    final count = year.daysByMonth[index + 1] ?? 0;
                    return '<i class="${count == 0 ? 'off' : ''}" style="height:${count == 0 ? 3 : (6 + count / 31 * 12).round()}px"></i>';
                  }).join()}</div></div>${designIcon('chevR', size: 17)}</article>';
            }).join()}</div>';
  return page;
}

DesignPage designMonths(
  int year,
  List<MonthCell> months,
  ValueChanged<int> open,
  VoidCallback back,
) {
  final page = DesignPage('months-$year');
  page.html =
      designHeader(
        '选择月份',
        subtitle: '$year 年',
        leading: page.iconButton(designIcon('back'), '返回', back),
      ) +
      '<div class="content readable"><div class="mgrid">${months.map((month) {
        return '<button type="button" class="mcell${month.hasRecords ? '' : ' off'}" '
            '${month.hasRecords ? page.action(() => open(month.month)) : 'disabled'}>'
            '<span class="mc-m num">${month.month}<em>月</em></span>'
            '<span class="mc-d">${month.hasRecords ? '${month.recordedDays} 天' : '无记录'}</span>'
            '${month.hasRecords ? '<span class="mc-wx">${designWeather(month.weather)}'
                      '<b class="mc-avg num">${scoreText(month.averageOverall)}</b></span>' : ''}</button>';
      }).join()}</div></div>';
  return page;
}

DesignPage designMonth({
  required int year,
  required int month,
  required List<DayRecord> days,
  required PeriodSummary summary,
  required MonthCardStates states,
  required bool hidden,
  required VoidCallback previous,
  required VoidCallback next,
  required VoidCallback selectMonth,
  required ValueChanged<DayRecord> toggle,
  required ValueChanged<DayRecord> open,
  required ValueChanged<DayRecord> actions,
  WeekFocus? focus,
  VoidCallback? showMonth,
}) {
  final first = days
      .where((day) => focus?.dates.contains(day.date) ?? false)
      .firstOrNull;
  final page = DesignPage(
    'month-$year-$month',
    focusId: first == null ? null : 'day-${first.date}',
  );
  page.html =
      '<header class="monthbar">${page.period('$year 年 $month 月', '', previous, next, onLabel: selectMonth)}'
      '<div class="mb-body"><div class="mb-wx">${designWeather(summary.weather, size: 28)}<span class="mb-wxn">${weatherLabel(summary.weather)}</span></div>'
      '<div class="mb-stat">${_number('平均总分', summary.averageOverall)}'
      '${_number('平均亲密度', summary.averageIntimacy)}${_number('已评估', summary.evaluatedDays)}'
      '${_number('同步天数', summary.recordedDays)}</div></div></header>'
      '${focus == null ? '' : '<div class="weekbar"><div class="wk-tx"><b>${designText(focus.label)}</b>'
                '<em>${weatherLabel(focus.weather)} · 均分 ${scoreText(focus.averageOverall)}</em></div>'
                '${page.button('显示全月', showMonth, css: 'btn sm')}</div>'}'
      '<div class="content flush tight"><div class="wall">${days.map((day) => _day(page, day, states.of(day.date), hidden || day.hidden, focus?.dates.contains(day.date) ?? false, () => toggle(day), () => open(day), () => actions(day))).join()}</div></div>';
  return page;
}

String _number(String label, int? value) =>
    '<div><i>$label</i><b class="num">${scoreText(value)}</b></div>';

String _day(
  DesignPage page,
  DayRecord day,
  core.CardState face,
  bool hidden,
  bool focus,
  VoidCallback toggle,
  VoidCallback open,
  VoidCallback hold,
) {
  final quiet = day.isQuiet;
  final active = day.synced && !quiet;
  final cover = active && face == core.CardState.COVER;
  final weather = day.weather(const core.WeatherService());
  final tint = tintColor(dayTint(day));
  final score =
      '<span class="dc-nums">总分 ${scoreText(day.overallScore)} · 亲密度 ${scoreText(day.intimacyScore)}</span>';
  final summary = hidden ? '内容已隐藏' : day.displaySummary ?? '暂无总结';
  final classes = [
    'daycard',
    'st-${face.name}',
    if (cover && day.evaluated) 'has-art',
    if (focus) 'wk',
    if (quiet) 'is-nomsg',
    if (!day.synced) 'is-unsync',
  ];
  final label =
      '${day.date} ${quiet
          ? '当日无消息'
          : !day.synced
          ? '未同步'
          : cover
          ? '封面'
          : '一句话总结'}';
  return '<article id="day-${designText(day.date)}" class="${classes.join(' ')}" tabindex="0" '
      'role="button" aria-label="${designText(label)}" ${page.action(active ? toggle : open)} ${page.action(hold, event: 'hold')} '
      'style="--c-base:$tint;--c-hi:var(--surf-c-high)"'
      '${active && !day.evaluated ? ' data-fallback="1"' : ''}>'
      '${cover ? '${designCover(day, unavailable: !day.evaluated)}<span class="dc-veil"></span>' : ''}'
      '<div class="dc-head${cover ? ' on-art' : ''}"><span class="dc-date num">${day.day}</span>'
      '${active ? '<span class="dc-wx">${designWeather(weather)}</span>' : ''}</div>'
      '<div class="dc-marks">${day.favorite ? '<span class="mk fav" title="已收藏">${designIcon('mark', size: 11)}</span>' : ''}'
      '${day.hasNote && !hidden ? '<span class="mk note" title="有小本本">${designIcon('note', size: 11)}</span>' : ''}'
      '${day.highlight ? '<span class="mk hl" title="高光">${designIcon('star4', size: 11)}</span>' : ''}</div>'
      '${!day.synced || quiet
          ? '<div class="dc-body center"><span class="dc-big num">${day.day}</span>'
                '<span class="dc-flag">${quiet ? '当日无消息' : '未同步'}</span></div>'
          : cover
          ? '<div class="cover-score">$score</div>'
          : '<div class="dc-body"><p class="dc-sum">${designText(summary)}</p>'
                '$score</div>'}'
      '${page.iconButton(_detailArrow, '查看 ${day.date} 详情', open, css: 'dc-go')}</article>';
}

const _detailArrow =
    '<svg viewBox="0 0 24 24" aria-hidden="true"><path class="gx-s" d="M5.4 12h9.4"/>'
    '<path class="gx-h" d="M12.4 7.6 16.8 12l-4.4 4.4"/></svg>';
