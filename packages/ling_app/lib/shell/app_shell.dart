import 'package:flutter/foundation.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../api/ling_client.dart';
import '../design/design_page.dart';
import '../design/design_surface.dart';
import '../gate/password_gate.dart';
import '../memory/memory_page.dart';
import '../prefs/preference_page.dart';
import '../prefs/preference_store.dart';
import '../settings/display_preferences.dart';
import '../settings/settings_page.dart';
import '../settings/visibility.dart';
import '../theme/ling_theme.dart';
import '../timewall/time_wall.dart';
import '../timewall/time_wall_data.dart';
import '../trend/trend_page.dart';
import '../widgets/parts/ling_parts.dart';

/// 底部导航的五个入口。顺序与文案取自设计稿 engine.js 的 NAV。
enum AppSection { wall, trend, preference, memory, settings }

/// 应用骨架。手机用底部导航，宽屏用左侧导航轨。
///
/// 时间墙的层级由 [TimeWall] 自己管理，切换到底部其他入口再回来时，
/// 年、月、日的位置保持不变。
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.days,
    this.anniversaries = const [],
    this.onSaveAnniversary,
    this.onDeleteAnniversary,
    required this.theme,
    this.client,
    this.onTheme,
    this.gate,
    this.visibility,
    this.contentHidden = false,
    this.onLock,
    this.onDayChanged,
    this.onSyncDay,
    this.syncGeneration = 0,
    this.today,
    this.onOpenDay,
    this.onOpenWeek,
    this.onOpenMonth,
    this.wallKey,
    this.trend,
    this.preference,
    this.memory,
    this.settings,
    this.displayPreferences,
  });

  final int syncGeneration;
  final String? today;
  final List<DayRecord> days;
  final List<core.Anniversary> anniversaries;
  final Future<core.Anniversary> Function(core.Anniversary)? onSaveAnniversary;
  final Future<void> Function(core.Anniversary)? onDeleteAnniversary;
  final core.Theme theme;
  final LingClient? client;
  final ValueChanged<core.Theme>? onTheme;
  final PasswordGate? gate;
  final ContentVisibility? visibility;
  final bool contentHidden;
  final VoidCallback? onLock;
  final ValueChanged<DayRecord>? onDayChanged;
  final Future<void> Function(String date)? onSyncDay;
  final ValueChanged<String>? onOpenDay;
  final ValueChanged<String>? onOpenWeek;
  final ValueChanged<String>? onOpenMonth;
  final GlobalKey<TimeWallState>? wallKey;
  final Widget? trend;
  final Widget? preference;
  final Widget? memory;
  final Widget? settings;
  final DisplayPreferences? displayPreferences;

  @override
  State<AppShell> createState() => AppShellState();
}

class AppShellState extends State<AppShell> {
  AppSection _section = AppSection.wall;
  PreferenceStore? _store;

  static const _items = [
    (AppSection.wall, Icons.grid_view_rounded, '时间墙'),
    (AppSection.trend, Icons.show_chart, '趋势'),
    (AppSection.preference, Icons.favorite_border, '喜好礼物'),
    (AppSection.memory, Icons.auto_awesome_outlined, '回忆'),
    (AppSection.settings, Icons.settings_outlined, '设置'),
  ];

