import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:ling_core/ling_core.dart' as core;
import 'package:material_ui/material_ui.dart';

import '../../timewall/day_card.dart';
import '../../timewall/marks.dart';
import '../../timewall/time_wall_data.dart';
import '../../theme/ling_theme.dart';

/// 统一的响应式页面内容宽度。页面自身可以继续使用滚动容器，外壳只负责边界。
class LingResponsiveFrame extends StatelessWidget {
  const LingResponsiveFrame({
    super.key,
    required this.child,
    this.maxWidth = 1280,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return LayoutBuilder(
      builder: (context, constraints) => Material(
        key: const ValueKey('responsive-frame'),
        color: palette.pageBackground,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}

/// 磨砂材质外壳。只有磨砂主题启用背景模糊，其余主题仍使用同一面板结构。
class LingGlassPanel extends StatelessWidget {
  const LingGlassPanel({
    super.key,
    required this.child,
    this.thickness = LingGlassThickness.regular,
    this.padding,
  });

  final Widget child;
  final LingGlassThickness thickness;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: thickness == LingGlassThickness.thick
            ? palette.surfaceContainer
            : palette.surface,
        borderRadius: BorderRadius.circular(palette.cardRadius),
        border: Border.all(color: palette.outlineVariant),
        boxShadow: palette.elevation,
      ),
      child: child,
    );
    return LingBackdrop(
      radius: BorderRadius.circular(palette.cardRadius),
      thickness: thickness,
      child: panel,
    );
  }
}

enum LingGlassThickness { ultraThin, thin, regular, thick }

class LingBackdrop extends StatelessWidget {
  const LingBackdrop({
    super.key,
    required this.child,
    this.radius,
    this.thickness = LingGlassThickness.regular,
  });

  final Widget child;
  final BorderRadius? radius;
  final LingGlassThickness thickness;

  @override
  Widget build(BuildContext context) {
    if (!LingTheme.of(context).palette.isFrostedGlass) return child;
    final (sigma, saturation) = switch (thickness) {
      LingGlassThickness.ultraThin => (14.0, 1.8),
      LingGlassThickness.thin => (22.0, 1.8),
      LingGlassThickness.regular => (34.0, 1.9),
      LingGlassThickness.thick => (54.0, 2.0),
    };
    final r = .213 * (1 - saturation);
    final g = .715 * (1 - saturation);
    final b = .072 * (1 - saturation);
    final filtered = BackdropFilter(
      filter: ui.ImageFilter.compose(
        inner: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        outer: ui.ColorFilter.matrix([
          r + saturation,
          g,
          b,
          0,
          0,
          r,
          g + saturation,
          b,
          0,
          0,
          r,
          g,
          b + saturation,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
      ),
      child: child,
    );
    return radius == null
        ? ClipRect(child: filtered)
        : ClipRRect(borderRadius: radius!, child: filtered);
  }
}

/// The base wallpaper is exported from the design's own glass.css/tokens.css.
class LingWallpaper extends StatelessWidget {
  const LingWallpaper({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    if (kIsWeb || !palette.isFrostedGlass) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: ColoredBox(
              color: palette.background,
              child: Image.asset(
                'assets/theme/frosted-wallpaper.png',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class LingStatusBar extends StatelessWidget {
  const LingStatusBar({super.key, this.title, this.trailing});

  final String? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return SizedBox(
      height: palette.space(3),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: palette.space(2)),
        child: Row(
          children: [
            Text(
              title ?? '21:40',
              style: TextStyle(
                fontFamily: palette.numberFont,
                color: palette.onSurfaceVariant,
              ),
            ),
            const Spacer(),
            trailing ??
                Icon(
                  Icons.wifi,
                  size: palette.space(2),
                  color: palette.onSurfaceVariant,
                ),
          ],
        ),
      ),
    );
  }
}

class LingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LingAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.large = false,
    this.xl = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final bool large;
  final bool xl;

  @override
  Size get preferredSize => Size.fromHeight(large ? 104 : 64);

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final bar = Material(
      color: palette.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.outlineVariant)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            large ? 12 : 10,
            18,
            large ? 14 : 12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 38,
                child: Row(
                  children: [
                    if (leading != null) leading!,
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: palette.displayFont,
                          fontSize: xl ? 27 : 19,
                          fontWeight: palette.displayWeight,
                          color: palette.onSurface,
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 7),
                Text(
                  subtitle!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return LingBackdrop(child: bar);
  }
}

class LingAppBarLarge extends LingAppBar {
  const LingAppBarLarge({
    super.key,
    required super.title,
    super.subtitle,
    super.leading,
    super.actions,
    super.xl,
  }) : super(large: true);
}

class LingNavBar extends StatelessWidget {
  const LingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.items = defaultLingNavItems,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LingNavItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return NavigationBar(
      selectedIndex: selectedIndex.clamp(0, items.length - 1),
      onDestinationSelected: onSelected,
      backgroundColor: palette.navBackground,
      indicatorColor: palette.navIndicator,
      destinations: [
        for (final item in items)
          NavigationDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon ?? item.icon),
            label: item.label,
          ),
      ],
    );
  }
}

class LingNavRail extends StatelessWidget {
  const LingNavRail({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.items = defaultLingNavItems,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LingNavItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return NavigationRail(
      selectedIndex: selectedIndex.clamp(0, items.length - 1),
      onDestinationSelected: onSelected,
      backgroundColor: palette.navBackground,
      indicatorColor: palette.navIndicator,
      labelType: NavigationRailLabelType.all,
      destinations: [
        for (final item in items)
          NavigationRailDestination(
            icon: Icon(item.icon),
            selectedIcon: Icon(item.selectedIcon ?? item.icon),
            label: Text(item.label),
          ),
      ],
    );
  }
}

class LingNavItem {
  const LingNavItem(this.label, this.icon, {this.selectedIcon});
  final String label;
  final IconData icon;
  final IconData? selectedIcon;
}

const defaultLingNavItems = <LingNavItem>[
  LingNavItem('时间墙', Icons.grid_view_rounded),
  LingNavItem('趋势', Icons.show_chart),
  LingNavItem('喜好礼物', Icons.favorite_border),
  LingNavItem('回忆', Icons.auto_awesome_outlined),
  LingNavItem('设置', Icons.settings_outlined),
];

enum LingStatusTone { info, run, warn, err }

String lingSyncTitle(core.SyncStatus status) => switch (status) {
  core.SyncStatus.IDLE => '等待同步',
  core.SyncStatus.SYNCING => '同步中',
  core.SyncStatus.CANCELLED => '同步已取消',
  core.SyncStatus.SUCCESS => '同步完成',
  core.SyncStatus.PARTIAL_SUCCESS => '同步部分完成',
  core.SyncStatus.FAILED => '同步失败',
  core.SyncStatus.PENDING_CONFIG => '等待配置',
  core.SyncStatus.AUTH_FAILED => '鉴权失败',
  core.SyncStatus.CONFIG_TIMEOUT => '配置加载超时',
};

/// 启动与同步共用的状态机呈现。A1-A10 与设置页只传状态和动作，
/// 阶段文案、进度与失败操作保持同源。
class LingSyncStateView extends StatelessWidget {
  const LingSyncStateView({
    super.key,
    required this.status,
    this.phase,
    this.completed = 0,
    this.total = 0,
    this.failedDates = const [],
    this.onRetry,
    this.onCancel,
    this.onOffline,
    this.onReload,
    this.onOpenConfig,
  });

