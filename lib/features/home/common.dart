// Shared helpers for the home tabs (Today · Pantry · Shop).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../../domain/status_rules.dart';
import '../undo_snackbar.dart';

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

/// Icon for a product category (falls back to a generic basket).
IconData categoryIcon(String category) {
  const icons = <String, IconData>{
    'dairy': Icons.local_drink_outlined,
    'milk': Icons.local_drink_outlined,
    'veg': Icons.eco_outlined,
    'fruit': Icons.apple,
    'egg': Icons.egg_outlined,
    'bak': Icons.bakery_dining_outlined,
    'bread': Icons.bakery_dining_outlined,
    'staple': Icons.grain,
    'grain': Icons.grain,
    'meat': Icons.set_meal_outlined,
    'fish': Icons.set_meal_outlined,
    'snack': Icons.cookie_outlined,
    'drink': Icons.coffee_outlined,
    'beverage': Icons.coffee_outlined,
  };
  final c = category.toLowerCase();
  for (final e in icons.entries) {
    if (c.contains(e.key)) return e.value;
  }
  return Icons.shopping_basket_outlined;
}

/// Lists that open [ItemDetailScreen] with a shared-element (Hero) icon.
///
/// The Today and Pantry tabs live in one route (an IndexedStack), so the same
/// product can be on screen twice. Each list uses its own prefix so that no two
/// heroes in a route share a tag.
enum HeroSource { today, pantry, finished }

/// Hero tag for the icon of product [productId] in list [source].
String itemHeroTag(HeroSource source, String productId) =>
    '${source.name}-$productId';

/// Rounded category icon for a product, tinted with [color].
///
/// With a [heroTag], the icon flies between a list and the item detail screen.
/// The tile is drawn at a 40 px reference size and scaled, so it resizes
/// smoothly during the flight. When the platform asks for reduced motion
/// (`MediaQuery.disableAnimations`), no Hero is used.
class ItemIcon extends StatelessWidget {
  const ItemIcon({
    super.key,
    required this.category,
    required this.color,
    this.size = 40,
    this.heroTag,
  });

  final String category;
  final Color color;
  final double size;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final tile = SizedBox.square(
      dimension: size,
      child: FittedBox(
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(categoryIcon(category), color: color, size: 22),
        ),
      ),
    );
    final tag = heroTag;
    if (tag == null || MediaQuery.disableAnimationsOf(context)) return tile;
    return Hero(tag: tag, child: tile);
  }
}