  @override
  void dispose() {
    _store?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final body = IndexedStack(
      index: _section.index,
      children: [
        for (final section in AppSection.values)
          KeyedSubtree(
            key: ValueKey('section-${section.name}'),
            child: _body(section),
          ),
      ],
    );
    if (useDesignSurface) {
      return Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: DesignNavigation(
            selected: _section.index,
            onSelect: _select,
            child: body,
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: palette.pageBackground,
      extendBody: palette.isFrostedGlass && !wide,
      body: SafeArea(
        child: LingResponsiveFrame(
          child: wide
              ? Row(
                  children: [
                    _rail(palette),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
      ),
      bottomNavigationBar: wide ? null : _bar(palette),
    );
  }

  void showWall() => setState(() => _section = AppSection.wall);

  void _openDay(String date) {
    if (widget.onOpenDay != null) {
      widget.onOpenDay!(date);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => TimeWall(
          days: widget.days,
          anniversaries: widget.anniversaries,
          theme: widget.theme,
          client: widget.client,
          contentHidden: widget.contentHidden,
          onDayChanged: widget.onDayChanged,
          onSyncDay: widget.onSyncDay,
          syncGeneration: widget.syncGeneration,
          today: widget.today,
          initialStatsExpanded:
              widget.displayPreferences?.statsExpanded ?? false,
          initialRoute: TimeWallRoute.day(date),
          onExit: () => Navigator.of(routeContext).pop(),
        ),
      ),
    );
  }

  void _select(int index) =>
      setState(() => _section = AppSection.values[index]);

  Widget _body(AppSection section) {
    return switch (section) {
      AppSection.wall => TimeWall(
        key: widget.wallKey,
        days: widget.days,
        anniversaries: widget.anniversaries,
        theme: widget.theme,
        client: widget.client,
        contentHidden: widget.contentHidden,
        onDayChanged: widget.onDayChanged,
        onSyncDay: widget.onSyncDay,
        syncGeneration: widget.syncGeneration,
        today: widget.today,
        onOpenSettings: () => setState(() => _section = AppSection.settings),
        defaultCardState:
            widget.displayPreferences?.card ?? core.CardState.COVER,
        initialStatsExpanded: widget.displayPreferences?.statsExpanded ?? false,
      ),
      AppSection.trend =>
        widget.trend ??
            TrendPage(
              days: widget.days,
              onOpenWall: () => setState(() => _section = AppSection.wall),
              onOpenDay: _openDay,
              onOpenWeek: widget.onOpenWeek,
              onOpenMonth: widget.onOpenMonth,
              initialMetric:
                  widget.displayPreferences?.scoreMetric ??
                  core.TrendMetric.OVERALL_SCORE,
              initialInteractionMetric:
                  widget.displayPreferences?.interactionMetric ??
                  core.TrendMetric.MESSAGE_COUNT,
              initialGrain:
                  widget.displayPreferences?.granularity ??
                  core.TrendGranularity.MONTH,
              overlay: widget.displayPreferences?.overlay ?? false,
              perspective: widget.client?.perspective ?? 'me',
            ),
      AppSection.preference => widget.preference ?? _preferences(),
      AppSection.memory =>
        widget.memory ??
            MemoryPage(
              days: widget.days,
              anniversaries: widget.anniversaries,
              onSaveAnniversary: widget.onSaveAnniversary,
              onDeleteAnniversary: widget.onDeleteAnniversary,
              today: DateTime.now(),
              onOpenWall: () => setState(() => _section = AppSection.wall),
              onOpenDay: (day) => _openDay(day.date),
              onDeleteHighlight: (day) =>
                  widget.onDayChanged?.call(day.copyWith(highlight: false)),
              contentHidden: widget.contentHidden,
            ),
      AppSection.settings =>
        widget.settings ??
            SettingsPage(
              theme: widget.theme,
              syncedDays: widget.days.length,
              preferences: widget.displayPreferences,
              onTheme: widget.onTheme ?? (_) {},
              visibility: widget.visibility,
              onLock:
                  widget.onLock ??
                  (widget.gate == null ? null : () => widget.gate!.lock()),
            ),
    };
  }

  Widget _preferences() {
    final client = widget.client;
    if (client == null) return const _Placeholder(title: '喜好礼物');
    final store = _store ??= PreferenceStore(client);
    return PreferencePage(store: store);
  }

  Widget _bar(LingPalette palette) {
    final android = defaultTargetPlatform == TargetPlatform.android;
    final bar = LayoutBuilder(
      builder: (context, constraints) => Material(
        color: palette.navBackground,
        child: SizedBox(
          key: const ValueKey('bottom-nav'),
          height: android ? 65 : 72,
          child: Stack(
            children: [
              AnimatedPositioned(
                key: const ValueKey('nav-indicator'),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeInOutCubicEmphasized,
                left: constraints.maxWidth / _items.length * _section.index + 5,
                top: 5,
                bottom: 5,
                width: constraints.maxWidth / _items.length - 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.navIndicator,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final item in _items)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: _section == item.$1,
                        child: InkWell(
                          key: ValueKey('nav-${item.$1.name}'),
                          onTap: () => _select(item.$1.index),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                item.$2,
                                size: android ? 21 : 23,
                                color: _section == item.$1
                                    ? palette.primary
                                    : palette.onSurfaceVariant,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.$3,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _section == item.$1
                                      ? palette.primary
                                      : palette.onSurfaceVariant,
                                  fontWeight: _section == item.$1
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return LingBackdrop(thickness: LingGlassThickness.thick, child: bar);
  }

  Widget _rail(LingPalette palette) {
    return LingBackdrop(
      thickness: LingGlassThickness.thick,
      child: NavigationRail(
        key: const ValueKey('nav-rail'),
        backgroundColor: palette.navBackground,
        selectedIndex: _section.index,
        labelType: NavigationRailLabelType.all,
        indicatorColor: palette.primaryContainer,
        onDestinationSelected: (index) =>
            setState(() => _section = AppSection.values[index]),
        destinations: [
          for (final item in _items)
            NavigationRailDestination(
              icon: Icon(item.$2),
              label: Text(item.$3),
            ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Center(
      child: Text(
        title,
        key: ValueKey('placeholder-$title'),
        style: TextStyle(color: palette.onSurfaceVariant),
      ),
    );
  }
}
