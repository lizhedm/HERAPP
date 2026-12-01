import 'package:material_ui/material_ui.dart';

import '../theme/ling_theme.dart';
import '../widgets/parts/ling_parts.dart';
import 'marks.dart';
import 'time_wall_data.dart';

/// 年视图。每个年份一张卡片，展示 5 项摘要，不展示年度关系天气（需求 4.1）。
class YearView extends StatelessWidget {
  const YearView({
    super.key,
    required this.years,
    required this.onOpenYear,
    required this.onOpenSettings,
  });

  final List<YearSummary> years;
  final ValueChanged<int> onOpenYear;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    return Column(
      children: [
        const LingAppBarLarge(title: '时间墙', subtitle: '按年倒序 · 点年份进入月份选择'),
        Expanded(
          child: years.isEmpty
              ? YearEmptyState(onOpenSettings: onOpenSettings)
              : ListView.separated(
                  key: const ValueKey('year-view'),
                  padding: const EdgeInsets.all(18),
                  itemCount: years.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final year = years[index];
                    return _YearCard(
                      year: year,
                      palette: palette,
                      onTap: () => onOpenYear(year.year),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _YearCard extends StatelessWidget {
  const _YearCard({
    required this.year,
    required this.palette,
    required this.onTap,
  });

  final YearSummary year;
  final LingPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: ValueKey('year-card-${year.year}'),
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        side: BorderSide(color: palette.outline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              Text('${year.year}', style: _number(palette, 32)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '有记录 ${year.monthsWithRecords} 个月 · 共 ${year.totalDays} 天',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _metric(palette, '平均总分', year.averageOverall),
                        const SizedBox(width: 16),
                        _metric(palette, '平均亲密度', year.averageIntimacy),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _spark(palette),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 17,
                color: palette.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 12 个月的记录量。无记录的月份退成 3px 的底色短条。
  Widget _spark(LingPalette palette) {
    return SizedBox(
      key: ValueKey('year-spark-${year.year}'),
      height: 18,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var month = 1; month <= 12; month++) ...[
            if (month > 1) const SizedBox(width: 2),
            Expanded(child: _bar(palette, year.daysByMonth[month] ?? 0)),
          ],
        ],
      ),
    );
  }

  Widget _bar(LingPalette palette, int days) {
    final height = days == 0
        ? 3.0
        : (6 + (days / 31) * 12).clamp(6, 18).toDouble();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: days == 0
              ? palette.surfaceContainer
              : palette.primaryContainer,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(palette.chipRadius == 0 ? 0 : 1.5),
          ),
        ),
      ),
    );
  }

  Widget _metric(LingPalette palette, String label, int? value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 9.5, color: palette.onSurfaceVariant),
        ),
        Text(
          scoreText(value),
          key: ValueKey('year-${year.year}-$label'),
          style: _number(palette, 15),
        ),
      ],
    );
  }

  TextStyle _number(LingPalette palette, double size) => TextStyle(
    fontFamily: palette.numberFont,
    fontWeight: palette.numberWeight,
    fontSize: size,
    color: palette.onSurface,
  );
}

/// 年视图空状态。手动同步的唯一入口在设置页，这里只提供跳转（需求 4.2）。
class YearEmptyState extends StatelessWidget {
  const YearEmptyState({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return KeyedSubtree(
      key: const ValueKey('year-empty'),
      child: LingEmptyState(
        title: '还没有同步任何聊天记录',
        description: '同步由配置驱动，开启启动自动同步或等待定时同步后，这里会按年份展示记录',
        kind: LingEmptyKind.unsync,
        actions: [
          FilledButton(
            key: const ValueKey('go-settings'),
            onPressed: onOpenSettings,
            child: const Text('去设置看看'),
          ),
        ],
      ),
    );
  }
}

/// 年内月份选择页。12 格，每行 3 个；无记录的月份为禁用态（需求 4.3）。
class MonthPickerPage extends StatelessWidget {
  const MonthPickerPage({
    super.key,
    required this.year,
    required this.months,
    this.today,
    this.onPreviousYear,
    this.onNextYear,
    required this.onOpenMonth,
    required this.onBack,
  });

