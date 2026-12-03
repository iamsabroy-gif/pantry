import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../domain/invoice_parser.dart';
import '../../domain/units.dart';
import '../../services/import_service.dart';
import '../orders/orders_screen.dart';
import '../providers.dart';

const List<String> kCategories = [
  'dairy',
  'vegetable',
  'fruit',
  'egg',
  'staple',
  'bakery',
  'other',
];

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({
    super.key,
    this.pdfBytes,
    this.extractedText,
  }) : assert(pdfBytes != null || extractedText != null);

  final Uint8List? pdfBytes;
  final String? extractedText;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  ImportDraft? _draft;
  bool _loading = true;
  String? _error;
  bool _saving = false;
  DateTime _orderedAt = DateTime.now();
  final List<_ItemControllers> _controllers = [];

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  Future<void> _loadDraft() async {
    try {
      final importer = await ref.read(invoiceImporterProvider.future);
      final draft = widget.pdfBytes != null
          ? await importer.prepareFromPdfBytes(widget.pdfBytes!)
          : await importer.prepareFromExtractedText(widget.extractedText!);
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _orderedAt = draft.orderedAt;
        _loading = false;
        _syncControllers(draft.items);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _syncControllers(List<EditableDraftItem> items) {
    for (final c in _controllers) {
      c.dispose();
    }
    _controllers.clear();
    for (final item in items) {
      _controllers.add(
        _ItemControllers(
          name: TextEditingController(text: item.name),
          packSize: TextEditingController(
            text: PantryUnits.formatNumber(item.packSize),
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addEmptyItem() {
    final draft = _draft;
    if (draft == null) return;
    final newItem = EditableDraftItem(
      name: '',
      category: 'other',
      shelfLifeDays: 7,
      storage: 'counter',
      isStaple: false,
      packs: 1,
      packSize: 1,
      unit: 'pack',
    );
    setState(() {
      draft.items.add(newItem);
      _controllers.add(
        _ItemControllers(
          name: TextEditingController(),
          packSize: TextEditingController(text: '1'),
        ),
      );
    });
  }

  void _removeItem(int index) {
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      draft.items.removeAt(index);
      _controllers[index].dispose();
      _controllers.removeAt(index);
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _orderedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null && mounted) {
      setState(() => _orderedAt = picked);
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null || _saving) return;

    final validItems = <EditableDraftItem>[];
    for (var i = 0; i < draft.items.length; i++) {
      final name = _controllers[i].name.text.trim();
      if (name.isEmpty) continue;
      final size = double.tryParse(_controllers[i].packSize.text.trim()) ??
          draft.items[i].packSize;
      final item = draft.items[i]
        ..name = name
        ..packSize = size > 0 ? size : 1;
      validItems.add(item);
    }

    if (validItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one item before saving.')),
      );
      return;
    }

    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final repo = ref.read(repositoryProvider);
      await repo.saveImportedOrder(
        source: draft.source,
        externalOrderId: draft.externalOrderId,
        invoiceNumbers: draft.invoiceNumbers,
        itemUnits: draft.itemUnits,
        totalAmountPaise: draft.totalAmountPaise,
        orderedAt: _orderedAt,
        appendToOrderId: draft.appendToOrderId,
        items: validItems.map((e) => e.toOrderDraftItem()).toList(),
      );
      await ref.read(reminderServiceProvider).rescheduleAll();

      if (!mounted) return;
      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Saved ${validItems.length} items to Pantry.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Failed to save: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final duplicate = draft?.duplicateOrder;
    final showDuplicateGate = duplicate != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Invoice'),
        actions: [
          if (!_loading && draft != null && !showDuplicateGate)
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Error preparing import: $_error'),
                  ),
                )
              : draft == null
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        if (showDuplicateGate)
                          MaterialBanner(
                            backgroundColor:
                                Theme.of(context).colorScheme.tertiaryContainer,
                            leading: const Icon(Icons.info_outline),
                            content: Text(
                              'Already imported on ${DateFormat.yMMMd().format(duplicate.orderedAt)}',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          OrderDetailScreen(order: duplicate),
                                    ),
                                  );
                                },
                                child: const Text('Open order'),
                              ),
                            ],
                          ),
                        _OrderHeader(
                          store: draft.parseErrorMessage == null
                              ? InvoiceStore.fromSource(draft.source)
                              : null,
                          externalOrderId: draft.externalOrderId,
                          orderedAt: _orderedAt,
                          itemUnits: draft.itemUnits,
                          totalAmountPaise: draft.totalAmountPaise,
                          onTapDate: _pickDate,
                        ),
                        if (draft.parseErrorMessage != null)
                          Container(
                            width: double.infinity,
                            color: Theme.of(context)
                                .colorScheme
                                .errorContainer
                                .withValues(alpha: 0.6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Text(draft.parseErrorMessage!),
                          ),
                        if (draft.hasMixedOrderIds)
                          Container(
                            width: double.infinity,
                            color: Theme.of(context)
                                .colorScheme
                                .tertiaryContainer,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: const Text(
                              'PDF contained multiple orders; only the first order is shown.',
                            ),
                          ),
                        for (final warning in draft.selfCheckWarnings)
                          Container(
                            width: double.infinity,
                            color: Theme.of(context)
                                .colorScheme
                                .secondaryContainer,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(child: Text(warning)),
                                TextButton.icon(
                                  onPressed: _addEmptyItem,
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add item'),
                                ),
                              ],
                            ),
                          ),
                        if (!showDuplicateGate)
                          Expanded(
                            child: draft.items.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('No items parsed yet.'),
                                        const SizedBox(height: 12),
                                        FilledButton.icon(
                                          onPressed: _addEmptyItem,
                                          icon: const Icon(Icons.add),
                                          label:
                                              const Text('Add items manually'),
                                        ),
                                      ],
                                    ),
                                  )
                                : ListView.separated(
                                    padding: const EdgeInsets.all(12),
                                    itemCount: draft.items.length + 1,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 8),
                                    itemBuilder: (context, index) {
                                      if (index == draft.items.length) {
                                        return OutlinedButton.icon(
                                          onPressed: _addEmptyItem,
                                          icon: const Icon(Icons.add),
                                          label: const Text('Add item'),
                                        );
                                      }
                                      final item = draft.items[index];
                                      final ctrl = _controllers[index];
                                      return _DraftItemCard(
                                        item: item,
                                        nameController: ctrl.name,
                                        packSizeController: ctrl.packSize,
                                        onChanged: () => setState(() {}),
                                        onPackSizeChanged: () {
                                          item.rememberPackSize = true;
                                          setState(() {});
                                        },
                                        onDelete: () => _removeItem(index),
                                      );
                                    },
                                  ),
                          ),
                      ],
                    ),
    );
  }
}

