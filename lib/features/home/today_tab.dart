import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../../domain/monthly_stats.dart';
import '../../domain/reorder_exporter.dart';
import '../../domain/units.dart';
import '../inventory/stock_sheets.dart' show pickInvoicePdf;
import '../inventory/item_detail_screen.dart';
import '../providers.dart';
import '../reorder/reorder_list_state.dart';
import '../staggered_entry.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';
import 'common.dart';

/// What needs attention today: items to use first, what is running out and
/// this month's spend.
class TodayTab extends ConsumerWidget {
  const TodayTab({
    super.key,
    required this.onOpenShop,
    required this.onOpenPantry,
  });

  final VoidCallback onOpenShop;
  final VoidCallback onOpenPantry;

  static String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final inventoryAsync = ref.watch(inventoryProvider);
    final now = DateTime.now();
    final theme = Theme.of(context);

    final useFirst =
        (inventoryAsync.value ?? const <ProductWithBatches>[])
            .where((i) => needsUsingSoon(i, now))
            .toList()
          ..sort((a, b) => a.earliestExpiry!.compareTo(b.earliestExpiry!));
    final inStock = (inventoryAsync.value ?? const [])
        .where((i) => i.hasActive)
        .length;

    final edits = ref.watch(reorderEditsProvider);
    final runningOut = <String>[
      for (final i in ref.watch(reorderProvider).value ?? const [])
        if (!edits.removedIds.contains(i.product.id)) i.product.name,
      for (final c in edits.custom) c.name,
    ];

    final summary = !inventoryAsync.hasValue
        ? ''
        : useFirst.isEmpty
        ? 'Nothing needs using up today.'
        : '${useFirst.length} '
              '${useFirst.length == 1 ? 'item needs' : 'items need'} '
              'using soon.';

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _greeting(now),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              summary,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => pickInvoicePdf(context),
        icon: const Icon(Icons.upload_file),
        label: const Text('Import invoice'),
      ),
      body: inventoryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading inventory: $e')),
        // Sections and cards come into view one after the other, the first
        // time the tab is shown.
        data: (_) => EntryGate(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
            children: [
              for (final (i, child) in <Widget>[
                SectionLabel('Use first'),
                if (useFirst.isEmpty)
                  _AllGoodCard(inStock: inStock, onOpenPantry: onOpenPantry)
                else
                  for (final item in useFirst)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _UseFirstCard(item: item),
                    ),
                if (runningOut.isNotEmpty) ...[
                  SectionLabel('Running out (${runningOut.length})'),
                  _RunningOutCard(names: runningOut, onOpenShop: onOpenShop),
                ],
                SectionLabel('This month'),
                _MonthCard(month: MonthlyStats.monthStart(today)),
              ].indexed)
                StaggeredEntry(index: i, child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _UseFirstCard extends ConsumerWidget {
  const _UseFirstCard({required this.item});

  final ProductWithBatches item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final color = expiryColor(context, item.status());
    final heroTag = itemHeroTag(HeroSource.today, item.product.id);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                ItemDetailScreen(productId: item.product.id, heroTag: heroTag),
          ),
        ),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          ItemIcon(
                            category: item.product.category,
                            color: color,
                            size: 28,
                            heroTag: heroTag,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.product.name,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: expiryLabel(item.daysLeft()),
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: ' · ${item.formattedRemaining()} left',
                            ),
                          ],
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                closeItem(context, ref, item, 'used'),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Used'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () => useHalf(context, ref, item),
                            child: const Text('Half'),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () =>
                                closeItem(context, ref, item, 'wasted'),
                            icon: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.error,
                            ),
                            tooltip: 'Wasted',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllGoodCard extends StatelessWidget {
  const _AllGoodCard({required this.inStock, required this.onOpenPantry});

  final int inStock;
  final VoidCallback onOpenPantry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.withValues(alpha: 0.14),
          child: Icon(Icons.check_rounded, color: Colors.green.shade600),
        ),
        title: const Text('All caught up'),
        subtitle: Text(
          inStock == 0
              ? 'Import a Blinkit, Instamart or Zepto invoice to fill your pantry.'
              : '$inStock ${inStock == 1 ? 'item' : 'items'} in your pantry, '
                    'none expiring soon.',
        ),
        trailing: inStock == 0
            ? null
            : Icon(Icons.chevron_right, color: theme.colorScheme.outline),
        onTap: inStock == 0 ? null : onOpenPantry,
      ),
    );
  }
}

class _RunningOutCard extends StatelessWidget {
  const _RunningOutCard({required this.names, required this.onOpenShop});

  final List<String> names;
  final VoidCallback onOpenShop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = names.take(4).map(ReorderExporter.cleanName).join(', ');
    final more = names.length > 4 ? ' +${names.length - 4} more' : '';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                Icons.shopping_bag_outlined,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$shown$more',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(onPressed: onOpenShop, child: const Text('Shop →')),
          ],
        ),
      ),
    );
  }
}

class _MonthCard extends ConsumerWidget {
  const _MonthCard({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final report = ref.watch(monthlyReportProvider(month)).value;

    const onHero = Colors.white;
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: onHero.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(color: onHero),
          ),
        ],
      ),
    );

    final waste = report?.wasteRate;
    final radius = BorderRadius.circular(22);
    // The card expands into the Stats screen (container transform), and the
    // screen shrinks back into the card on close.
    return OpenContainer(
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      tappable: false,
      closedShape: RoundedRectangleBorder(borderRadius: radius),
      closedColor: Colors.transparent,
      closedShadows: [
        BoxShadow(
          color: theme.colorScheme.primary.withValues(alpha: 0.25),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
      openShadows: const [],
      openColor: theme.scaffoldBackgroundColor,
      openBuilder: (_, _) => const StatsScreen(),
      closedBuilder: (context, openStats) => Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              theme.colorScheme.primary,
              Color.lerp(
                theme.colorScheme.primary,
                Colors.teal.shade900,
                0.55,
              )!,
            ],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: openStats,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
              child: Row(
                children: [
                  stat(
                    'Spent',
                    report == null
                        ? '–'
                        : PantryUnits.formatPaise(report.itemSpendPaise),
                  ),
                  stat(
                    'Used',
                    report == null
                        ? '–'
                        : PantryUnits.formatPaise(report.usedPaise),
                  ),
                  stat(
                    'Wasted',
                    waste == null ? '–' : '${(waste * 100).round()}%',
                  ),
                  const Icon(Icons.chevron_right, color: onHero),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