  final int year;
  final List<MonthCell> months;
  final DateTime? today;
  final VoidCallback? onPreviousYear;
  final VoidCallback? onNextYear;
  final ValueChanged<int> onOpenMonth;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    assert(months.length == 12, '月份选择页固定 12 格');
    return Column(
      key: const ValueKey('month-picker'),
      children: [
        Container(
          key: const ValueKey('picker-year-nav'),
          decoration: BoxDecoration(
            color: palette.surfaceContainerLow,
            border: Border(bottom: BorderSide(color: palette.outlineVariant)),
          ),
          child: LingPeriodNav(
            label: '$year 年',
            subtitle:
                '有记录 ${months.where((cell) => cell.hasRecords).length} 个月 · 共 ${months.fold<int>(0, (total, cell) => total + cell.recordedDays)} 天',
            onPrevious: onPreviousYear,
            onNext: onNextYear,
          ),
        ),
        _PageHeader(title: '选择月份', subtitle: '点击有记录的月份进入月视图', onBack: onBack),
        Expanded(
          child: GridView.builder(
            key: const ValueKey('month-grid'),
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 9,
              crossAxisSpacing: 9,
              childAspectRatio: 1.15,
            ),
            itemCount: months.length,
            itemBuilder: (context, index) {
              final month = months[index];
              return _MonthCellView(
                cell: month,
                palette: palette,
                isToday: today?.year == year && today?.month == month.month,
                onTap:
                    month.hasRecords ||
                        (today?.year == year && today?.month == month.month)
                    ? () => onOpenMonth(month.month)
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MonthCellView extends StatelessWidget {
  const _MonthCellView({
    required this.cell,
    required this.palette,
    required this.isToday,
    required this.onTap,
  });

  final MonthCell cell;
  final LingPalette palette;
  final bool isToday;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return CustomPaint(
      foregroundPainter: enabled
          ? null
          : _DashedOutline(palette.outlineVariant),
      child: Material(
        key: ValueKey('month-cell-${cell.month}'),
        color: enabled ? palette.surface : palette.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(palette.cardRadius * 0.8),
          side: enabled ? BorderSide(color: palette.outline) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(palette.cardRadius * 0.8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 11, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${cell.month}月',
                  style: TextStyle(
                    fontFamily: palette.numberFont,
                    fontWeight: palette.numberWeight,
                    fontSize: 17,
                    color: enabled
                        ? palette.onSurface
                        : palette.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  cell.recordedDays == 0 && isToday
                      ? '今天'
                      : enabled
                      ? '${cell.recordedDays} 天'
                      : '无记录',
                  key: ValueKey('month-days-${cell.month}'),
                  style: TextStyle(
                    fontSize: 9.5,
                    color: palette.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (enabled)
                  Row(
                    children: [
                      WeatherIcon(cell.weather, size: 17),
                      const SizedBox(width: 5),
                      Text(
                        scoreText(cell.averageOverall),
                        key: ValueKey('month-score-${cell.month}'),
                        style: TextStyle(
                          fontFamily: palette.numberFont,
                          fontWeight: palette.numberWeight,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedOutline extends CustomPainter {
  const _DashedOutline(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dash = 4.0;
    const gap = 3.0;
    for (var x = 8.0; x < size.width - 8; x += dash + gap) {
      final end = (x + dash).clamp(0.0, size.width - 8);
      canvas.drawLine(Offset(x, 0), Offset(end, 0), paint);
      canvas.drawLine(Offset(x, size.height), Offset(end, size.height), paint);
    }
    for (var y = 8.0; y < size.height - 8; y += dash + gap) {
      final end = (y + dash).clamp(0.0, size.height - 8);
      canvas.drawLine(Offset(0, y), Offset(0, end), paint);
      canvas.drawLine(Offset(size.width, y), Offset(size.width, end), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedOutline oldDelegate) =>
      oldDelegate.color != color;
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, this.subtitle, required this.onBack});

  final String title;
  final String? subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 18, 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('back'),
            tooltip: '返回',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11,
                    color: LingTheme.of(context).palette.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
