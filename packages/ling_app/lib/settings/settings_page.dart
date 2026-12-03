import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;

import '../api/ling_client.dart';
import '../storage/local_store.dart';

import 'package:intl/intl.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../design/design_components.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../theme/ling_theme.dart';
import '../timewall/marks.dart';
import '../trend/trend_data.dart';
import '../widgets/parts/ling_parts.dart';
import 'display_preferences.dart';
import 'app_update.dart';
import 'visibility.dart';

enum _SettingsSection {
  home,
  theme,
  display,
  privacy,
  rules,
  about,
  update,
  failures,
  visibility,
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.theme,
    required this.onTheme,
    required this.syncedDays,
    this.preferences,
    this.visibility,
    this.onLock,
    this.syncStatus = core.SyncStatus.IDLE,
    this.lastSync,
    this.failedDates = const [],
    this.onSync,
    this.onRetryDates,
    this.coverVersion,
    this.promptVersion,
    this.pendingWrites = 0,
    this.usingCache = false,
    this.onRetryWrites,
    this.onConfigure,
    this.onCheckRelease,
    this.updateGateway,
  });

  final core.Theme theme;
  final ValueChanged<core.Theme> onTheme;
  final int syncedDays;
  final DisplayPreferences? preferences;
  final ContentVisibility? visibility;
  final VoidCallback? onLock;
  final core.SyncStatus syncStatus;
  final DateTime? lastSync;
  final List<LingFailedDate> failedDates;
  final VoidCallback? onSync;
  final ValueChanged<Set<String>>? onRetryDates;
  final String? coverVersion;
  final String? promptVersion;
  final int pendingWrites;
  final bool usingCache;
  final VoidCallback? onRetryWrites;
  final VoidCallback? onConfigure;
  final Future<AppRelease?> Function()? onCheckRelease;
  final UpdateGateway? updateGateway;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  String? _installedVersion;
  String? _releaseStatus;
  AppRelease? _release;
  bool _checkingRelease = false;
  bool _downloading = false;
  bool _downloaded = false;
  bool _cancelled = false;
  UpdateProgress? _progress;
  StreamSubscription<UpdateProgress>? _progressSubscription;
  String get _updateTitle => _downloading
      ? '下载中'
      : _downloaded
      ? '下载完成·安装'
      : '检查更新';
  String get _displayVersion =>
      _installedVersion ?? (widget.onCheckRelease == null ? _appVersion : '--');

  @override
  void initState() {
    super.initState();
    if (widget.onCheckRelease != null) _readInstalledVersion();
  }

  Future<String?> _readInstalledVersion() async {
    try {
      final version = await DeviceStorage.channel.invokeMethod<String>(
        'getAppVersion',
      );
      if (mounted && version != null) {
        setState(() => _installedVersion = version);
      }
      return version;
    } catch (_) {
      return null;
    }
  }

  Future<void> _checkRelease() async {
    setState(() {
      _checkingRelease = true;
      _release = null;
      _releaseStatus = null;
    });
    try {
      final installed = _installedVersion ?? await _readInstalledVersion();
      if (!mounted) return;
      if (installed == null) throw StateError('Installed version unavailable');
      final release = await widget.onCheckRelease!();
      if (!mounted) return;
      setState(() {
        _release = release?.newerThan(installed) == true ? release : null;
        _releaseStatus = release == null
            ? '暂无发布版本'
            : _release == null
            ? '当前已是最新版本'
            : null;
      });
      if (_release != null) {
        final cached =
            await (widget.updateGateway ?? const NativeUpdateGateway()).cached(
              _release!,
            );
        if (mounted && _section == _SettingsSection.about) {
          setState(() {
            _downloaded = cached;
            _section = _SettingsSection.update;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _releaseStatus = '检查更新失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _checkingRelease = false);
    }
  }

  Future<void> _downloadRelease() async {
    final gateway = widget.updateGateway ?? const NativeUpdateGateway();
    _cancelled = false;
    setState(() {
      _downloading = true;
      _releaseStatus = null;
      _progress = null;
    });
    _progressSubscription = gateway.progress.listen((value) {
      if (mounted) setState(() => _progress = value);
    });
    try {
      await gateway.download(_release!);
      if (mounted && !_cancelled) setState(() => _downloaded = true);
    } catch (_) {
      if (mounted && !_cancelled) setState(() => _releaseStatus = '下载失败，请重试');
    } finally {
      _progressSubscription?.cancel();
      _progressSubscription = null;
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _cancelDownload() async {
    _cancelled = true;
    await (widget.updateGateway ?? const NativeUpdateGateway()).cancel();
    if (mounted) setState(() => _progress = null);
  }

  Future<void> _installRelease() async {
    try {
      await (widget.updateGateway ?? const NativeUpdateGateway()).install(
        _release!,
      );
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          if (error.code == 'INVALID_APK') _downloaded = false;
          _releaseStatus = error.code == 'INVALID_APK'
              ? '安装包校验失败，请重新下载'
              : '无法打开系统安装器';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _releaseStatus = '安装包校验失败');
    }
  }

  final _localPreferences = DisplayPreferences();
  _SettingsSection _section = _SettingsSection.home;
  late core.Theme _theme = widget.theme;

  bool get _syncing => widget.syncStatus == core.SyncStatus.SYNCING;
  String? get _lastSync => widget.lastSync == null
      ? null
      : DateFormat('yyyy-MM-dd HH:mm').format(widget.lastSync!.toLocal());

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.theme != widget.theme) _theme = widget.theme;
  }

  @override
  void dispose() {
    _progressSubscription?.cancel();
    _localPreferences.dispose();
    super.dispose();
  }

  void _open(_SettingsSection section) => setState(() => _section = section);
  void _back() => _open(
    _section == _SettingsSection.update
        ? _SettingsSection.about
        : _SettingsSection.home,
  );

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    if (useDesignSurface) return _design();
    final (title, key, children) = switch (_section) {
      _SettingsSection.home => ('设置', 'settings-page', _home(context, palette)),
      _SettingsSection.theme => (
        '主题',
        'settings-theme-page',
        [_themeGrid(palette)],
      ),
      _SettingsSection.display => (
        '显示偏好',
        'display-preferences-page',
        [
          _DisplayControls(
            preferences: widget.preferences ?? _localPreferences,
          ),
        ],
      ),
      _SettingsSection.privacy => (
        '隐私说明',
        'settings-privacy-page',
        [const LingDocSections(sections: _privacy)],
      ),
      _SettingsSection.rules => (
        '规则说明',
        'settings-rules-page',
        [_rules(palette)],
      ),
      _SettingsSection.about => ('关于', 'settings-about-page', [_about()]),
      _SettingsSection.update => (
        _updateTitle,
        'settings-update-page',
        [_updatePage()],
      ),
      _SettingsSection.failures => (
        '失败日期',
        'settings-failures-page',
        [_failures()],
      ),
      _SettingsSection.visibility => (
        '聊天记录可见性',
        'visibility-switch',
        [
          VisibilitySwitch(
            visibility: widget.visibility!,
            onDone: () => _open(_SettingsSection.home),
          ),
        ],
      ),
    };
    final home = _section == _SettingsSection.home;
    return PopScope(
      canPop: home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !home) _back();
      },
      child: LingWallpaper(
        child: Material(
          color: palette.isFrostedGlass
              ? Colors.transparent
              : palette.pageBackground,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: palette.space(90)),
              child: ListView(
                key: ValueKey(key),
                padding: EdgeInsets.only(bottom: palette.space(3)),
                children: [
                  LingAppBarLarge(
                    title: title,
                    subtitle: switch (_section) {
                      _SettingsSection.theme => '4 套 · 点击立即应用',
                      _SettingsSection.display => '6 项配置',
                      _SettingsSection.rules => '封面等级 · 天气判定 · 情绪色系',
                      _ => null,
                    },
                    leading: home ? null : BackButton(onPressed: _back),
                  ),
                  if (home)
                    ...children
                  else
                    Padding(
                      padding: EdgeInsets.all(palette.space(2)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _design() {
    final page = DesignPage('settings-${_section.name}');
    final (title, body) = switch (_section) {
      _SettingsSection.home => ('设置', _homeMarkup(page)),
      _SettingsSection.theme => ('主题', _themeMarkup(page)),
      _SettingsSection.display => ('显示偏好', _displayMarkup(page)),
      _SettingsSection.privacy => ('隐私说明', _docsMarkup(_privacy)),
      _SettingsSection.rules => ('规则说明', _rulesMarkup()),
      _SettingsSection.about => ('关于', _aboutMarkup()),
      _SettingsSection.update => (_updateTitle, _updateMarkup(page)),
      _SettingsSection.failures => ('失败日期', _failuresMarkup(page)),
      _SettingsSection.visibility => (
        '聊天记录可见性',
        '<div class="card">${_switchMarkup(page, '显示聊天记录', !widget.visibility!.hidden, () async {
              if (!widget.visibility!.hidden) {
                if (!await confirmHideContent(context) || !mounted) return;
              }
              widget.visibility!.setHidden(!widget.visibility!.hidden);
              _open(_SettingsSection.home);
            })}</div><div class="card flat"><h3 class="sec-ttl">关闭后仍然显示</h3>'
            '<div class="chips">${['日期', '天气', '情绪', '总分', '亲密度', '沟通比', '互动统计', '趋势', '月视图'].map((label) => '<span class="chip">$label</span>').join()}</div></div>',
      ),
    };
    final home = _section == _SettingsSection.home;
    final header = designHeader(
      title,
      leading: home ? '' : page.iconButton(designIcon('back'), '返回', _back),
      subtitle: switch (_section) {
        _SettingsSection.theme => '4 套 · 点击立即应用',
        _SettingsSection.display => '5 项配置',
        _SettingsSection.visibility => '仅本机生效',
        _ => null,
      },
    );
    page.html =
        '$header<div class="content readable${home ? ' tight' : ''}">$body</div>';
    return PopScope(
      canPop: home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !home) _open(_SettingsSection.home);
      },
      child: DesignSurface(page: page, theme: _theme),
    );
  }

  String _homeMarkup(DesignPage page) {
    final statusStyle = switch (widget.syncStatus) {
      core.SyncStatus.SUCCESS => 'sent',
      core.SyncStatus.PARTIAL_SUCCESS || core.SyncStatus.SYNCING => 'tobuy',
      core.SyncStatus.FAILED || core.SyncStatus.AUTH_FAILED => 'cancel',
      _ => '',
    };
    return '<h3 class="sec-ttl">同步</h3><div class="card"><div class="syncstat">'
        '<div class="ss-tx"><b>同步状态</b><span>上次同步 ${designText(_lastSync ?? '暂无')}</span></div>'
        '<span class="st $statusStyle">${designText(lingSyncTitle(widget.syncStatus))}</span></div>'
        '<div class="sumrow"><div><i>已同步</i><b class="num">${widget.syncedDays}<em>天</em></b></div>'
        '<div><i>失败</i><b class="num${widget.failedDates.isEmpty ? '' : ' bad'}">${widget.failedDates.length}<em>天</em></b></div></div>'
        '<div class="btn-row">'
        '${widget.failedDates.isEmpty ? '' : page.button('查看失败日期', () => _open(_SettingsSection.failures))}'
        '<button type="button" class="btn fill" ${page.action(_syncing ? null : widget.onSync)}${_syncing || widget.onSync == null ? ' disabled' : ''}>${designIcon('sync', size: 15)} 立即同步</button>'
        '</div></div>'
        '<h3 class="sec-ttl">偏好</h3><div class="list">'
        '${_rowMarkup(page, '主题', 'theme', () => _open(_SettingsSection.theme), value: _themeNames[_theme])}'
        '${_rowMarkup(page, '显示偏好', 'slider', () => _open(_SettingsSection.display), value: '5 项')}'
        '${_rowMarkup(page, '聊天记录可见性', 'eye', widget.visibility == null ? null : _checkVisibility, value: widget.visibility?.hidden == true ? '不可见' : '可见')}'
        '</div><p class="hint">仅本机生效，更改需要内容密码。</p>'
        '<h3 class="sec-ttl">说明</h3><div class="list">'
        '${_rowMarkup(page, '隐私说明', 'lock', () => _open(_SettingsSection.privacy))}'
        '${_rowMarkup(page, '封面与天气规则说明', 'doc', () => _open(_SettingsSection.rules))}</div>'
        '<h3 class="sec-ttl">其他</h3><div class="list">'
        '${_rowMarkup(page, '关于', 'info', () => _open(_SettingsSection.about), value: _appVersion)}'
        '${widget.onLock == null ? '' : _rowMarkup(page, '锁定', 'lock', widget.onLock, value: '清除免输入有效期')}</div>';
  }

  String _rowMarkup(
    DesignPage page,
    String label,
    String icon,
    VoidCallback? open, {
    String? value,
  }) =>
      '<button type="button" class="item" ${page.action(open)}${open == null ? ' disabled' : ''}>'
      '<span class="it-ico">${designIcon(icon)}</span>'
      '<span class="it-main"><span class="it-ttl"><b>${designText(label)}</b></span></span>'
      '<span class="it-end">${value == null ? '' : '<span class="rowval">${designText(value)}</span>'}'
      '${designIcon('chevR', size: 16)}</span></button>';

  String _themeMarkup(DesignPage page) {
    const samples = [
      core.WeatherType.SUNNY,
      core.WeatherType.CLOUDY,
      core.WeatherType.PARTLY_CLOUDY,
      core.WeatherType.LIGHT_RAIN,
    ];
    const colors = ['warm', 'ash', 'pink', 'blue'];
    return '<div class="tgrid">${_themeNames.entries.map((entry) {
      final selected = entry.key == _theme;
      return '<button type="button" class="ttile${selected ? ' on' : ''}" data-theme="${entry.key.name}"'
          ' aria-pressed="$selected" ${page.action(() {
            setState(() {
              _theme = entry.key;
              _section = _SettingsSection.home;
            });
            widget.onTheme(entry.key);
          })}><div class="tt-prev"><div class="tt-wall">'
          '${[for (final (index, weather) in samples.indexed) '<div class="tt-card" style="--c-base:var(--emo-${colors[index]});--c-deep:var(--surf-c-high);--c-light:var(--surf-c-low)"><span class="tt-veil"></span><span class="tt-date num">${11 + index}</span><span class="tt-wx">${designWeather(weather, size: 11)}</span></div>'].join()}'
          '</div><div class="tt-chrome"><span class="tt-bar"></span><span class="tt-bar sm"></span></div></div>'
          '<div class="tt-meta"><b>${entry.value}</b>${selected ? '<span class="tt-ck">${designIcon('check', size: 13)}</span>' : ''}</div></button>';
    }).join()}</div>';
  }

  String _displayMarkup(DesignPage page) {
    final prefs = widget.preferences ?? _localPreferences;
    String section<T>(
      String label,
      List<T> values,
      T current,
      List<String> labels,
      ValueChanged<T> update,
    ) =>
        '<h3 class="sec-ttl">$label</h3><div class="seg-field">'
        '${[for (final (index, value) in values.indexed) page.button(labels[index], () => setState(() => update(value)), css: '', selected: value == current)].join()}</div>';
    return '<div class="card"><h3 class="sec-ttl">默认卡片状态</h3><div class="radios">'
        '${[for (final (index, value) in core.CardState.values.indexed) '<button type="button" class="radio${value == prefs.card ? ' on' : ''}" aria-pressed="${value == prefs.card}" ${page.action(() => setState(() => prefs.setCard(value)))}>'
              '<span class="rd"></span><span class="rd-tx"><b>${index == 0 ? '封面' : '一句话总结'}</b></span></button>'].join()}</div></div>'
        '<div class="card">'
        '${section('评分趋势默认指标', [for (final metric in TrendSeries.scoreMetrics) metric.$1], prefs.scoreMetric, [for (final metric in TrendSeries.scoreMetrics) metric.$2], prefs.setScoreMetric)}'
        '${section('互动统计默认指标', [for (final metric in TrendSeries.interactionMetrics) metric.$1], prefs.interactionMetric, [for (final metric in TrendSeries.interactionMetrics) metric.$2], prefs.setInteractionMetric)}'
        '${section('趋势默认粒度', core.TrendGranularity.values, prefs.granularity, ['周', '月', '年'], prefs.setGranularity)}</div>'
        '<div class="card">${_switchMarkup(page, '曲线叠加显示', prefs.overlay, () => setState(() => prefs.setOverlay(!prefs.overlay)))}'
        '<div class="divider"></div>${_switchMarkup(page, '日详情互动统计默认展开', prefs.statsExpanded, () => setState(() => prefs.setStatsExpanded(!prefs.statsExpanded)))}</div>';
  }

  String _switchMarkup(
    DesignPage page,
    String label,
    bool enabled,
    VoidCallback toggle,
  ) =>
      '<button type="button" class="swrow" role="switch" aria-checked="$enabled" ${page.action(toggle)}>'
      '<span class="sw-tx"><b>$label</b></span><span class="sw${enabled ? ' on' : ''}"><i></i></span></button>';

  String _failuresMarkup(DesignPage page) {
    if (widget.failedDates.isEmpty) return '<p class="hint">没有待重试的日期</p>';
    final retry = _syncing ? null : widget.onRetryDates;
    return '<div class="list">${widget.failedDates.map((item) => '<div class="item"><div class="it-main"><b class="num">${designText(item.date)}</b>'
            '<div class="hint">${designText(item.reason)}</div></div>'
            '${page.button('重试', retry == null ? null : () => retry({item.date}), css: 'btn sm')}</div>').join()}</div>'
        '${page.button('重试全部', retry == null ? null : () => retry({for (final item in widget.failedDates) item.date}), css: 'btn fill')}';
  }

  String _aboutMarkup() =>
      '<div class="aboutcard"><b>LingLing</b><div class="ab-vers">${[('应用版本', _appVersion), ('数据库结构版本', '--'), ('规则版本', '${core.kRuleVersion}'), ('AI 提示词版本', widget.promptVersion ?? '--'), ('封面资源版本', widget.coverVersion ?? '--')].map((row) => '<div><i>${row.$1}</i><b class="num">${designText(row.$2)}</b></div>').join()}</div></div>'
      '${_docsMarkup(_aboutSections)}';

  String _updateMarkup(DesignPage page) {
    final release = _release;
    if (release == null) {
      return '<p class="hint">${designText(_releaseStatus ?? '正在检查…')}</p>';
    }
    return '<div class="card"><b>新版本 ${designText(release.version)}</b>'
        '<p>当前版本 ${designText(_displayVersion)}</p>'
        '<p>安装包大小 ${_size(release.sizeBytes)}</p>'
        '<h3 class="sec-ttl">更新说明</h3><p>${designText(release.releaseNotes.isEmpty ? '暂无更新说明' : release.releaseNotes)}</p>'
        '${page.button(_downloaded ? '安装' : '下载并更新', _downloaded ? _installRelease : _downloadRelease, css: 'btn fill')}</div>';
  }

  String _size(int bytes) => bytes <= 0
      ? '--'
      : '${(bytes / 1000000).toStringAsFixed(bytes % 1000000 == 0 ? 0 : 1)} MB';

  String _rulesMarkup() =>
      '${_docsMarkup(_ruleSections)}<div class="wxgrid">${_weatherRules.indexed.map((entry) {
        final (index, (weather, rule)) = entry;
        return '<div class="wxcell"><span class="wx-p num">${index + 1}</span>${designWeather(weather, size: 24)}'
            '<span class="nm">${weatherLabel(weather)}</span><span class="rg">${designText(rule)}</span></div>';
      }).join()}</div>${_docsMarkup(_additionalRuleSections)}';

  Widget _nativeSyncCard(LingPalette palette) {
    Widget count(String label, int days, {Key? key, bool failed = false}) =>
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: palette.onSurfaceVariant),
              ),
              const SizedBox(height: 3),
              Text(
                '$days 天',
                key: key,
                style: TextStyle(
                  fontFamily: palette.numberFont,
                  fontSize: 20,
                  fontWeight: palette.numberWeight,
                  color: failed && days > 0
                      ? Theme.of(context).colorScheme.error
                      : palette.onSurface,
                ),
              ),
            ],
          ),
        );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: palette.space(2)),
      child: Container(
        key: const ValueKey('settings-sync-card'),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border.all(color: palette.outlineVariant),
          borderRadius: BorderRadius.circular(palette.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '同步状态',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 4,
                        children: [
                          Text(
                            '上次同步',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            _lastSync ?? '暂无',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: palette.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  lingSyncTitle(widget.syncStatus),
                  style: TextStyle(
                    fontSize: 11,
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(
                color: palette.surfaceContainerLow,
                border: Border.all(color: palette.outlineVariant),
                borderRadius: BorderRadius.circular(palette.cardRadius * .55),
              ),
              child: Row(
                children: [
                  count(
                    '已同步',
                    widget.syncedDays,
                    key: const ValueKey('settings-synced-count'),
                  ),
                  count(
                    '失败天数',
                    widget.failedDates.length,
                    key: const ValueKey('settings-failed-count'),
                    failed: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (_syncing) const LinearProgressIndicator(),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (widget.failedDates.isNotEmpty)
                  TextButton(
                    onPressed: () => _open(_SettingsSection.failures),
                    child: const Text('查看失败日期'),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _syncing ? null : widget.onSync,
                  icon: const Icon(Icons.sync, size: 15),
                  label: const Text('立即同步'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _home(BuildContext context, LingPalette palette) => [
    _heading(context, '同步'),
    _nativeSyncCard(palette),
    if (widget.usingCache)
      const Padding(
        padding: EdgeInsets.all(16),
        child: Text('当前显示本机缓存，联网后可重新同步'),
      ),
    if (widget.pendingWrites > 0)
      LingSetRow(
        label: '待回写',
        value: '${widget.pendingWrites} 条',
        key: const ValueKey('pending-writes'),
      ),
    if (widget.pendingWrites > 0)
      TextButton(onPressed: widget.onRetryWrites, child: const Text('立即重试回写')),
    _heading(context, '偏好'),
    _link(
      '主题',
      _SettingsSection.theme,
      Icons.palette_outlined,
      key: const ValueKey('settings-theme'),
      value: _themeNames[_theme],
    ),
    _link('显示偏好', _SettingsSection.display, Icons.tune, value: '5 项'),
    LingSetRow(
      key: const ValueKey('settings-visibility'),
      label: '聊天记录可见性',
      value: widget.visibility?.hidden == true ? '不可见' : '可见',
      icon: widget.visibility?.hidden == true
          ? Icons.visibility_off_outlined
          : Icons.visibility_outlined,
      onTap: widget.visibility == null ? null : _checkVisibility,
    ),
    Padding(
      padding: EdgeInsets.symmetric(horizontal: palette.space(2)),
      child: Text(
        '仅本机生效，更改需要内容密码。',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ),
    _heading(context, '说明'),
    _link('隐私说明', _SettingsSection.privacy, Icons.lock_outline),
    _link(
      '封面与天气规则说明',
      _SettingsSection.rules,
      Icons.description_outlined,
      key: const ValueKey('settings-封面与天气规则'),
    ),
    _heading(context, '其他'),
    if (widget.onConfigure != null)
      LingSetRow(
        label: '后端配置',
        onTap: widget.onConfigure,
        icon: Icons.settings_ethernet,
      ),
    _link(
      '关于',
      _SettingsSection.about,
      Icons.info_outline,
      value: _displayVersion,
    ),
    if (widget.onLock != null)
      LingSetRow(
        key: const ValueKey('settings-lock'),
        label: '锁定',
        value: '清除免输入有效期',
        icon: Icons.lock_outline,
        onTap: widget.onLock,
      ),
  ];

  Future<void> _checkVisibility() async {
    final visibility = widget.visibility!;
    if (!visibility.hidden) {
      if (!await confirmHideContent(context) || !mounted) return;
      visibility.setHidden(true);
      if (mounted) setState(() {});
      return;
    }
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            VisibilityCheckPage(visibility: visibility, returnOnSuccess: true),
      ),
    );
    if (mounted && verified == true) {
      visibility.setHidden(false);
      setState(() {});
    }
  }

  Widget _heading(BuildContext context, String label) {
    final palette = LingTheme.of(context).palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        palette.space(2),
        palette.space(2),
        palette.space(2),
        palette.space(.5),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
    );
  }

  Widget _link(
    String label,
    _SettingsSection section,
    IconData icon, {
    Key? key,
    String? value,
  }) {
    return LingSetRow(
      key: key ?? ValueKey('settings-$label'),
      label: label,
      value: value,
      icon: icon,
      onTap: () => _open(section),
    );
  }

  Widget _themeGrid(LingPalette palette) {
    return Column(
      children: [
        GridView.count(
          key: const ValueKey('settings-theme-grid'),
          crossAxisCount: 2,
          mainAxisSpacing: palette.space(1.5),
          crossAxisSpacing: palette.space(1.5),
          mainAxisExtent: palette.space(32),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final entry in _themeNames.entries)
              LingThemeTile(
                key: ValueKey('theme-${entry.key.name}'),
                theme: entry.key,
                title: entry.value,
                subtitle: switch (entry.key) {
                  core.Theme.PAPER_CALENDAR => '米白纸张 · 细网格 · 衬线标题',
                  core.Theme.STAR_MAP => '深蓝夜空 · 星点连线',
                  core.Theme.COLOR_FIELD => '纯白底 · 情绪色块铺满',
                  core.Theme.FROSTED_GLASS => '封面模糊 · 半透明面板',
                },
                selected: _theme == entry.key,
                onTap: () {
                  setState(() {
                    _theme = entry.key;
                    _section = _SettingsSection.home;
                  });
                  widget.onTheme(entry.key);
                },
              ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          key: const ValueKey('settings-theme-scope'),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
          child: const Padding(
            padding: EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('主题作用范围', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 10),
                Text('随主题变  全局底色、卡片容器样式、字体族、分隔线、按钮与标签样式'),
                SizedBox(height: 8),
                Text('不随主题变  封面等级、天气图标几何、情绪色系映射'),
                SizedBox(height: 8),
                Text('规则在 4 套主题下完全一致。'),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _failures() {
    if (widget.failedDates.isEmpty) return const Text('没有待重试的日期');
    final retry = _syncing ? null : widget.onRetryDates;
    return LingFailedList(
      items: widget.failedDates,
      lastTry: _lastSync,
      busy: _syncing,
      onRetry: retry == null ? null : (item) => retry({item.date}),
      onRetryAll: retry == null
          ? null
          : () => retry({for (final item in widget.failedDates) item.date}),
    );
  }

  Widget _about() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Card(
        key: const ValueKey('settings-about-brand'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 12),
          child: Column(
            children: [
              Container(
                width: 62,
                height: 62,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LingTheme.of(context).palette.primary,
                  borderRadius: BorderRadius.circular(17),
                ),
                child: const Text(
                  'LL',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'LingLing',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
      LingSetRow(label: '应用版本', value: _displayVersion),
      const LingSetRow(label: '数据库结构版本', value: '--'),
      const LingSetRow(label: '规则版本', value: '${core.kRuleVersion}'),
      LingSetRow(label: 'AI 提示词版本', value: widget.promptVersion ?? '--'),
      LingSetRow(label: '封面资源版本', value: widget.coverVersion ?? '--'),
      if (widget.onCheckRelease != null) ...[
        const SizedBox(height: 14),
        Text('更新', style: Theme.of(context).textTheme.titleSmall),
        LingSetRow(
          key: const ValueKey('settings-about-update'),
          label: '检查更新',
          value: _checkingRelease ? '正在检查…' : null,
          icon: Icons.refresh,
          onTap: _checkingRelease ? null : _checkRelease,
        ),
        if (_releaseStatus != null) Text(_releaseStatus!),
      ],
      const SizedBox(height: 18),
      const LingDocSections(sections: _aboutSections),
    ],
  );

  Widget _updatePage() {
    final release = _release;
    if (release == null) return Text(_releaseStatus ?? '正在检查…');
    final total = _progress?.total ?? release.sizeBytes;
    final downloaded = _progress?.downloaded ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('settings-update-info'),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: LingTheme.of(context).palette.surface,
            border: Border.all(
              color: LingTheme.of(context).palette.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(
              LingTheme.of(context).palette.cardRadius,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '新版本 ${release.version}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text('当前版本 $_displayVersion'),
              Text('安装包大小 ${_size(release.sizeBytes)}'),
              const SizedBox(height: 18),
              if (_downloading) ...[
                LinearProgressIndicator(
                  value: total > 0
                      ? (downloaded / total).clamp(0.0, 1.0)
                      : null,
                ),
                const SizedBox(height: 8),
                Text(total > 0 ? '${_progress?.percent ?? 0}%' : '下载中'),
                Text('${_size(downloaded)} / ${_size(total)}'),
                OutlinedButton(
                  onPressed: _cancelDownload,
                  child: const Text('取消下载'),
                ),
              ] else if (_downloaded) ...[
                const Text('已校验包名与签名'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _installRelease,
                  child: const Text('安装'),
                ),
              ] else
                FilledButton(
                  onPressed: _downloadRelease,
                  child: Text(
                    _cancelled || _releaseStatus != null ? '重新下载' : '下载并更新',
                  ),
                ),
            ],
          ),
        ),
        if (!_downloading && !_downloaded) ...[
          const SizedBox(height: 16),
          Container(
            key: const ValueKey('settings-update-notes'),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: LingTheme.of(context).palette.surfaceContainerLow,
              border: Border.all(
                color: LingTheme.of(context).palette.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(
                LingTheme.of(context).palette.cardRadius,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('更新说明', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  release.releaseNotes.isEmpty
                      ? '暂无更新说明'
                      : release.releaseNotes,
                ),
              ],
            ),
          ),
        ],
        if (_releaseStatus != null) ...[
          const SizedBox(height: 8),
          Text(_releaseStatus!),
        ],
      ],
    );
  }
}

const _appVersion = '0.1.0';
const _aboutSections = [
  LingDocSection(
    title: '数据来源',
    paragraphs: ['聊天记录和每日评估来自配置的后端。重新登录并同步，可恢复已回写的数据。'],
  ),
  LingDocSection(
    title: '本地存储位置',
    paragraphs: ['Android 的聊天缓存、待回写编辑与凭据保存在本机加密存储；Web 的显示偏好保存在当前浏览器站点存储。'],
  ),
];
const _themeNames = {
  core.Theme.PAPER_CALENDAR: '纸月历',
  core.Theme.STAR_MAP: '星图',
  core.Theme.COLOR_FIELD: '色域',
  core.Theme.FROSTED_GLASS: '磨砂玻璃',
};

class _DisplayControls extends StatelessWidget {
  const _DisplayControls({required this.preferences});
  final DisplayPreferences preferences;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final heading = Theme.of(context).textTheme.titleSmall;
    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => Column(
        key: const ValueKey('settings-display-controls'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('默认卡片状态', style: heading),
          LingRadioRows(
            values: core.CardState.values,
            selected: preferences.card,
            onChanged: preferences.setCard,
            labels: const ['封面', '一句话总结'],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8, bottom: 12),
            child: Text('作用于进入月视图时的初始化。进入后单张卡片独立切换。'),
          ),
          const Divider(),
          SizedBox(height: palette.space(1)),
          Text('评分趋势默认指标', style: heading),
          SizedBox(height: palette.space(1)),
          LingSelect<core.TrendMetric>(
            key: const ValueKey('settings-trend-metric'),
            value: preferences.scoreMetric,
            items: [
              for (final metric in TrendSeries.scoreMetrics)
                DropdownMenuItem(value: metric.$1, child: Text(metric.$2)),
            ],
            onChanged: (value) {
              if (value != null) preferences.setScoreMetric(value);
            },
          ),
          SizedBox(height: palette.space(1.5)),
          Text('互动统计默认指标', style: heading),
          SizedBox(height: palette.space(1)),
          LingSelect<core.TrendMetric>(
            key: const ValueKey('settings-trend-interaction-metric'),
            value: preferences.interactionMetric,
            items: [
              for (final metric in TrendSeries.interactionMetrics)
                DropdownMenuItem(value: metric.$1, child: Text(metric.$2)),
            ],
            onChanged: (value) {
              if (value != null) preferences.setInteractionMetric(value);
            },
          ),
          SizedBox(height: palette.space(2)),
          Text('趋势默认粒度', style: heading),
          SizedBox(height: palette.space(1)),
          Align(
            alignment: Alignment.centerLeft,
            child: LingSegmented(
              values: core.TrendGranularity.values,
              selected: preferences.granularity,
              onChanged: preferences.setGranularity,
              labels: const ['周', '月', '年'],
            ),
          ),
          SizedBox(height: palette.space(2)),
          LingSwitchRow(
            label: '曲线叠加显示',
            value: preferences.overlay,
            onChanged: preferences.setOverlay,
          ),
          LingSwitchRow(
            label: '日详情互动统计默认展开',
            value: preferences.statsExpanded,
            onChanged: preferences.setStatsExpanded,
          ),
        ],
      ),
    );
  }
}

const _privacy = [
  LingDocSection(
    title: '访问与凭据',
    paragraphs: ['进入应用需输入访问密码。聊天记录可见性由独立的内容密码控制，仅影响本机展示。'],
  ),
  LingDocSection(
    title: 'AI 调用',
    paragraphs: ['评估前将手机号、身份证号、银行卡号、邮箱、详细地址和验证码替换为占位标识，聊天原文保留在自建后端。'],
  ),
  LingDocSection(
    title: '用户编辑数据',
    paragraphs: [
      '用户编辑的总结、小本本、收藏、喜好和礼物回写到自建后端，AI 评估仅接收脱敏后的聊天文本。',
      '清除应用缓存可通过同步恢复已回写的数据。回写队列中尚未提交的编辑会随缓存一起丢失。',
    ],
  ),
];

String _docsMarkup(List<LingDocSection> sections) =>
    '<div class="docs">${sections.map((section) => '<section><h4>${designText(section.title)}</h4>'
        '${section.paragraphs.map((line) => '<p>${designText(line)}</p>').join()}</section>').join()}</div>';

List<(core.WeatherType, String)> get _weatherRules {
  return [
    (core.WeatherType.PENDING, '未同步、无消息或评估结果缺失'),
    for (final (low, weather) in core.WeatherService.bands)
      (weather, '总分 ≥ $low'),
  ];
}

List<LingDocSection> get _ruleSections => [
  LingDocSection(
    title: '封面等级',
    paragraphs: [
      '封面综合分 = 亲密度 × ${core.CoverService.intimacyWeight} + 情绪分 × ${core.CoverService.emotionWeight}，四舍五入。',
      _bands(core.CoverService.levelBands),
      '亲密度档 ${_bands(core.CoverService.intimacyBands)}',
      '情绪分档 ${_bands(core.CoverService.emotionBands)}',
      '封面图由后端按日期提供。',
    ],
  ),
  LingDocSection(
    title: '天气判定',
    paragraphs: [
      '天气图标直接按总分区间显示：总分越高，天气越晴朗；总分越低，天气越恶劣。',
      '周、月视图使用周期内已评估日期总分的平均值映射天气，年视图不展示年度天气。',
      '未同步、无消息或缺少总分时显示待评估；天气图标不再使用情绪分、亲密度或沟通比加权。',
    ],
  ),
];

Widget _rules(LingPalette palette) {
  const levelColors = [
    Color(0xFF7E654B),
    Color(0xFF9B764E),
    Color(0xFFB8864F),
    Color(0xFFD6974F),
    Color(0xFFF4A84E),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Card(
        key: const ValueKey('settings-rules-cover-card'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '综合关系分 → 封面等级',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(5),
                  border: Border(
                    left: BorderSide(color: palette.primary, width: 3),
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('综合关系分 = 亲密度 × 0.6 + 情绪分 × 0.4（四舍五入）'),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final color in levelColors)
                    Expanded(
                      child: Container(
                        height: 13,
                        margin: const EdgeInsets.only(right: 4),
                        color: color,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  for (var i = 0; i < 5; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            'L${i + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            i == 4
                                ? '81–100'
                                : '${i * 20 + (i == 0 ? 0 : 1)}–${(i + 1) * 20}',
                            style: const TextStyle(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Text('等级只决定主池。同一等级内，还要按亲密度与情绪分选择池内变体。'),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      LingDocSections(sections: _ruleSections),
      Column(
        key: const ValueKey('settings-rules-weather'),
        children: [
          for (final (index, rule) in _weatherRules.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border.all(color: palette.outline),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  leading: WeatherIcon(rule.$1),
                  title: Text(
                    '${index + 1}. ${weatherLabel(rule.$1)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(rule.$2),
                ),
              ),
            ),
        ],
      ),
      SizedBox(height: palette.space(2)),
      const LingDocSections(sections: _additionalRuleSections),
    ],
  );
}

const _additionalRuleSections = [
  LingDocSection(
    title: '沟通比',
    paragraphs: [
      '对等度 = 2 × 较小值 ÷ 双方之和 × 100。两值均为 0 时记为 100。',
      '投入对等 30%、发起对等 25%、响应对等 25%、延续对等 20%。缺失分项的权重按其余分项重新分配。',
    ],
  ),
  LingDocSection(
    title: '情绪色系',
    paragraphs: [
      '暖黄系：开心、兴奋、调皮、骄傲、期待。粉红系：亲昵、宠溺、感动、感激、吃醋。',
      '浅绿系：平静、治愈、释然、中性。浅蓝系：低落、难过、委屈、失望、怀念。',
      '橙红系：生气、烦躁、焦虑、纠结。灰褐系：无聊、疲惫、冷淡、尴尬、无奈、愧疚、惊讶。',
      '0–25 为最灰暗档，76–100 为最鲜艳档。纸月历、星图、色域、磨砂玻璃的封面蒙层分别为 15%、15%、45%、30%。',
    ],
  ),
];

String _bands<T extends Enum>(List<(int, T)> bands) {
  return [
    for (final (index, band) in bands.indexed)
      '${band.$2.name} ${band.$1}–${index == 0 ? 100 : bands[index - 1].$1 - 1}',
  ].reversed.join(' · ');
}
