import 'package:flutter_test/flutter_test.dart';
import 'package:ling_app/settings/display_preferences.dart';
import 'package:ling_app/timewall/time_wall_data.dart';
import 'package:ling_app/trend/trend_data.dart';
import 'package:ling_core/ling_core.dart' as core;

void main() {
  test('互动字数只统计中文字数', () {
    expect(core.StatsService.textLength('你好 ABC 123!?'), 2);
    expect(core.StatsService.textLength('  春天来了  '), 4);
  });

  test('天气图标按总分区间映射且天气分显示总分', () {
    const day = DayRecord(
      date: '2026-12-02',
      synced: true,
      messageCount: 20,
      status: core.EvaluationStatus.SUCCESS,
      overallScore: 87,
      emotionScore: 70,
      intimacyScore: 70,
      balance: 70,
    );
    expect(day.weatherScore(), 87);
    expect(day.weather(const core.WeatherService()), core.WeatherType.SUNNY);
  });

  test('互动趋势提供总字数、总条数和回复间隔中位数', () {
    const day = DayRecord(
      date: '2026-12-02',
      synced: true,
      messageCount: 20,
      interaction: {
        'messageCount': 20,
        'charCount': 18,
        'meCount': 8,
        'taCount': 12,
        'replyGapMedianSeconds': 42,
      },
    );
    const series = TrendSeries();
    expect(series.valueOf(day, core.TrendMetric.CHAR_COUNT), 18);
    expect(
      series.valueOf(day, core.TrendMetric.REPLY_GAP_MEDIAN),
      42,
    );
    expect(TrendSeries.interactionMetrics.map((item) => item.$1), [
      core.TrendMetric.MESSAGE_COUNT,
      core.TrendMetric.CHAR_COUNT,
      core.TrendMetric.REPLY_GAP_MEDIAN,
    ]);
  });

  test('显示偏好分别保存评分趋势和互动统计默认指标', () {
    final preferences = DisplayPreferences();
    addTearDown(preferences.dispose);
    preferences.setScoreMetric(core.TrendMetric.EMOTION_SCORE);
    preferences.setInteractionMetric(core.TrendMetric.CHAR_COUNT);
    expect(preferences.scoreMetric, core.TrendMetric.EMOTION_SCORE);
    expect(preferences.interactionMetric, core.TrendMetric.CHAR_COUNT);
  });
}