  final core.SyncStatus status;
  final String? phase;
  final int completed;
  final int total;
  final List<LingFailedDate> failedDates;
  final VoidCallback? onRetry;
  final VoidCallback? onCancel;
  final VoidCallback? onOffline;
  final VoidCallback? onReload;
  final VoidCallback? onOpenConfig;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final progress = total <= 0
        ? null
        : (completed / total).clamp(0, 1).toDouble();
    final title =
        (status == core.SyncStatus.SYNCING ? phase : null) ??
        lingSyncTitle(status);
    final description = switch (status) {
      core.SyncStatus.CANCELLED => '已保留已同步内容，可以再次发起同步。',
      core.SyncStatus.SUCCESS => '所有日期都已完成同步。',
      core.SyncStatus.PARTIAL_SUCCESS => '部分日期同步失败，请按日期重试。',
      core.SyncStatus.FAILED => '同步没有完成，请检查网络后重试。',
      core.SyncStatus.PENDING_CONFIG => '未检测到有效的后端地址和访问令牌。',
      core.SyncStatus.AUTH_FAILED => '鉴权失败。配置文件中的 Token 已失效，请更新配置文件后重新启动应用。',
      core.SyncStatus.CONFIG_TIMEOUT => '配置加载超时，请检查应用配置文件后重新启动。',
      _ => null,
    };

