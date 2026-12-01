import 'dart:convert';

import 'package:ling_core/ling_core.dart' as core;

import '../timewall/marks.dart';
import '../timewall/time_wall_data.dart';
import 'design_glyphs.dart';

const emotionFamilies = {
  core.EmotionColorFamily.WARM_YELLOW: ('warm', '暖黄系'),
  core.EmotionColorFamily.PINK: ('pink', '粉红系'),
  core.EmotionColorFamily.LIGHT_GREEN: ('green', '浅绿系'),
  core.EmotionColorFamily.LIGHT_BLUE: ('blue', '浅蓝系'),
  core.EmotionColorFamily.ORANGE_RED: ('orange', '橙红系'),
  core.EmotionColorFamily.GRAY_BROWN: ('ash', '灰褐系'),
};

core.EmotionTint dayTint(DayRecord day) {
  final type = day.emotionType;
  return type == null || !day.countsInAggregate
      ? const core.EmotionTint.neutral()
      : core.EmotionService.tintOf(type, day.emotionScore ?? 0, day.status);
}

String tintColor(core.EmotionTint tint) {
  final family = emotionFamilies[tint.family]?.$1;
  if (family == null) return 'var(--emo-none)';
  final strength = 83 - (tint.brightness?.index ?? 3) * 15;
  return 'color-mix(in oklch,var(--emo-$family) $strength%,var(--surf-c))';
}

String designWeather(core.WeatherType weather, {int size = 16}) =>
    '<span class="wxi" style="--wx-size:${size}px" role="img" aria-label="${weatherLabel(weather)}">'
    '<svg viewBox="0 0 24 24">${designWeatherGlyphs[weather.name]}</svg></span>';

String designCover(DayRecord day, {bool unavailable = false}) {
  if (unavailable) return '<div class="dc-art ph"><span>待评估</span></div>';
  final photo = coverPhoto(day);
  if (photo.isNotEmpty)
    return '<div class="dc-art photo">$photo<span class="cover-tint"></span></div>';
  return '<div class="dc-art auto"><i class="l1"></i><i class="l2"></i><i class="l3"></i></div>';
}

String coverPhoto(DayRecord day) {
  final bytes = day.coverBytes;
  if (bytes == null || bytes.length < 12) return '';
  final mime = switch (bytes.take(4).toList()) {
    [137, 80, 78, 71] => 'png',
    [255, 216, 255, _] => 'jpeg',
    [71, 73, 70, 56] => 'gif',
    [82, 73, 70, 70]
        when ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP' =>
      'webp',
    _ => null,
  };
  if (mime == null) return '';
  return '<img class="cover-photo" alt="" loading="lazy" src="data:image/$mime;base64,${base64Encode(bytes)}">';
}
