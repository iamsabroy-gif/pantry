// Sheets and pickers shared by the Today and Pantry tabs: import an
// invoice PDF, add an item by hand, use part of an item.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/pantry_repository.dart';
import '../../domain/catalog.dart';
import '../../domain/categories.dart';
import '../../domain/name_normalizer.dart';
import '../../domain/units.dart';
import '../import/review_screen.dart';
import '../providers.dart';
import '../undo_snackbar.dart';

class _ManualAddSheet extends ConsumerStatefulWidget {
  const _ManualAddSheet({required this.onAdd});

  final Future<void> Function(OrderDraftItem item) onAdd;

  @override
  ConsumerState<_ManualAddSheet> createState() => _ManualAddSheetState();
}

class _ManualAddSheetState extends ConsumerState<_ManualAddSheet> {
  final _nameCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController(text: '1');
  final _daysCtrl = TextEditingController(text: '7');
  String _unit = 'pc';
  String _category = 'other';
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _qtyCtrl.dispose();
    _daysCtrl.dispose();
    super.dispose();
  }

  void _applyCatalogDefaults(String rawName) {
    final catalog = ref.read(catalogProvider).asData?.value;
    if (catalog == null) return;
    final norm = NameNormalizer.normalize(rawName);
    final match = catalog.lookup(norm.matchKey);
    if (match != CatalogMatch.fallback) {
      setState(() {
        _category = match.category;
        _daysCtrl.text = match.shelfLifeDays.toString();
        _qtyCtrl.text = PantryUnits.formatNumber(
          norm.extractedQty ?? match.defaultQty,
        );
        _unit = norm.extractedUnit ?? match.defaultUnit;
      });
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);

    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 1;
    final days = int.tryParse(_daysCtrl.text.trim()) ?? 7;

    await widget.onAdd(
      OrderDraftItem(
        name: name,
        category: _category,
        shelfLifeDays: days > 0 ? days : 7,
        storage: 'counter',
        isStaple: false,
        packSize: qty > 0 ? qty : 1,
        unit: _unit,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add item manually',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            onChanged: _applyCatalogDefaults,
            decoration: const InputDecoration(labelText: 'Item name'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Qty'),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _unit,
                items: PantryUnits.all
                    .map(
                      (u) => DropdownMenuItem(
                        value: u,
                        child: Text(PantryUnits.display(u)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _unit = v);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Shelf life (days)',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: kCategories
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                final days = int.tryParse(_daysCtrl.text.trim()) ?? 7;
                _daysCtrl.text = shelfLifeForCategoryChange(
                  _category,
                  v,
                  days,
                ).toString();
                _category = v;
              });
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: const Text('Add to Pantry'),
          ),
        ],
      ),
    );
  }
}

/// Lets the user pick a Blinkit, Instamart or Zepto invoice PDF and opens the
/// review screen.
Future<void> pickInvoicePdf(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  if (files.isEmpty) return;

  final file = files.first;
  final bytes = file.path != null
      ? await File(file.path!).readAsBytes()
      : await file.xFile.readAsBytes();
  if (!context.mounted) return;
  if (bytes.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't read the selected file.")),
    );
    return;
  }

  navigator.push(
    MaterialPageRoute(builder: (_) => ReviewScreen(pdfBytes: bytes)),
  );
}

/// Sheet for adding an item by hand.
Future<void> openManualAddSheet(BuildContext context, WidgetRef ref) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ManualAddSheet(
      onAdd: (item) async {
        await ref.read(repositoryProvider).addManualItem(item: item);
        await ref.read(reminderServiceProvider).rescheduleAll();
      },
    ),
  );
}

/// Sheet for using part (or all) of [item], with Undo.
Future<void> showUseSomeSheet(
  BuildContext context,
  WidgetRef ref,
  ProductWithBatches item,
) async {
  final total = item.totalRemainingInDefaultUnit();
  final unit = item.product.defaultUnit;
  final customController = TextEditingController();
  var selectedUnit = unit;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        Future<void> applyConsume(double amount, String u) async {
          final actions = StockActions(context, ref);
          final usedAll =
              (PantryUnits.convert(amount, u, unit) ?? 0) >= total - 1e-6;
          if (sheetCtx.mounted) Navigator.pop(sheetCtx);
          await actions.run(
            (repo) => repo.consumeProductFifo(item.product.id, amount, u),
            message: usedAll
                ? '${item.product.name} marked as used up.'
                : 'Used ${PantryUnits.formatQuantity(amount, u)} of ${item.product.name}.',
          );
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            24 + MediaQuery.of(sheetCtx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Use ${item.product.name}',
                style: Theme.of(sheetCtx).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                'Available: ${item.formattedRemaining()}',
                style: Theme.of(sheetCtx).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (total > 0) ...[
                Text(
                  'Quick amount',
                  style: Theme.of(sheetCtx).textTheme.labelMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ActionChip(
                      label: Text(
                        '¼ (${PantryUnits.formatQuantity(total * 0.25, unit)})',
                      ),
                      onPressed: () => applyConsume(total * 0.25, unit),
                    ),
                    ActionChip(
                      label: Text(
                        '½ (${PantryUnits.formatQuantity(total * 0.5, unit)})',
                      ),
                      onPressed: () => applyConsume(total * 0.5, unit),
                    ),
                    ActionChip(
                      label: const Text('All'),
                      onPressed: () => applyConsume(total, unit),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Custom amount',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DropdownButton<String>(
                    value: selectedUnit,
                    items: PantryUnits.all
                        .where((u) => PantryUnits.canConvert(u, unit))
                        .map(
                          (u) => DropdownMenuItem(
                            value: u,
                            child: Text(PantryUnits.display(u)),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setSheetState(() => selectedUnit = val);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final amount = double.tryParse(
                        customController.text.trim(),
                      );
                      if (amount != null && amount > 0) {
                        applyConsume(amount, selectedUnit);
                      }
                    },
                    child: const Text('Use'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
  customController.dispose();
}
