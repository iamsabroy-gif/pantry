// Feature: new layout (Today · Pantry · Shop).
//
// Turned on/off in Settings ("New layout"); off keeps the classic 5 tabs.
// To remove the feature entirely, delete lib/features/new_layout/ and the
// lines tagged `feature: new-layout` (search the repo for that tag).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../../domain/status_rules.dart';
import '../providers.dart';
import '../undo_snackbar.dart';

/// Whether the new layout is switched on (Settings).
final newLayoutEnabledProvider = Provider<bool>((ref) {
  return ref.watch(settingsProvider).value?.newLayout ?? false;
});

Color expiryColor(BuildContext context, ExpiryStatus? status) {
  switch (status) {
    case ExpiryStatus.expired:
      return Colors.red.shade600;
    case ExpiryStatus.useSoon:
      return Colors.orange.shade700;
    case ExpiryStatus.fresh:
      return Colors.green.shade600;
    case null:
      return Theme.of(context).colorScheme.outline;
  }
}

String expiryLabel(int? days) {
  if (days == null) return 'No active stock';
  if (days < 0) return 'Expired ${-days}d ago';
  if (days == 0) return 'Expires today';
  if (days == 1) return '1 day left';
  return '$days days left';
}

bool needsUsingSoon(ProductWithBatches item, DateTime now) {
  if (!item.hasActive) return false;
  final s = item.status(now: now);
  return s == ExpiryStatus.expired || s == ExpiryStatus.useSoon;
}

/// Marks all of [item] used up or wasted, with Undo.
Future<void> closeItem(
  BuildContext context,
  WidgetRef ref,
  ProductWithBatches item,
  String state,
) {
  return StockActions(context, ref).run(
    (repo) => repo.closeAllActiveBatches(item.product.id, state),
    message: state == 'wasted'
        ? '${item.product.name} marked as wasted.'
        : '${item.product.name} marked as used up.',
  );
}

/// Uses half of what is left of [item], with Undo.
Future<void> useHalf(
  BuildContext context,
  WidgetRef ref,
  ProductWithBatches item,
) {
  final half = item.totalRemainingInDefaultUnit() / 2;
  return StockActions(context, ref).run(
    (repo) => repo.consumeProductFifo(
      item.product.id,
      half,
      item.product.defaultUnit,
    ),
    message: 'Used half of ${item.product.name}.',
  );
}

/// Small uppercase section heading.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                letterSpacing: 0.8,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
