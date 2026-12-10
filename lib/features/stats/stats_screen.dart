import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/monthly_stats.dart';
import '../empty_art.dart';
import '../../domain/units.dart';
import '../home/common.dart' show categoryIcon;
import '../providers.dart';

/// Monthly spending and consumption for inventory items.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

enum _ItemFilter { all, wasted, inUse, finished, unused }

class _StatsScreenState extends ConsumerState<StatsScreen> {
  DateTime _month = MonthlyStats.monthStart(DateTime.now());
  _ItemFilter _filter = _ItemFilter.all;

  /// Last report shown. While the next month loads, it stays on screen so the
  /// charts animate from the old values to the new ones instead of flashing a
  /// spinner.
  MonthlyReport? _shown;

  bool get _isCurrentMonth =>
      _month == MonthlyStats.monthStart(DateTime.now());

  void _shift(int months) {
    setState(() {
      _month = DateTime(_month.year, _month.month + months);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(monthlyReportProvider(_month));
    final loaded = reportAsync.value;
    if (loaded != null) _shown = loaded;
    final shown = _shown;

    return Scaffold(
      appBar: AppBar(title: const Text('Monthly stats')),
      body: Column(
        children: [
          _MonthPicker(
            month: _month,
            canGoForward: !_isCurrentMonth,
            onPrevious: () => _shift(-1),
            onNext: () => _shift(1),
          ),
          Expanded(
            child: reportAsync.when(
              loading: () => shown == null || shown.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : _ReportView(
                      report: shown,
                      filter: _filter,
                      onFilter: (f) => setState(() => _filter = f),
                    ),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (report) => report.isEmpty
                  ? const _EmptyMonth()
                  : _ReportView(
                      report: report,
                      filter: _filter,
                      onFilter: (f) => setState(() => _filter = f),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthPicker extends StatelessWidget {
  const _MonthPicker({
    required this.month,
    required this.canGoForward,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final bool canGoForward;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrevious,
          ),
          Expanded(
            child: Text(
              DateFormat.yMMMM().format(month),
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(Icons.chevron_right),
            onPressed: canGoForward ? onNext : null,
          ),
        ],
      ),
    );
  }
}

class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyMonthArt(color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 16),
            const Text(
              'Nothing bought or used this month.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportView extends StatelessWidget {
  const _ReportView({
    required this.report,
    required this.filter,
    required this.onFilter,
  });

  final MonthlyReport report;
  final _ItemFilter filter;
  final ValueChanged<_ItemFilter> onFilter;

  bool _matches(ItemMonthStats i) => switch (filter) {
        _ItemFilter.all => true,
        _ItemFilter.wasted => i.status == ConsumptionStatus.wasted,
        _ItemFilter.inUse => i.status == ConsumptionStatus.inUse,
        _ItemFilter.finished => i.status == ConsumptionStatus.finished,
        _ItemFilter.unused => i.status == ConsumptionStatus.unused,
      };

  @override
  Widget build(BuildContext context) {
    final items = report.items.where(_matches).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        _SummaryGrid(report: report),
        if (report.usedPaise + report.wastedPaise > 0) ...[
          const SizedBox(height: 20),
          const _SectionTitle('Used vs wasted'),
          const SizedBox(height: 8),
          _UsedWastedChart(report: report),
        ],
        if (report.categories.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _SectionTitle('Spending by category'),
          const SizedBox(height: 8),
          _CategoryBreakdown(report: report),
        ],
        const SizedBox(height: 20),
        const _SectionTitle('Item consumption'),
        const SizedBox(height: 8),
        _StatusFilter(report: report, selected: filter, onSelected: onFilter),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('No items match.', textAlign: TextAlign.center),
          )
        else
          for (final item in items) ...[
            _ItemTile(item: item),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(fontWeight: FontWeight.w700),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.report});

  final MonthlyReport report;

  String _percent(double v) => '${(v * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final change = report.spendChange;
    String? changeText;
    Color? changeColor;
    if (change != null) {
      final up = change >= 0;
      changeText = '${up ? '▲' : '▼'} ${_percent(change.abs())} vs last month';
      changeColor = up ? scheme.error : scheme.primary;
    }

    final waste = report.wasteRate;
    final tiles = [
      _StatTile(
        label: 'Spent on items',
        value: PantryUnits.formatPaise(report.itemSpendPaise),
        note: changeText ?? 'Nothing bought last month',
        noteColor: changeColor,
      ),
      _StatTile(
        label: 'Orders',
        value: '${report.orderCount}',
        note: report.ordersPaidPaise > 0
            ? '${PantryUnits.formatPaise(report.ordersPaidPaise)} incl. charges'
            : 'Manual items only',
      ),
      _StatTile(
        label: 'Used',
        value: PantryUnits.formatPaise(report.usedPaise),
        note:
            '${report.countWithStatus(ConsumptionStatus.finished)} finished • '
            '${report.countWithStatus(ConsumptionStatus.inUse)} in use',
      ),
      _StatTile(
        label: 'Wasted',
        value: PantryUnits.formatPaise(report.wastedPaise),
        note: waste == null ? 'Nothing used yet' : '${_percent(waste)} of used value',
        valueColor: report.wastedPaise > 0 ? scheme.error : null,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles) SizedBox(width: width, child: t),
          ],
        );
      },
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.note,
    this.noteColor,
    this.valueColor,
  });

  final String label;
  final String value;
  final String note;
  final Color? noteColor;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: noteColor ?? theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _categoryTitle(String category) {
  if (category.isEmpty) return 'Other';
  return category[0].toUpperCase() + category.substring(1);
}

class _CategoryBreakdown extends StatelessWidget {
  const _CategoryBreakdown({required this.report});

  final MonthlyReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = report.itemSpendPaise;
    final max = report.categories.first.paise;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            for (final c in report.categories)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          categoryIcon(c.category),
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_categoryTitle(c.category))),
                        Text(
                          PantryUnits.formatPaise(c.paise),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            total > 0
                                ? '${(c.paise * 100 / total).round()}%'
                                : '',
                            textAlign: TextAlign.right,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    _CategoryBar(
                      key: ValueKey(c.category),
                      fraction: max > 0 ? c.paise / max : 0,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Animation time for the stats charts; zero when the platform asks for
/// reduced motion.
Duration _chartDuration(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 300);

/// Donut of this month's consumed value: used vs wasted.
///
/// The wasted slice is also drawn thicker, so the two parts differ in shape
/// and not only in colour (the primary colour can be red or orange).
class _UsedWastedChart extends StatelessWidget {
  const _UsedWastedChart({required this.report});

  final MonthlyReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final used = report.usedPaise;
    final wasted = report.wastedPaise;
    final wastePercent = ((report.wasteRate ?? 0) * 100).round();
    final usedText = PantryUnits.formatPaise(used);
    final wastedText = PantryUnits.formatPaise(wasted);

    Widget legend(Color color, String label, String value) => Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Semantics(
              container: true,
              label:
                  'Used $usedText, wasted $wastedText, '
                  '$wastePercent percent wasted',
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 120,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          startDegreeOffset: -90,
                          sectionsSpace: wasted > 0 && used > 0 ? 2 : 0,
                          centerSpaceRadius: 36,
                          pieTouchData: PieTouchData(enabled: false),
                          sections: [
                            PieChartSectionData(
                              value: used.toDouble(),
                              color: scheme.primary,
                              radius: 18,
                              showTitle: false,
                            ),
                            PieChartSectionData(
                              value: wasted.toDouble(),
                              color: scheme.error,
                              radius: 24,
                              showTitle: false,
                            ),
                          ],
                        ),
                        duration: _chartDuration(context),
                        curve: Curves.easeOutCubic,
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$wastePercent%',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'wasted',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  legend(scheme.primary, 'Used', usedText),
                  const SizedBox(height: 10),
                  legend(scheme.error, 'Wasted', wastedText),
                  const SizedBox(height: 10),
                  Text(
                    'Value taken out of stock this month.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal bar for one category. It grows from zero when first shown and
/// moves to the new length when the month changes.
class _CategoryBar extends StatelessWidget {
  const _CategoryBar({super.key, required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
      duration: _chartDuration(context),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Container(
        height: 8,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value,
          child: Container(
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusFilter extends StatelessWidget {
  const _StatusFilter({
    required this.report,
    required this.selected,
    required this.onSelected,
  });

  final MonthlyReport report;
  final _ItemFilter selected;
  final ValueChanged<_ItemFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    String label(_ItemFilter f) => switch (f) {
          _ItemFilter.all => 'All ${report.items.length}',
          _ItemFilter.wasted =>
            'Wasted ${report.countWithStatus(ConsumptionStatus.wasted)}',
          _ItemFilter.inUse =>
            'In use ${report.countWithStatus(ConsumptionStatus.inUse)}',
          _ItemFilter.finished =>
            'Finished ${report.countWithStatus(ConsumptionStatus.finished)}',
          _ItemFilter.unused =>
            'Not used ${report.countWithStatus(ConsumptionStatus.unused)}',
        };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in _ItemFilter.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(label(f)),
                selected: selected == f,
                onSelected: (_) => onSelected(f),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.item});

  final ItemMonthStats item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (statusText, statusColor, statusBg) = switch (item.status) {
      ConsumptionStatus.wasted => (
          'Wasted',
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
      ConsumptionStatus.finished => (
          'Finished',
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
      ConsumptionStatus.inUse => (
          'In use',
          scheme.onSecondaryContainer,
          scheme.secondaryContainer,
        ),
      ConsumptionStatus.unused => (
          'Not used',
          scheme.onSurfaceVariant,
          scheme.surfaceContainerHighest,
        ),
    };

    String qty(double v) => PantryUnits.formatQuantity(v, item.unit);
    String withValue(double q, int paise) =>
        paise > 0 ? '${qty(q)} (${PantryUnits.formatPaise(paise)})' : qty(q);

    final share = item.usedShare;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    statusText,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                _Fact(
                  'Bought',
                  item.boughtPaise > 0 || item.boughtQty > 0
                      ? withValue(item.boughtQty, item.boughtPaise)
                      : '—',
                ),
                _Fact('Used', withValue(item.usedQty, item.usedPaise)),
                if (item.wastedQty > 1e-6 || item.wastedPaise > 0)
                  _Fact(
                    'Wasted',
                    withValue(item.wastedQty, item.wastedPaise),
                    color: scheme.error,
                  ),
                _Fact('Left now', qty(item.remainingNow)),
              ],
            ),
            if (share != null && item.wastedQty > 1e-6) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 5,
                  color: scheme.primary,
                  backgroundColor: scheme.error.withValues(alpha: 0.6),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}
