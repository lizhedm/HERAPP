import 'dart:async';

import 'package:ling_core/ling_core.dart' as core;
import 'package:http/http.dart' show ClientException;

import '../api/ling_client.dart';
import 'time_wall_data.dart';

/// 把后端的清单、评估与封面组装成时间墙的日记录。
///
/// 年视图和月视图只需要清单里的消息条数与评估结果，日文件留到进入日详情时再取。
/// 封面图按 contentHash 缓存：同一张图只下载一次，下载失败的日期保留占位块。
class TimeWallLoader {
  TimeWallLoader(this.client);

  final LingClient client;
  final Map<String, List<int>> _covers = {};
  Map<String, String> _failedDays = const {};
  Map<String, String> get failedDays => _failedDays;
  String? coverVersion;
  String? promptVersion;
  String? today;

  Future<List<DayRecord>> load({
    Set<String>? dates,
    void Function(List<DayRecord>)? onMetadata,
  }) async {
    final (manifest, evaluationList, coverList) = await (
      client.manifest(),
      client.evaluations(),
      client.coverList(),
    ).wait;
    today = manifest.today;
    final evaluations = {for (final item in evaluationList) item.date: item};
    final days = manifest.days
        .where((day) => dates == null || dates.contains(day.date))
        .toList();
    final activeDates = {for (final day in days) day.date};
    final covers = {
      for (final item in coverList.assignments)
        if (activeDates.contains(item.date)) item.date: item,
    };
    onMetadata?.call([
      for (final day in days)
        _record(day, evaluations[day.date], covers[day.date], const {}),
    ]);
    final failures = <String, String>{
      if (dates != null)
        for (final entry in _failedDays.entries)
          if (!dates.contains(entry.key)) entry.key: entry.value,
    };
    final images = await _coverImages(covers.values, failures);
    _failedDays = Map.unmodifiable(failures);
    coverVersion = coverList.version;
    final evaluationDates = evaluations.keys.toList()..sort();
    promptVersion = evaluationDates.reversed
        .map((date) => evaluations[date]?.promptVersion)
        .whereType<String>()
        .firstOrNull;

    return [
      for (final day in days)
        _record(day, evaluations[day.date], covers[day.date], images),
    ];
  }

  /// 同一 coverId 的字节相同，按图下载一次，不按天重复拉取。
  Future<Map<String, List<int>>> _coverImages(
    Iterable<CoverAssignment> covers,
    Map<String, String> failures,
  ) async {
    final images = <String, List<int>>{};
    final failedCovers = <String, String>{};
    for (final cover in covers) {
      if (images.containsKey(cover.coverId)) continue;
      final cached = _covers[cover.contentHash];
      if (cached != null) {
        images[cover.coverId] = cached;
        continue;
      }
      final priorFailure = failedCovers[cover.coverId];
      if (priorFailure != null) {
        failures[cover.date] = priorFailure;
        continue;
      }
      try {
        final bytes = await client.coverBytes(cover.coverId);
        _covers[cover.contentHash] = bytes;
        images[cover.coverId] = bytes;
      } on ApiException catch (error) {
        if (error.unauthorized) rethrow;
        failures[cover.date] = failedCovers[cover.coverId] =
            '封面下载失败（HTTP ${error.statusCode}）';
      } on ClientException {
        failures[cover.date] = failedCovers[cover.coverId] = '封面下载失败，请检查网络';
      }
    }
    return images;
  }

  DayRecord _record(
    ManifestDay day,
    EvaluationDto? evaluation,
    CoverAssignment? cover,
    Map<String, List<int>> images,
  ) {
    final status = core.enumByName(
      core.EvaluationStatus.values,
      evaluation?.status,
    );
    final counts =
        status == core.EvaluationStatus.SUCCESS ||
        status == core.EvaluationStatus.STALE;
    final auto =
        counts &&
        const core.HighlightService().typeOf(
              evaluation?.overallScore ?? 0,
              evaluation?.emotionScore ?? 0,
              evaluation?.intimacyScore ?? 0,
              evaluation?.funMoments.length ?? 0,
            ) !=
            null;
    return DayRecord(
      date: day.date,
      synced: true,
      messageCount: day.messageCount,
      interaction: day.interaction,
      fileHash: day.etag,
      status: status,
      overallScore: evaluation?.overallScore,
      emotionScore: evaluation?.emotionScore,
      intimacyScore: evaluation?.intimacyScore,
      emotionType:
          core.EmotionType.fromLabel(evaluation?.emotionType ?? '') ??
          core.enumByName(core.EmotionType.values, evaluation?.emotionType),
      aiSummary: evaluation?.summary,
      coverBytes: cover == null ? null : images[cover.coverId],
      highlights: evaluation?.highlights ?? const [],
      funMoments: evaluation?.funMoments ?? const [],
      observations: evaluation?.observations ?? const {},
      autoHighlight: auto,
      highlight: auto,
    );
  }
}