class _ItemControllers {
  _ItemControllers({required this.name, required this.packSize});
  final TextEditingController name;
  final TextEditingController packSize;

  void dispose() {
    name.dispose();
    packSize.dispose();
  }
}

class _OrderHeader extends StatelessWidget {
  const _OrderHeader({
    required this.store,
    required this.externalOrderId,
    required this.orderedAt,
    required this.itemUnits,
    required this.totalAmountPaise,
    required this.onTapDate,
  });

  final InvoiceStore? store;
  final String? externalOrderId;
  final DateTime orderedAt;
  final int? itemUnits;
  final int? totalAmountPaise;
  final VoidCallback onTapDate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (store != null)
            Chip(
              avatar: const Icon(Icons.storefront_outlined, size: 16),
              label: Text(store!.label),
            ),
          if (externalOrderId != null)
            Chip(label: Text('Order #$externalOrderId')),
          ActionChip(
            avatar: const Icon(Icons.calendar_today, size: 16),
            label: Text(DateFormat.yMMMd().format(orderedAt)),
            onPressed: onTapDate,
          ),
          if (itemUnits != null) Chip(label: Text('$itemUnits units')),
          if (totalAmountPaise != null)
            Text(
              PantryUnits.formatPaise(totalAmountPaise!),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
  }
}

class _DraftItemCard extends StatelessWidget {
  const _DraftItemCard({
    required this.item,
    required this.nameController,
    required this.packSizeController,
    required this.onChanged,
    required this.onPackSizeChanged,
    required this.onDelete,
  });

  final EditableDraftItem item;
  final TextEditingController nameController;
  final TextEditingController packSizeController;
  final VoidCallback onChanged;
  final VoidCallback onPackSizeChanged;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Item name',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Remove item',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${item.packs} × ',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                SizedBox(
                  width: 72,
                  child: TextField(
                    controller: packSizeController,
                    onChanged: (_) => onPackSizeChanged(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Pack',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<String>(
                  value: PantryUnits.all.contains(item.unit) ? item.unit : 'pack',
                  items: PantryUnits.all
                      .map(
                        (u) => DropdownMenuItem(
                          value: u,
                          child: Text(PantryUnits.display(u)),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      item.unit = val;
                      onPackSizeChanged();
                    }
                  },
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  initialValue: item.category,
                  onSelected: (cat) {
                    item.category = cat;
                    onChanged();
                  },
                  itemBuilder: (context) => kCategories
                      .map(
                        (c) => PopupMenuItem(value: c, child: Text(c)),
                      )
                      .toList(),
                  child: Chip(
                    label: Text(item.category),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                if (item.pricePaise != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    PantryUnits.formatPaise(item.pricePaise!),
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
            if (item.rememberPackSize)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Remember for ${item.name}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
