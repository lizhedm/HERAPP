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
    if (years.isEmpty) return YearEmptyState(onOpenSettings: onOpenSettings);
    final palette = LingTheme.of(context).palette;
    return ListView.separated(
      key: const ValueKey('year-view'),
      padding: const EdgeInsets.all(16),
      itemCount: years.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final year = years[index];
        return _YearCard(year: year, palette: palette, onTap: () => onOpenYear(year.year));
      },
    );
  }
}

class _YearCard extends StatelessWidget {
  const _YearCard({required this.year, required this.palette, required this.onTap});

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
                      style: TextStyle(fontSize: 11, color: palette.onSurfaceVariant),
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
              Icon(Icons.chevron_right, size: 17, color: palette.onSurfaceVariant),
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
    final height = days == 0 ? 3.0 : (6 + (days / 31) * 12).clamp(6, 18).toDouble();
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: days == 0 ? palette.surfaceContainer : palette.primaryContainer,
          borderRadius: BorderRadius.vertical(top: Radius.circular(palette.chipRadius == 0 ? 0 : 1.5)),
        ),
      ),
    );
  }

  Widget _metric(LingPalette palette, String label, int? value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 9.5, color: palette.onSurfaceVariant)),
        Text(scoreText(value), key: ValueKey('year-${year.year}-$label'), style: _number(palette, 15)),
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
    required this.onOpenMonth,
    required this.onBack,
  });

  final int year;
  final List<MonthCell> months;
  final ValueChanged<int> onOpenMonth;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final palette = LingTheme.of(context).palette;
    assert(months.length == 12, '月份选择页固定 12 格');
    return Column(
      key: const ValueKey('month-picker'),
      children: [
        _PageHeader(title: '$year 年', onBack: onBack),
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
                onTap: month.hasRecords ? () => onOpenMonth(month.month) : null,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MonthCellView extends StatelessWidget {
  const _MonthCellView({required this.cell, required this.palette, required this.onTap});

  final MonthCell cell;
  final LingPalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      key: ValueKey('month-cell-${cell.month}'),
      color: enabled ? palette.surface : palette.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(palette.cardRadius * 0.8),
        side: BorderSide(
          color: enabled ? palette.outline : palette.outlineVariant,
          style: enabled ? BorderStyle.solid : BorderStyle.solid,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(palette.cardRadius * 0.8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 11, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${cell.month}月',
                  style: TextStyle(
                    fontFamily: palette.numberFont,
                    fontWeight: palette.numberWeight,
                    fontSize: 17,
                    color: enabled ? palette.onSurface : palette.onSurfaceVariant,
                  )),
              const SizedBox(height: 2),
              Text(
                enabled ? '${cell.recordedDays} 天' : '无记录',
                key: ValueKey('month-days-${cell.month}'),
                style: TextStyle(fontSize: 9.5, color: palette.onSurfaceVariant),
              ),
              const Spacer(),
              if (enabled)
                Row(
                  children: [
                    WeatherIcon(cell.weather, size: 17),
                    const SizedBox(width: 5),
                    Text(scoreText(cell.averageOverall),
                        key: ValueKey('month-score-${cell.month}'),
                        style: TextStyle(
                          fontFamily: palette.numberFont,
                          fontWeight: palette.numberWeight,
                          fontSize: 13,
                        )),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            key: const ValueKey('back'),
            tooltip: '返回',
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
          ),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
