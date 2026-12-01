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
      _metric =
          core.enumByName(
            core.TrendMetric.values,
            _storage?.getString('display.metric'),
          ) ??
          core.TrendMetric.OVERALL_SCORE,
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
  core.TrendMetric _metric;
  core.TrendGranularity _granularity;
  bool _overlay;
  bool _statsExpanded;

  core.CardState get card => _card;
  core.TrendMetric get metric => _metric;
  core.TrendGranularity get granularity => _granularity;
  bool get overlay => _overlay;
  bool get statsExpanded => _statsExpanded;

  void setCard(core.CardState value) {
    if (_card == value) return;
    _card = value;
    _storage?.setString('display.card', value.name);
    notifyListeners();
  }

  void setMetric(core.TrendMetric value) {
    if (_metric == value) return;
    _metric = value;
    _storage?.setString('display.metric', value.name);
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