    return KeyedSubtree(
      key: ValueKey('sync-state-${status.name}'),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: EdgeInsets.all(palette.space(3)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LingStatusBanner(
                  title: title,
                  description: description,
                  tone: _tone,
                  icon: _icon,
                  action: status == core.SyncStatus.SYNCING && onCancel != null
                      ? TextButton(onPressed: onCancel, child: const Text('取消'))
                      : null,
                ),
                if (progress != null) ...[
                  SizedBox(height: palette.space(2)),
                  LinearProgressIndicator(value: progress),
                  SizedBox(height: palette.space(1)),
                  Text(
                    '$completed / $total',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontFamily: palette.numberFont,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
                ],
                if (status == core.SyncStatus.PARTIAL_SUCCESS &&
                    failedDates.isNotEmpty) ...[
                  SizedBox(height: palette.space(2)),
                  LingFailedList(
                    items: failedDates,
                    onRetry: (_) => onRetry?.call(),
                    onRetryAll: onRetry,
                  ),
                ],
                if (status == core.SyncStatus.AUTH_FAILED ||
                    status == core.SyncStatus.FAILED) ...[
                  SizedBox(height: palette.space(2)),
                  _actions([
                    if (onRetry != null)
                      FilledButton(
                        onPressed: onRetry,
                        child: const Text('重试同步'),
                      ),
                    if (onOffline != null)
                      TextButton(
                        onPressed: onOffline,
                        child: const Text('离线查看'),
                      ),
                  ]),
                ],
                if (status == core.SyncStatus.CONFIG_TIMEOUT ||
                    status == core.SyncStatus.PENDING_CONFIG) ...[
                  SizedBox(height: palette.space(2)),
                  _actions([
                    if (onReload != null)
                      FilledButton(
                        onPressed: onReload,
                        child: const Text('重新加载'),
                      ),
                    if (onOpenConfig != null)
                      TextButton(
                        onPressed: onOpenConfig,
                        child: Text(
                          status == core.SyncStatus.PENDING_CONFIG
                              ? '配置后端'
                              : '查看配置说明',
                        ),
                      ),
                  ]),
                ],
                if (status == core.SyncStatus.CANCELLED && onRetry != null) ...[
                  SizedBox(height: palette.space(2)),
                  FilledButton(onPressed: onRetry, child: const Text('再次同步')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  LingStatusTone get _tone => switch (status) {
    core.SyncStatus.SYNCING => LingStatusTone.run,
    core.SyncStatus.PARTIAL_SUCCESS ||
    core.SyncStatus.CANCELLED => LingStatusTone.warn,
    core.SyncStatus.FAILED ||
    core.SyncStatus.AUTH_FAILED ||
    core.SyncStatus.CONFIG_TIMEOUT => LingStatusTone.err,
    _ => LingStatusTone.info,
  };

  IconData get _icon => switch (status) {
    core.SyncStatus.SYNCING => Icons.hourglass_top,
    core.SyncStatus.SUCCESS => Icons.check_circle_outline,
    core.SyncStatus.PARTIAL_SUCCESS => Icons.warning_amber_rounded,
    core.SyncStatus.CANCELLED => Icons.pause_circle_outline,
    core.SyncStatus.PENDING_CONFIG => Icons.settings_outlined,
    core.SyncStatus.AUTH_FAILED => Icons.lock_outline,
    core.SyncStatus.CONFIG_TIMEOUT => Icons.timer_outlined,
    _ => Icons.sync_problem_outlined,
  };

  Widget _actions(List<Widget> children) =>
      Row(mainAxisAlignment: MainAxisAlignment.center, children: children);
}

class LingStatusBanner extends StatelessWidget {
  const LingStatusBanner({
    super.key,
    required this.title,
    this.description,
    this.sub,
    this.action,
    this.tone = LingStatusTone.info,
    this.icon,
  });

  final String title;
  final String? description;
  final String? sub;
  final Widget? action;
  final LingStatusTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final accent = tone == LingStatusTone.err
        ? Theme.of(context).colorScheme.error
        : palette.primary;
    return Container(
      padding: EdgeInsets.all(palette.space(2)),
      decoration: BoxDecoration(
        color: palette.surfaceContainerLow,
        border: Border(left: BorderSide(color: accent, width: 3)),
        borderRadius: BorderRadius.circular(palette.cardRadius),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ??
                (tone == LingStatusTone.err
                    ? Icons.warning_amber_rounded
                    : Icons.info_outline),
            color: accent,
          ),
          SizedBox(width: palette.space(1)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: palette.onSurface,
                  ),
                ),
                if (description != null)
                  Text(
                    description!,
                    style: TextStyle(color: palette.onSurfaceVariant),
                  ),
                if (sub != null)
                  Text(
                    sub!,
                    style: TextStyle(
                      fontFamily: palette.numberFont,
                      color: palette.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

enum LingEmptyKind { none, filter, unsync, done }

class LingEmptyState extends StatelessWidget {
  const LingEmptyState({
    super.key,
    required this.title,
    this.description,
    this.kind = LingEmptyKind.none,
    this.actions = const [],
  });

  final String title;
  final String? description;
  final LingEmptyKind kind;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final icon = switch (kind) {
      LingEmptyKind.filter => Icons.filter_alt_off_outlined,
      LingEmptyKind.unsync => Icons.sync_problem_outlined,
      LingEmptyKind.done => Icons.check_circle_outline,
      LingEmptyKind.none => Icons.inbox_outlined,
    };
    return Center(
      child: Padding(
        padding: EdgeInsets.all(palette.space(3)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: palette.space(6), color: palette.onSurfaceVariant),
            SizedBox(height: palette.space(2)),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: palette.displayWeight,
                color: palette.onSurface,
              ),
            ),
            if (description != null) ...[
              SizedBox(height: palette.space(1)),
              Text(
                description!,
                textAlign: TextAlign.center,
                style: TextStyle(color: palette.onSurfaceVariant),
              ),
            ],
            if (actions.isNotEmpty) ...[
              SizedBox(height: palette.space(2)),
              Wrap(
                spacing: palette.space(1),
                runSpacing: palette.space(1),
                alignment: WrapAlignment.center,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LingErrorView extends StatelessWidget {
  const LingErrorView({
    super.key,
    required this.title,
    required this.body,
    this.meta = const [],
    this.actions = const [],
    this.icon = Icons.error_outline,
  });

  final String title;
  final String body;
  final List<({String label, String value})> meta;
  final List<Widget> actions;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(palette.space(3)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: palette.space(6),
              color: Theme.of(context).colorScheme.error,
            ),
            SizedBox(height: palette.space(2)),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: palette.displayWeight,
                color: palette.onSurface,
              ),
            ),
            SizedBox(height: palette.space(1)),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: palette.onSurfaceVariant),
            ),
            if (meta.isNotEmpty) ...[
              SizedBox(height: palette.space(2)),
              for (final item in meta)
                Padding(
                  padding: EdgeInsets.only(bottom: palette.space(1)),
                  child: Text(
                    '${item.label}  ${item.value}',
                    style: TextStyle(color: palette.onSurfaceVariant),
                  ),
                ),
            ],
            if (actions.isNotEmpty) ...[
              SizedBox(height: palette.space(2)),
              Wrap(spacing: palette.space(1), children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

class LingFailedDate {
  const LingFailedDate({required this.date, required this.reason});
  final String date;
  final String reason;
}

class LingFailedList extends StatelessWidget {
  const LingFailedList({
    super.key,
    this.items = const [],
    this.lastTry,
    this.onRetry,
    this.onRetryAll,
    this.busy = false,
  });
  final List<LingFailedDate> items;
  final String? lastTry;
  final ValueChanged<LingFailedDate>? onRetry;
  final VoidCallback? onRetryAll;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lastTry != null)
          Text(
            '上次尝试  $lastTry',
            style: TextStyle(color: palette.onSurfaceVariant),
          ),
        SizedBox(height: palette.space(1)),
        if (busy) const LinearProgressIndicator(),
        for (final item in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              item.date,
              style: TextStyle(
                fontFamily: palette.numberFont,
                color: palette.onSurface,
              ),
            ),
            subtitle: Text(
              item.reason,
              style: TextStyle(color: palette.onSurfaceVariant),
            ),
            trailing: TextButton(
              onPressed: onRetry == null ? null : () => onRetry!(item),
              child: const Text('重试'),
            ),
          ),
        if (onRetryAll != null || busy)
          FilledButton(
            onPressed: onRetryAll,
            child: Text('重试全部失败项（${items.length}）'),
          ),
      ],
    );
  }
}

class LingField extends StatelessWidget {
  const LingField({
    super.key,
    required this.label,
    required this.child,
    this.requiredField = false,
    this.error,
    this.counter,
    this.hint,
  });
  final String label;
  final Widget child;
  final bool requiredField;
  final String? error;
  final String? counter;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Padding(
      padding: EdgeInsets.only(bottom: palette.space(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: palette.onSurface,
                ),
              ),
              if (requiredField)
                Padding(
                  padding: EdgeInsets.only(left: palette.space(1)),
                  child: Text(
                    '必填',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (counter != null) ...[
                const Spacer(),
                Text(
                  counter!,
                  style: TextStyle(
                    fontFamily: palette.numberFont,
                    color: palette.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: palette.space(1)),
          child,
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (hint != null)
            Text(hint!, style: TextStyle(color: palette.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class LingKeyboardDismiss extends StatelessWidget {
  const LingKeyboardDismiss({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) {
      final focus = FocusManager.instance.primaryFocus;
      final render = focus?.context?.findRenderObject();
      if (render is! RenderBox || !render.hasSize) return;
      final rect = render.localToGlobal(Offset.zero) & render.size;
      if (!rect.contains(event.position)) focus?.unfocus();
    },
    child: child,
  );
}

class LingTextInput extends StatelessWidget {
  const LingTextInput({
    super.key,
    this.controller,
    this.initialValue,
    this.hintText,
    this.maxLines = 1,
    this.onChanged,
    this.enabled = true,
    this.errorText,
  });
  final TextEditingController? controller;
  final String? initialValue;
  final String? hintText;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final decoration = InputDecoration(
      hintText: hintText,
      errorText: errorText,
    );
    if (controller != null) {
      return TextField(
        controller: controller,
        enabled: enabled,
        onChanged: onChanged,
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
        maxLines: maxLines,
        decoration: decoration,
      );
    }
    return TextFormField(
      initialValue: initialValue,
      enabled: enabled,
      onChanged: onChanged,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      maxLines: maxLines,
      decoration: decoration,
    );
  }
}

class LingSelect<T> extends StatelessWidget {
  const LingSelect({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final selected = [
      for (final item in items)
        if (item.value == value) item,
    ];
    return PopupMenuButton<int>(
      enabled: onChanged != null,
      position: PopupMenuPosition.under,
      color: palette.isFrostedGlass ? const Color(0xFF101A2F) : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(color: palette.outline),
      ),
      constraints: const BoxConstraints(maxHeight: 300, minWidth: 160),
      padding: EdgeInsets.zero,
      onSelected: (index) => onChanged?.call(items[index].value),
      itemBuilder: (context) => [
        for (final (index, item) in items.indexed)
          PopupMenuItem<int>(
            key: index == 0 ? const ValueKey('ling-select-menu') : null,
            value: index,
            height: 40,
            child: Row(
              children: [
                Expanded(child: item.child),
                if (item.value == value)
                  Icon(Icons.check, size: 16, color: palette.primary),
              ],
            ),
          ),
      ],
      child: Container(
        key: const ValueKey('ling-select-trigger'),
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: palette.chipSurface,
          border: Border.all(color: palette.outline),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          children: [
            Expanded(
              child: DefaultTextStyle(
                style: TextStyle(color: palette.onSurface, fontSize: 14),
                child: selected.isNotEmpty
                    ? selected.first.child
                    : Text(hint ?? '请选择'),
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: palette.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class LingSegmented<T> extends StatelessWidget {
  const LingSegmented({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
    this.labels,
  });
  final List<T> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    segments: [
      for (var i = 0; i < values.length; i++)
        ButtonSegment<T>(
          value: values[i],
          label: Text(
            labels != null && i < labels!.length
                ? labels![i]
                : describeIdentity(values[i]),
          ),
        ),
    ],
    selected: {selected},
    onSelectionChanged: (set) {
      if (set.isNotEmpty) onChanged(set.first);
    },
  );
}

String describeIdentity(Object? value) => value is String ? value : '$value';

class LingRadioRows<T> extends StatelessWidget {
  const LingRadioRows({
    super.key,
    required this.values,
    required this.selected,
    required this.onChanged,
    this.labels,
    this.subtitles,
  });
  final List<T> values;
  final T selected;
  final ValueChanged<T> onChanged;
  final List<String>? labels;
  final List<String?>? subtitles;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < values.length; i++)
        RadioListTile<T>(
          value: values[i],
          groupValue: selected,
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          title: Text(
            labels != null && i < labels!.length
                ? labels![i]
                : describeIdentity(values[i]),
          ),
          subtitle:
              subtitles != null &&
                  i < subtitles!.length &&
                  subtitles![i] != null
              ? Text(subtitles![i]!)
              : null,
        ),
    ],
  );
}

class LingSwitchRow extends StatelessWidget {
  const LingSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    value: value,
    onChanged: onChanged,
    title: Text(label),
    subtitle: subtitle == null ? null : Text(subtitle!),
  );
}

class LingStars extends StatelessWidget {
  const LingStars({
    super.key,
    required this.value,
    this.onChanged,
    this.small = false,
  });
  final int value;
  final ValueChanged<int>? onChanged;
  final bool small;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        IconButton(
          padding: EdgeInsets.zero,
          constraints: BoxConstraints.tightFor(
            width: small ? 20 : 32,
            height: small ? 20 : 32,
          ),
          onPressed: onChanged == null ? null : () => onChanged!(i),
          icon: Icon(
            i <= value ? Icons.star : Icons.star_border,
            size: small ? 14 : 20,
          ),
        ),
    ],
  );
}

class LingFormFoot extends StatelessWidget {
  const LingFormFoot({
    super.key,
    this.onCancel,
    this.onSave,
    this.saveEnabled = true,
    this.cancelLabel = '取消',
    this.saveLabel = '保存',
  });
  final VoidCallback? onCancel;
  final VoidCallback? onSave;
  final bool saveEnabled;
  final String cancelLabel;
  final String saveLabel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(LingTheme.of(context).palette.space(2)),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(onPressed: onCancel, child: Text(cancelLabel)),
        SizedBox(width: LingTheme.of(context).palette.space(1)),
        FilledButton(
          onPressed: saveEnabled ? onSave : null,
          child: Text(saveLabel),
        ),
      ],
    ),
  );
}

class LingBottomSheet extends StatelessWidget {
  const LingBottomSheet({
    super.key,
    this.title,
    this.subtitle,
    required this.children,
    this.cancelLabel = '取消',
    this.onCancel,
  });
  final String? title;
  final String? subtitle;
  final List<Widget> children;
  final String cancelLabel;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(palette.space(2)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SizedBox(
                width: palette.space(5),
                child: Divider(thickness: 3),
              ),
            ),
            if (title != null)
              Text(
                title!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: palette.displayWeight,
                ),
              ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(color: palette.onSurfaceVariant),
              ),
            ...children,
            TextButton(
              onPressed: onCancel ?? () => Navigator.of(context).pop(),
              child: Text(cancelLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class LingSheetHost {
  const LingSheetHost._();
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = false,
  }) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: LingTheme.of(context).palette.scrim,
    builder: (context) {
      final palette = LingTheme.of(context).palette;
      final radius = BorderRadius.vertical(
        top: Radius.circular(palette.cardRadius * 1.5),
      );
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height *
              (isScrollControlled ? .88 : .76),
        ),
        child: LingBackdrop(
          radius: radius,
          thickness: LingGlassThickness.thick,
          child: Material(
            color: palette.isFrostedGlass
                ? palette.surfaceContainer
                : palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(color: palette.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 9, bottom: 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.outline,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const SizedBox(width: 34, height: 4),
                  ),
                ),
                Flexible(child: builder(context)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

Future<T?> showLingDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showDialog<T>(
  context: context,
  barrierColor: LingTheme.of(context).palette.scrim,
  builder: builder,
);

/// Centered confirmation/form surface shared by native routes.
class LingStyledDialog extends StatelessWidget {
  const LingStyledDialog({
    super.key,
    this.title,
    required this.content,
    this.actions = const [],
  });

  final Widget? title;
  final Widget content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final size = MediaQuery.sizeOf(context);
    final width = (size.width * .84).clamp(0.0, 376.0);
    final radius = BorderRadius.circular(palette.cardRadius * 1.1);
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      constraints: BoxConstraints.tightFor(width: width),
      child: LingBackdrop(
        radius: radius,
        thickness: LingGlassThickness.thick,
        child: Material(
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: palette.outlineVariant),
          ),
          color: palette.isFrostedGlass
              ? palette.surfaceContainer
              : palette.surface,
          clipBehavior: Clip.antiAlias,
          child: Container(
            constraints: BoxConstraints(maxHeight: size.height * .84),
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  DefaultTextStyle.merge(
                    style: TextStyle(
                      fontFamily: palette.displayFont,
                      fontWeight: palette.displayWeight,
                      fontSize: 15.5,
                    ),
                    child: title!,
                  ),
                  const SizedBox(height: 10),
                ],
                Flexible(
                  child: SingleChildScrollView(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: palette.onSurfaceVariant,
                        fontSize: 12.5,
                        height: 1.6,
                      ),
                      child: content,
                    ),
                  ),
                ),
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  OverflowBar(
                    alignment: MainAxisAlignment.end,
                    spacing: 8,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LingDraggableSheet extends StatelessWidget {
  const LingDraggableSheet({
    super.key,
    required this.builder,
    this.initialChildSize = .35,
    this.minChildSize = .2,
    this.maxChildSize = .9,
  });
  final ScrollableWidgetBuilder builder;
  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    initialChildSize: initialChildSize,
    minChildSize: minChildSize,
    maxChildSize: maxChildSize,
    builder: builder,
  );
}

class LingMenu extends StatelessWidget {
  const LingMenu({
    super.key,
    required this.label,
    required this.items,
    this.onSelected,
  });
  final Widget label;
  final List<PopupMenuEntry<String>> items;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    itemBuilder: (_) => items,
    onSelected: onSelected,
    child: label,
  );
}

class LingDialog {
  const LingDialog._();
  static Future<bool?> confirm(
    BuildContext context, {
    required String title,
    required String body,
    String cancel = '取消',
    String confirm = '确定',
    bool danger = false,
  }) => showLingDialog<bool>(
    context: context,
    builder: (_) => LingStyledDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          child: Text(confirm),
        ),
      ],
    ),
  );
}

class LingFilterGroup {
  const LingFilterGroup({required this.title, required this.options});
  final String title;
  final List<LingFilterOption> options;
}

class LingFilterOption {
  const LingFilterOption({required this.label, this.selected = false});
  final String label;
  final bool selected;
}

class LingFilterSheet extends StatelessWidget {
  const LingFilterSheet({
    super.key,
    required this.groups,
    this.resultCount,
    this.onReset,
    this.onApply,
  });
  final List<LingFilterGroup> groups;
  final int? resultCount;
  final VoidCallback? onReset;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return SingleChildScrollView(
      padding: EdgeInsets.all(palette.space(2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in groups)
            Padding(
              padding: EdgeInsets.only(bottom: palette.space(2)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.title,
                    style: TextStyle(
                      fontWeight: palette.displayWeight,
                      color: palette.onSurface,
                    ),
                  ),
                  SizedBox(height: palette.space(1)),
                  Wrap(
                    spacing: palette.space(1),
                    runSpacing: palette.space(1),
                    children: [
                      for (final option in group.options)
                        FilterChip(
                          label: Text(option.label),
                          selected: option.selected,
                          onSelected: (_) {},
                        ),
                    ],
                  ),
                ],
              ),
            ),
          Row(
            children: [
              TextButton(onPressed: onReset, child: const Text('重置')),
              const Spacer(),
              FilledButton(
                onPressed: onApply,
                child: Text(resultCount == null ? '应用' : '查看 $resultCount 条结果'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class LingSetRow extends StatelessWidget {
  const LingSetRow({
    super.key,
    required this.label,
    this.value,
    this.icon,
    this.onTap,
    this.enabled = true,
  });
  final String label;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ListTile(
    enabled: enabled,
    leading: icon == null ? null : Icon(icon),
    title: Text(label),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          Text(
            value!,
            style: TextStyle(
              color: LingTheme.of(context).palette.onSurfaceVariant,
            ),
          ),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
    onTap: onTap,
  );
}

class LingPeriodNav extends StatelessWidget {
  const LingPeriodNav({
    super.key,
    required this.label,
    this.subtitle,
    this.onPrevious,
    this.onNext,
    this.onLabelTap,
    this.previousKey,
    this.labelKey,
    this.nextKey,
  });
  final String label;
  final String? subtitle;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onLabelTap;
  final Key? previousKey;
  final Key? labelKey;
  final Key? nextKey;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        key: previousKey,
        onPressed: onPrevious,
        tooltip: '上一个周期',
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: InkWell(
          key: labelKey,
          onTap: onLabelTap,
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    color: LingTheme.of(context).palette.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ),
      ),
      IconButton(
        key: nextKey,
        onPressed: onNext,
        tooltip: '下一个周期',
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class LingDocSection {
  const LingDocSection({required this.title, required this.paragraphs});
  final String title;
  final List<String> paragraphs;
}

class LingDocSections extends StatelessWidget {
  const LingDocSections({super.key, required this.sections});
  final List<LingDocSection> sections;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final section in sections)
          Padding(
            padding: EdgeInsets.only(bottom: palette.space(3)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.title,
                  style: TextStyle(
                    fontWeight: palette.displayWeight,
                    fontSize: 17,
                    color: palette.onSurface,
                  ),
                ),
                for (final text in section.paragraphs)
                  Padding(
                    padding: EdgeInsets.only(top: palette.space(1)),
                    child: Text(
                      text,
                      style: TextStyle(
                        height: 1.5,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class LingThemeTile extends StatelessWidget {
  const LingThemeTile({
    super.key,
    required this.theme,
    required this.title,
    this.subtitle,
    this.selected = false,
    this.onTap,
  });
  final core.Theme theme;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = kPalettes[theme]!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(palette.cardRadius),
      child: Container(
        padding: EdgeInsets.all(LingTheme.of(context).palette.space(2)),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(palette.cardRadius),
          border: Border.all(
            color: selected ? palette.primary : palette.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: palette.space(14),
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(palette.cardRadius),
              ),
              child: Theme(
                data: lingThemeData(theme),
                child: const ExcludeSemantics(
                  child: IgnorePointer(child: _ThemePreview()),
                ),
              ),
            ),
            SizedBox(height: LingTheme.of(context).palette.space(1)),
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: palette.displayWeight,
                      color: palette.onSurface,
                    ),
                  ),
                ),
                if (selected)
                  Icon(
                    Icons.check_circle,
                    size: palette.space(2),
                    color: palette.primary,
                    semanticLabel: '当前使用',
                  ),
              ],
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(color: palette.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    const samples = [
      (11, core.EmotionColorFamily.WARM_YELLOW, core.WeatherType.SUNNY),
      (12, core.EmotionColorFamily.GRAY_BROWN, core.WeatherType.CLOUDY),
      (13, core.EmotionColorFamily.PINK, core.WeatherType.PARTLY_CLOUDY),
      (14, core.EmotionColorFamily.LIGHT_BLUE, core.WeatherType.LIGHT_RAIN),
    ];
    Widget dayTile(int index) {
      final (day, color, weather) = samples[index];
      return Expanded(
        child: Container(
          key: const ValueKey('theme-preview-day'),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: palette.emotion[color],
            borderRadius: BorderRadius.circular(palette.cardRadius * .4),
            border: Border.all(color: palette.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$day',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: palette.coverLevelInk,
                ),
              ),
              WeatherIcon(weather, size: 11),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [dayTile(0), const SizedBox(width: 4), dayTile(1)],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            children: [dayTile(2), const SizedBox(width: 4), dayTile(3)],
          ),
        ),
      ],
    );
  }
}

enum LingMessageDirection { incoming, outgoing, system }

class LingMessageBubble extends StatelessWidget {
  const LingMessageBubble({
    super.key,
    required this.text,
    this.direction = LingMessageDirection.incoming,
    this.time,
    this.sender,
    this.child,
  });
  final String text;
  final LingMessageDirection direction;
  final String? time;
  final String? sender;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    if (direction == LingMessageDirection.system)
      return Center(
        child: Text(text, style: TextStyle(color: palette.onSurfaceVariant)),
      );
    final outgoing = direction == LingMessageDirection.outgoing;
    return Align(
      alignment: outgoing ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        margin: EdgeInsets.only(bottom: palette.space(1)),
        padding: EdgeInsets.all(palette.space(1.5)),
        decoration: BoxDecoration(
          color: outgoing ? palette.primaryContainer : palette.surfaceContainer,
          borderRadius: BorderRadius.circular(palette.cardRadius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sender != null)
              Text(
                sender!,
                style: TextStyle(fontSize: 12, color: palette.onSurfaceVariant),
              ),
            child ?? Text(text, style: TextStyle(color: palette.onSurface)),
            if (time != null)
              Text(
                time!,
                style: TextStyle(
                  fontFamily: palette.numberFont,
                  fontSize: 11,
                  color: palette.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// P2/P3 使用的统一日卡片入口，具体状态逻辑仍由原有 [DayCard] 负责。
class LingDayCard extends StatelessWidget {
  const LingDayCard({
    super.key,
    required this.record,
    this.face = core.CardState.COVER,
    this.onToggle,
    this.onOpen,
    this.onLongPress,
    this.highlighted = false,
  });
  final DayRecord record;
  final core.CardState face;
  final VoidCallback? onToggle;
  final VoidCallback? onOpen;
  final VoidCallback? onLongPress;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => DayCard(
    record: record,
    face: face,
    onToggle: onToggle ?? () {},
    onOpen: onOpen ?? () {},
    onLongPress: onLongPress,
    highlighted: highlighted,
  );
}

class LingCover extends StatelessWidget {
  const LingCover({
    super.key,
    this.child,
    this.emotionFamily,
    this.veil = true,
  });
  final Widget? child;
  final core.EmotionColorFamily? emotionFamily;
  final bool veil;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final color = palette.emotionColor(emotionFamily);
    return Stack(
      fit: StackFit.expand,
      children: [
        child ?? ColoredBox(color: palette.surfaceContainerLow),
        if (veil && emotionFamily != null)
          ColoredBox(color: color.withValues(alpha: palette.emotionVeil)),
      ],
    );
  }
}

class LingChartSeries {
  const LingChartSeries({
    required this.label,
    required this.values,
    this.color,
  });
  final String label;
  final List<double?> values;
  final Color? color;
}

class LingLineChart extends StatelessWidget {
  const LingLineChart({
    super.key,
    required this.series,
    this.labels = const [],
    this.height = 180,
  });
  final List<LingChartSeries> series;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: _LingLinePainter(
        series: series,
        labels: labels,
        palette: LingTheme.of(context).palette,
      ),
    ),
  );
}

class _LingLinePainter extends CustomPainter {
  const _LingLinePainter({
    required this.series,
    required this.labels,
    required this.palette,
  });
  final List<LingChartSeries> series;
  final List<String> labels;
  final LingPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final chart = Rect.fromLTWH(
      palette.space(3),
      palette.space(1),
      size.width - palette.space(4),
      size.height - palette.space(3),
    );
    final grid = Paint()
      ..color = palette.outlineVariant
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = chart.bottom - chart.height * i / 4;
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), grid);
    }
    for (var index = 0; index < series.length; index++) {
      final values = series[index].values;
      if (values.isEmpty) continue;
      final path = Path();
      var open = false;
      for (var i = 0; i < values.length; i++) {
        final value = values[i];
        if (value == null) {
          open = false;
          continue;
        }
        final x = values.length == 1
            ? chart.center.dx
            : chart.left + chart.width * i / (values.length - 1);
        final y = chart.bottom - chart.height * value.clamp(0, 100) / 100;
        if (!open) {
          path.moveTo(x, y);
          open = true;
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(
          Offset(x, y),
          3,
          Paint()..color = series[index].color ?? palette.primary,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = series[index].color ?? palette.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LingLinePainter oldDelegate) =>
      !listEquals(oldDelegate.series, series) || oldDelegate.palette != palette;
}

class LingHeatCell {
  const LingHeatCell({
    required this.date,
    required this.day,
    this.family,
    this.score,
    this.pending = false,
    this.opacity,
    this.onTap,
  });
  final String date;
  final int day;
  final core.EmotionColorFamily? family;
  final int? score;
  final bool pending;
  final double? opacity;
  final VoidCallback? onTap;
}

class LingHeatCalendar extends StatelessWidget {
  const LingHeatCalendar({
    super.key,
    required this.cells,
    this.firstWeekday = 0,
  });
  final List<LingHeatCell> cells;
  final int firstWeekday;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final children = <Widget>[
      for (final label in const ['一', '二', '三', '四', '五', '六', '日'])
        Center(
          child: Text(label, style: TextStyle(color: palette.onSurfaceVariant)),
        ),
      for (var i = 0; i < firstWeekday; i++) const SizedBox.shrink(),
      for (final cell in cells)
        InkWell(
          key: ValueKey('emotion-cell-${cell.date}'),
          onTap: cell.onTap,
          child: Container(
            margin: EdgeInsets.all(palette.space(.25)),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color:
                  (cell.pending
                          ? palette.emotionNeutral
                          : palette.emotionColor(cell.family))
                      .withValues(alpha: cell.opacity ?? 1),
              borderRadius: BorderRadius.circular(palette.chipRadius),
            ),
            child: Text(
              '${cell.day}',
              style: TextStyle(color: palette.onSurface),
            ),
          ),
        ),
    ];
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: children,
    );
  }
}

class LingHeatLegend extends StatelessWidget {
  const LingHeatLegend({super.key, this.steps = 4});
  final int steps;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    final colors = palette.emotion.values.take(steps).toList();
    return Wrap(
      spacing: palette.space(1),
      children: [
        for (var i = 0; i < colors.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: palette.space(2),
                height: palette.space(2),
                color: colors[i],
              ),
              SizedBox(width: palette.space(.5)),
              Text(
                '${i + 1}',
                style: TextStyle(color: palette.onSurfaceVariant),
              ),
            ],
          ),
      ],
    );
  }
}
