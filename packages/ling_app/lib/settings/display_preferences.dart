import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 仅影响本机显示，随页面进入时应用默认值。
class DisplayPreferences extends ChangeNotifier {
  DisplayPreferences([this._storage])
    : _card =
          core.enumByName(
            core.CardState.values,
            _storage?.getString('display.card'),
          ) ??
          core.CardState.COVER,
      _scoreMetric = _readScoreMetric(_storage),
      _interactionMetric = _readInteractionMetric(_storage),
      _granularity =
          core.enumByName(
            core.TrendGranularity.values,
            _storage?.getString('display.granularity'),
          ) ??
          core.TrendGranularity.MONTH,
      _overlay = _storage?.getBool('display.overlay') ?? false,
      _statsExpanded = _storage?.getBool('display.statsExpanded') ?? false;

  final SharedPreferences? _storage;
  core.CardState _card;
  core.TrendMetric _scoreMetric;
  core.TrendMetric _interactionMetric;
  core.TrendGranularity _granularity;
  bool _overlay;
  bool _statsExpanded;

  core.CardState get card => _card;
  /// 旧调用方兼容：metric 等同于评分趋势默认指标。
  core.TrendMetric get metric => _scoreMetric;
  core.TrendMetric get scoreMetric => _scoreMetric;
  core.TrendMetric get interactionMetric => _interactionMetric;
  core.TrendGranularity get granularity => _granularity;
  bool get overlay => _overlay;
  bool get statsExpanded => _statsExpanded;

  void setCard(core.CardState value) {
    if (_card == value) return;
    _card = value;
    _storage?.setString('display.card', value.name);
    notifyListeners();
  }

  void setMetric(core.TrendMetric value) => setScoreMetric(value);

  void setScoreMetric(core.TrendMetric value) {
    if (_scoreMetric == value) return;
    _scoreMetric = value;
    _storage?.setString('display.scoreMetric', value.name);
    notifyListeners();
  }

  void setInteractionMetric(core.TrendMetric value) {
    if (_interactionMetric == value) return;
    _interactionMetric = value;
    _storage?.setString('display.interactionMetric', value.name);
    notifyListeners();
  }

  void setGranularity(core.TrendGranularity value) {
    if (_granularity == value) return;
    _granularity = value;
    _storage?.setString('display.granularity', value.name);
    notifyListeners();
  }

  void setOverlay(bool value) {
    if (_overlay == value) return;
    _overlay = value;
    _storage?.setBool('display.overlay', value);
    notifyListeners();
  }

  void setStatsExpanded(bool value) {
    if (_statsExpanded == value) return;
    _statsExpanded = value;
    _storage?.setBool('display.statsExpanded', value);
    notifyListeners();
  }
}

core.TrendMetric _readScoreMetric(SharedPreferences? storage) {
  final value = core.enumByName(
    core.TrendMetric.values,
    storage?.getString('display.scoreMetric') ?? storage?.getString('display.metric'),
  );
  return const {
        core.TrendMetric.OVERALL_SCORE,
        core.TrendMetric.INTIMACY_SCORE,
        core.TrendMetric.EMOTION_SCORE,
        core.TrendMetric.COMMUNICATION_BALANCE,
      }.contains(value)
      ? value!
      : core.TrendMetric.OVERALL_SCORE;
}

core.TrendMetric _readInteractionMetric(SharedPreferences? storage) {
  final value = core.enumByName(
    core.TrendMetric.values,
    storage?.getString('display.interactionMetric') ??
        (storage?.getString('display.metric') == core.TrendMetric.CHAR_COUNT.name
            ? core.TrendMetric.CHAR_COUNT.name
            : null),
  );
  return const {
        core.TrendMetric.MESSAGE_COUNT,
        core.TrendMetric.CHAR_COUNT,
        core.TrendMetric.REPLY_GAP_MEDIAN,
      }.contains(value)
      ? value!
      : core.TrendMetric.MESSAGE_COUNT;
}
