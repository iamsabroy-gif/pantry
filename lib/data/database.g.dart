// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $OrdersTable extends Orders with TableInfo<$OrdersTable, Order> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OrdersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _externalOrderIdMeta = const VerificationMeta(
    'externalOrderId',
  );
  @override
  late final GeneratedColumn<String> externalOrderId = GeneratedColumn<String>(
    'external_order_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _invoiceNumbersMeta = const VerificationMeta(
    'invoiceNumbers',
  );
  @override
  late final GeneratedColumn<String> invoiceNumbers = GeneratedColumn<String>(
    'invoice_numbers',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _itemUnitsMeta = const VerificationMeta(
    'itemUnits',
  );
  @override
  late final GeneratedColumn<int> itemUnits = GeneratedColumn<int>(
    'item_units',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _totalAmountPaiseMeta = const VerificationMeta(
    'totalAmountPaise',
  );
  @override
  late final GeneratedColumn<int> totalAmountPaise = GeneratedColumn<int>(
    'total_amount_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _orderedAtMeta = const VerificationMeta(
    'orderedAt',
  );
  @override
  late final GeneratedColumn<DateTime> orderedAt = GeneratedColumn<DateTime>(
    'ordered_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    source,
    externalOrderId,
    invoiceNumbers,
    itemUnits,
    totalAmountPaise,
    orderedAt,
    importedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'orders';
  @override
  VerificationContext validateIntegrity(
    Insertable<Order> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('external_order_id')) {
      context.handle(
        _externalOrderIdMeta,
        externalOrderId.isAcceptableOrUnknown(
          data['external_order_id']!,
          _externalOrderIdMeta,
        ),
      );
    }
    if (data.containsKey('invoice_numbers')) {
      context.handle(
        _invoiceNumbersMeta,
        invoiceNumbers.isAcceptableOrUnknown(
          data['invoice_numbers']!,
          _invoiceNumbersMeta,
        ),
      );
    }
    if (data.containsKey('item_units')) {
      context.handle(
        _itemUnitsMeta,
        itemUnits.isAcceptableOrUnknown(data['item_units']!, _itemUnitsMeta),
      );
    }
    if (data.containsKey('total_amount_paise')) {
      context.handle(
        _totalAmountPaiseMeta,
        totalAmountPaise.isAcceptableOrUnknown(
          data['total_amount_paise']!,
          _totalAmountPaiseMeta,
        ),
      );
    }
    if (data.containsKey('ordered_at')) {
      context.handle(
        _orderedAtMeta,
        orderedAt.isAcceptableOrUnknown(data['ordered_at']!, _orderedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_orderedAtMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Order map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Order(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      externalOrderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_order_id'],
      ),
      invoiceNumbers: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invoice_numbers'],
      )!,
      itemUnits: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}item_units'],
      ),
      totalAmountPaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_amount_paise'],
      ),
      orderedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ordered_at'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
    );
  }

  @override
  $OrdersTable createAlias(String alias) {
    return $OrdersTable(attachedDatabase, alias);
  }
}

class Order extends DataClass implements Insertable<Order> {
  final String id;
  final String source;
  final String? externalOrderId;
  final String invoiceNumbers;
  final int? itemUnits;
  final int? totalAmountPaise;
  final DateTime orderedAt;
  final DateTime importedAt;
  const Order({
    required this.id,
    required this.source,
    this.externalOrderId,
    required this.invoiceNumbers,
    this.itemUnits,
    this.totalAmountPaise,
    required this.orderedAt,
    required this.importedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || externalOrderId != null) {
      map['external_order_id'] = Variable<String>(externalOrderId);
    }
    map['invoice_numbers'] = Variable<String>(invoiceNumbers);
    if (!nullToAbsent || itemUnits != null) {
      map['item_units'] = Variable<int>(itemUnits);
    }
    if (!nullToAbsent || totalAmountPaise != null) {
      map['total_amount_paise'] = Variable<int>(totalAmountPaise);
    }
    map['ordered_at'] = Variable<DateTime>(orderedAt);
    map['imported_at'] = Variable<DateTime>(importedAt);
    return map;
  }

  OrdersCompanion toCompanion(bool nullToAbsent) {
    return OrdersCompanion(
      id: Value(id),
      source: Value(source),
      externalOrderId: externalOrderId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalOrderId),
      invoiceNumbers: Value(invoiceNumbers),
      itemUnits: itemUnits == null && nullToAbsent
          ? const Value.absent()
          : Value(itemUnits),
      totalAmountPaise: totalAmountPaise == null && nullToAbsent
          ? const Value.absent()
          : Value(totalAmountPaise),
      orderedAt: Value(orderedAt),
      importedAt: Value(importedAt),
    );
  }

  factory Order.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Order(
      id: serializer.fromJson<String>(json['id']),
      source: serializer.fromJson<String>(json['source']),
      externalOrderId: serializer.fromJson<String?>(json['externalOrderId']),
      invoiceNumbers: serializer.fromJson<String>(json['invoiceNumbers']),
      itemUnits: serializer.fromJson<int?>(json['itemUnits']),
      totalAmountPaise: serializer.fromJson<int?>(json['totalAmountPaise']),
      orderedAt: serializer.fromJson<DateTime>(json['orderedAt']),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'source': serializer.toJson<String>(source),
      'externalOrderId': serializer.toJson<String?>(externalOrderId),
      'invoiceNumbers': serializer.toJson<String>(invoiceNumbers),
      'itemUnits': serializer.toJson<int?>(itemUnits),
      'totalAmountPaise': serializer.toJson<int?>(totalAmountPaise),
      'orderedAt': serializer.toJson<DateTime>(orderedAt),
      'importedAt': serializer.toJson<DateTime>(importedAt),
    };
  }

  Order copyWith({
    String? id,
    String? source,
    Value<String?> externalOrderId = const Value.absent(),
    String? invoiceNumbers,
    Value<int?> itemUnits = const Value.absent(),
    Value<int?> totalAmountPaise = const Value.absent(),
    DateTime? orderedAt,
    DateTime? importedAt,
  }) => Order(
    id: id ?? this.id,
    source: source ?? this.source,
    externalOrderId: externalOrderId.present
        ? externalOrderId.value
        : this.externalOrderId,
    invoiceNumbers: invoiceNumbers ?? this.invoiceNumbers,
    itemUnits: itemUnits.present ? itemUnits.value : this.itemUnits,
    totalAmountPaise: totalAmountPaise.present
        ? totalAmountPaise.value
        : this.totalAmountPaise,
    orderedAt: orderedAt ?? this.orderedAt,
    importedAt: importedAt ?? this.importedAt,
  );
  Order copyWithCompanion(OrdersCompanion data) {
    return Order(
      id: data.id.present ? data.id.value : this.id,
      source: data.source.present ? data.source.value : this.source,
      externalOrderId: data.externalOrderId.present
          ? data.externalOrderId.value
          : this.externalOrderId,
      invoiceNumbers: data.invoiceNumbers.present
          ? data.invoiceNumbers.value
          : this.invoiceNumbers,
      itemUnits: data.itemUnits.present ? data.itemUnits.value : this.itemUnits,
      totalAmountPaise: data.totalAmountPaise.present
          ? data.totalAmountPaise.value
          : this.totalAmountPaise,
      orderedAt: data.orderedAt.present ? data.orderedAt.value : this.orderedAt,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Order(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('externalOrderId: $externalOrderId, ')
          ..write('invoiceNumbers: $invoiceNumbers, ')
          ..write('itemUnits: $itemUnits, ')
          ..write('totalAmountPaise: $totalAmountPaise, ')
          ..write('orderedAt: $orderedAt, ')
          ..write('importedAt: $importedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    source,
    externalOrderId,
    invoiceNumbers,
    itemUnits,
    totalAmountPaise,
    orderedAt,
    importedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Order &&
          other.id == this.id &&
          other.source == this.source &&
          other.externalOrderId == this.externalOrderId &&
          other.invoiceNumbers == this.invoiceNumbers &&
          other.itemUnits == this.itemUnits &&
          other.totalAmountPaise == this.totalAmountPaise &&
          other.orderedAt == this.orderedAt &&
          other.importedAt == this.importedAt);
}

class OrdersCompanion extends UpdateCompanion<Order> {
  final Value<String> id;
  final Value<String> source;
  final Value<String?> externalOrderId;
  final Value<String> invoiceNumbers;
  final Value<int?> itemUnits;
  final Value<int?> totalAmountPaise;
  final Value<DateTime> orderedAt;
  final Value<DateTime> importedAt;
  final Value<int> rowid;
  const OrdersCompanion({
    this.id = const Value.absent(),
    this.source = const Value.absent(),
    this.externalOrderId = const Value.absent(),
    this.invoiceNumbers = const Value.absent(),
    this.itemUnits = const Value.absent(),
    this.totalAmountPaise = const Value.absent(),
    this.orderedAt = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OrdersCompanion.insert({
    required String id,
    required String source,
    this.externalOrderId = const Value.absent(),
    this.invoiceNumbers = const Value.absent(),
    this.itemUnits = const Value.absent(),
    this.totalAmountPaise = const Value.absent(),
    required DateTime orderedAt,
    required DateTime importedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       source = Value(source),
       orderedAt = Value(orderedAt),
       importedAt = Value(importedAt);
  static Insertable<Order> custom({
    Expression<String>? id,
    Expression<String>? source,
    Expression<String>? externalOrderId,
    Expression<String>? invoiceNumbers,
    Expression<int>? itemUnits,
    Expression<int>? totalAmountPaise,
    Expression<DateTime>? orderedAt,
    Expression<DateTime>? importedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (source != null) 'source': source,
      if (externalOrderId != null) 'external_order_id': externalOrderId,
      if (invoiceNumbers != null) 'invoice_numbers': invoiceNumbers,
      if (itemUnits != null) 'item_units': itemUnits,
      if (totalAmountPaise != null) 'total_amount_paise': totalAmountPaise,
      if (orderedAt != null) 'ordered_at': orderedAt,
      if (importedAt != null) 'imported_at': importedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OrdersCompanion copyWith({
    Value<String>? id,
    Value<String>? source,
    Value<String?>? externalOrderId,
    Value<String>? invoiceNumbers,
    Value<int?>? itemUnits,
    Value<int?>? totalAmountPaise,
    Value<DateTime>? orderedAt,
    Value<DateTime>? importedAt,
    Value<int>? rowid,
  }) {
    return OrdersCompanion(
      id: id ?? this.id,
      source: source ?? this.source,
      externalOrderId: externalOrderId ?? this.externalOrderId,
      invoiceNumbers: invoiceNumbers ?? this.invoiceNumbers,
      itemUnits: itemUnits ?? this.itemUnits,
      totalAmountPaise: totalAmountPaise ?? this.totalAmountPaise,
      orderedAt: orderedAt ?? this.orderedAt,
      importedAt: importedAt ?? this.importedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (externalOrderId.present) {
      map['external_order_id'] = Variable<String>(externalOrderId.value);
    }
    if (invoiceNumbers.present) {
      map['invoice_numbers'] = Variable<String>(invoiceNumbers.value);
    }
    if (itemUnits.present) {
      map['item_units'] = Variable<int>(itemUnits.value);
    }
    if (totalAmountPaise.present) {
      map['total_amount_paise'] = Variable<int>(totalAmountPaise.value);
    }
    if (orderedAt.present) {
      map['ordered_at'] = Variable<DateTime>(orderedAt.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OrdersCompanion(')
          ..write('id: $id, ')
          ..write('source: $source, ')
          ..write('externalOrderId: $externalOrderId, ')
          ..write('invoiceNumbers: $invoiceNumbers, ')
          ..write('itemUnits: $itemUnits, ')
          ..write('totalAmountPaise: $totalAmountPaise, ')
          ..write('orderedAt: $orderedAt, ')
          ..write('importedAt: $importedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ProductsTable extends Products with TableInfo<$ProductsTable, Product> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProductsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _upcMeta = const VerificationMeta('upc');
  @override
  late final GeneratedColumn<String> upc = GeneratedColumn<String>(
    'upc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _matchKeyMeta = const VerificationMeta(
    'matchKey',
  );
  @override
  late final GeneratedColumn<String> matchKey = GeneratedColumn<String>(
    'match_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shelfLifeDaysMeta = const VerificationMeta(
    'shelfLifeDays',
  );
  @override
  late final GeneratedColumn<int> shelfLifeDays = GeneratedColumn<int>(
    'shelf_life_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _storageMeta = const VerificationMeta(
    'storage',
  );
  @override
  late final GeneratedColumn<String> storage = GeneratedColumn<String>(
    'storage',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isStapleMeta = const VerificationMeta(
    'isStaple',
  );
  @override
  late final GeneratedColumn<bool> isStaple = GeneratedColumn<bool>(
    'is_staple',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_staple" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _defaultQtyMeta = const VerificationMeta(
    'defaultQty',
  );
  @override
  late final GeneratedColumn<double> defaultQty = GeneratedColumn<double>(
    'default_qty',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _defaultUnitMeta = const VerificationMeta(
    'defaultUnit',
  );
  @override
  late final GeneratedColumn<String> defaultUnit = GeneratedColumn<String>(
    'default_unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    upc,
    name,
    matchKey,
    category,
    shelfLifeDays,
    storage,
    isStaple,
    defaultQty,
    defaultUnit,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'products';
  @override
  VerificationContext validateIntegrity(
    Insertable<Product> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('upc')) {
      context.handle(
        _upcMeta,
        upc.isAcceptableOrUnknown(data['upc']!, _upcMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('match_key')) {
      context.handle(
        _matchKeyMeta,
        matchKey.isAcceptableOrUnknown(data['match_key']!, _matchKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_matchKeyMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('shelf_life_days')) {
      context.handle(
        _shelfLifeDaysMeta,
        shelfLifeDays.isAcceptableOrUnknown(
          data['shelf_life_days']!,
          _shelfLifeDaysMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_shelfLifeDaysMeta);
    }
    if (data.containsKey('storage')) {
      context.handle(
        _storageMeta,
        storage.isAcceptableOrUnknown(data['storage']!, _storageMeta),
      );
    } else if (isInserting) {
      context.missing(_storageMeta);
    }
    if (data.containsKey('is_staple')) {
      context.handle(
        _isStapleMeta,
        isStaple.isAcceptableOrUnknown(data['is_staple']!, _isStapleMeta),
      );
    }
    if (data.containsKey('default_qty')) {
      context.handle(
        _defaultQtyMeta,
        defaultQty.isAcceptableOrUnknown(data['default_qty']!, _defaultQtyMeta),
      );
    } else if (isInserting) {
      context.missing(_defaultQtyMeta);
    }
    if (data.containsKey('default_unit')) {
      context.handle(
        _defaultUnitMeta,
        defaultUnit.isAcceptableOrUnknown(
          data['default_unit']!,
          _defaultUnitMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_defaultUnitMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Product map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Product(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      upc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}upc'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      matchKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}match_key'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      shelfLifeDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shelf_life_days'],
      )!,
      storage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}storage'],
      )!,
      isStaple: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_staple'],
      )!,
      defaultQty: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}default_qty'],
      )!,
      defaultUnit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}default_unit'],
      )!,
    );
  }

  @override
  $ProductsTable createAlias(String alias) {
    return $ProductsTable(attachedDatabase, alias);
  }
}

class Product extends DataClass implements Insertable<Product> {
  final String id;
  final String? upc;
  final String name;
  final String matchKey;
  final String category;
  final int shelfLifeDays;
  final String storage;
  final bool isStaple;
  final double defaultQty;
  final String defaultUnit;
  const Product({
    required this.id,
    this.upc,
    required this.name,
    required this.matchKey,
    required this.category,
    required this.shelfLifeDays,
    required this.storage,
    required this.isStaple,
    required this.defaultQty,
    required this.defaultUnit,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || upc != null) {
      map['upc'] = Variable<String>(upc);
    }
    map['name'] = Variable<String>(name);
    map['match_key'] = Variable<String>(matchKey);
    map['category'] = Variable<String>(category);
    map['shelf_life_days'] = Variable<int>(shelfLifeDays);
    map['storage'] = Variable<String>(storage);
    map['is_staple'] = Variable<bool>(isStaple);
    map['default_qty'] = Variable<double>(defaultQty);
    map['default_unit'] = Variable<String>(defaultUnit);
    return map;
  }

  ProductsCompanion toCompanion(bool nullToAbsent) {
    return ProductsCompanion(
      id: Value(id),
      upc: upc == null && nullToAbsent ? const Value.absent() : Value(upc),
      name: Value(name),
      matchKey: Value(matchKey),
      category: Value(category),
      shelfLifeDays: Value(shelfLifeDays),
      storage: Value(storage),
      isStaple: Value(isStaple),
      defaultQty: Value(defaultQty),
      defaultUnit: Value(defaultUnit),
    );
  }

  factory Product.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Product(
      id: serializer.fromJson<String>(json['id']),
      upc: serializer.fromJson<String?>(json['upc']),
      name: serializer.fromJson<String>(json['name']),
      matchKey: serializer.fromJson<String>(json['matchKey']),
      category: serializer.fromJson<String>(json['category']),
      shelfLifeDays: serializer.fromJson<int>(json['shelfLifeDays']),
      storage: serializer.fromJson<String>(json['storage']),
      isStaple: serializer.fromJson<bool>(json['isStaple']),
      defaultQty: serializer.fromJson<double>(json['defaultQty']),
      defaultUnit: serializer.fromJson<String>(json['defaultUnit']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'upc': serializer.toJson<String?>(upc),
      'name': serializer.toJson<String>(name),
      'matchKey': serializer.toJson<String>(matchKey),
      'category': serializer.toJson<String>(category),
      'shelfLifeDays': serializer.toJson<int>(shelfLifeDays),
      'storage': serializer.toJson<String>(storage),
      'isStaple': serializer.toJson<bool>(isStaple),
      'defaultQty': serializer.toJson<double>(defaultQty),
      'defaultUnit': serializer.toJson<String>(defaultUnit),
    };
  }

  Product copyWith({
    String? id,
    Value<String?> upc = const Value.absent(),
    String? name,
    String? matchKey,
    String? category,
    int? shelfLifeDays,
    String? storage,
    bool? isStaple,
    double? defaultQty,
    String? defaultUnit,
  }) => Product(
    id: id ?? this.id,
    upc: upc.present ? upc.value : this.upc,
    name: name ?? this.name,
    matchKey: matchKey ?? this.matchKey,
    category: category ?? this.category,
    shelfLifeDays: shelfLifeDays ?? this.shelfLifeDays,
    storage: storage ?? this.storage,
    isStaple: isStaple ?? this.isStaple,
    defaultQty: defaultQty ?? this.defaultQty,
    defaultUnit: defaultUnit ?? this.defaultUnit,
  );
  Product copyWithCompanion(ProductsCompanion data) {
    return Product(
      id: data.id.present ? data.id.value : this.id,
      upc: data.upc.present ? data.upc.value : this.upc,
      name: data.name.present ? data.name.value : this.name,
      matchKey: data.matchKey.present ? data.matchKey.value : this.matchKey,
      category: data.category.present ? data.category.value : this.category,
      shelfLifeDays: data.shelfLifeDays.present
          ? data.shelfLifeDays.value
          : this.shelfLifeDays,
      storage: data.storage.present ? data.storage.value : this.storage,
      isStaple: data.isStaple.present ? data.isStaple.value : this.isStaple,
      defaultQty: data.defaultQty.present
          ? data.defaultQty.value
          : this.defaultQty,
      defaultUnit: data.defaultUnit.present
          ? data.defaultUnit.value
          : this.defaultUnit,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Product(')
          ..write('id: $id, ')
          ..write('upc: $upc, ')
          ..write('name: $name, ')
          ..write('matchKey: $matchKey, ')
          ..write('category: $category, ')
          ..write('shelfLifeDays: $shelfLifeDays, ')
          ..write('storage: $storage, ')
          ..write('isStaple: $isStaple, ')
          ..write('defaultQty: $defaultQty, ')
          ..write('defaultUnit: $defaultUnit')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    upc,
    name,
    matchKey,
    category,
    shelfLifeDays,
    storage,
    isStaple,
    defaultQty,
    defaultUnit,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Product &&
          other.id == this.id &&
          other.upc == this.upc &&
          other.name == this.name &&
          other.matchKey == this.matchKey &&
          other.category == this.category &&
          other.shelfLifeDays == this.shelfLifeDays &&
          other.storage == this.storage &&
          other.isStaple == this.isStaple &&
          other.defaultQty == this.defaultQty &&
          other.defaultUnit == this.defaultUnit);
}

class ProductsCompanion extends UpdateCompanion<Product> {
  final Value<String> id;
  final Value<String?> upc;
  final Value<String> name;
  final Value<String> matchKey;
  final Value<String> category;
  final Value<int> shelfLifeDays;
  final Value<String> storage;
  final Value<bool> isStaple;
  final Value<double> defaultQty;
  final Value<String> defaultUnit;
  final Value<int> rowid;
  const ProductsCompanion({
    this.id = const Value.absent(),
    this.upc = const Value.absent(),
    this.name = const Value.absent(),
    this.matchKey = const Value.absent(),
    this.category = const Value.absent(),
    this.shelfLifeDays = const Value.absent(),
    this.storage = const Value.absent(),
    this.isStaple = const Value.absent(),
    this.defaultQty = const Value.absent(),
    this.defaultUnit = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProductsCompanion.insert({
    required String id,
    this.upc = const Value.absent(),
    required String name,
    required String matchKey,
    required String category,
    required int shelfLifeDays,
    required String storage,
    this.isStaple = const Value.absent(),
    required double defaultQty,
    required String defaultUnit,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       matchKey = Value(matchKey),
       category = Value(category),
       shelfLifeDays = Value(shelfLifeDays),
       storage = Value(storage),
       defaultQty = Value(defaultQty),
       defaultUnit = Value(defaultUnit);
  static Insertable<Product> custom({
    Expression<String>? id,
    Expression<String>? upc,
    Expression<String>? name,
    Expression<String>? matchKey,
    Expression<String>? category,
    Expression<int>? shelfLifeDays,
    Expression<String>? storage,
    Expression<bool>? isStaple,
    Expression<double>? defaultQty,
    Expression<String>? defaultUnit,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (upc != null) 'upc': upc,
      if (name != null) 'name': name,
      if (matchKey != null) 'match_key': matchKey,
      if (category != null) 'category': category,
      if (shelfLifeDays != null) 'shelf_life_days': shelfLifeDays,
      if (storage != null) 'storage': storage,
      if (isStaple != null) 'is_staple': isStaple,
      if (defaultQty != null) 'default_qty': defaultQty,
      if (defaultUnit != null) 'default_unit': defaultUnit,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProductsCompanion copyWith({
    Value<String>? id,
    Value<String?>? upc,
    Value<String>? name,
    Value<String>? matchKey,
    Value<String>? category,
    Value<int>? shelfLifeDays,
    Value<String>? storage,
    Value<bool>? isStaple,
    Value<double>? defaultQty,
    Value<String>? defaultUnit,
    Value<int>? rowid,
  }) {
    return ProductsCompanion(
      id: id ?? this.id,
      upc: upc ?? this.upc,
      name: name ?? this.name,
      matchKey: matchKey ?? this.matchKey,
      category: category ?? this.category,
      shelfLifeDays: shelfLifeDays ?? this.shelfLifeDays,
      storage: storage ?? this.storage,
      isStaple: isStaple ?? this.isStaple,
      defaultQty: defaultQty ?? this.defaultQty,
      defaultUnit: defaultUnit ?? this.defaultUnit,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (upc.present) {
      map['upc'] = Variable<String>(upc.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (matchKey.present) {
      map['match_key'] = Variable<String>(matchKey.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (shelfLifeDays.present) {
      map['shelf_life_days'] = Variable<int>(shelfLifeDays.value);
    }
    if (storage.present) {
      map['storage'] = Variable<String>(storage.value);
    }
    if (isStaple.present) {
      map['is_staple'] = Variable<bool>(isStaple.value);
    }
    if (defaultQty.present) {
      map['default_qty'] = Variable<double>(defaultQty.value);
    }
    if (defaultUnit.present) {
      map['default_unit'] = Variable<String>(defaultUnit.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProductsCompanion(')
          ..write('id: $id, ')
          ..write('upc: $upc, ')
          ..write('name: $name, ')
          ..write('matchKey: $matchKey, ')
          ..write('category: $category, ')
          ..write('shelfLifeDays: $shelfLifeDays, ')
          ..write('storage: $storage, ')
          ..write('isStaple: $isStaple, ')
          ..write('defaultQty: $defaultQty, ')
          ..write('defaultUnit: $defaultUnit, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StockBatchesTable extends StockBatches
    with TableInfo<$StockBatchesTable, StockBatch> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StockBatchesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _productIdMeta = const VerificationMeta(
    'productId',
  );
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
    'product_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES products (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _orderIdMeta = const VerificationMeta(
    'orderId',
  );
  @override
  late final GeneratedColumn<String> orderId = GeneratedColumn<String>(
    'order_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES orders (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _packsMeta = const VerificationMeta('packs');
  @override
  late final GeneratedColumn<int> packs = GeneratedColumn<int>(
    'packs',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _quantityMeta = const VerificationMeta(
    'quantity',
  );
  @override
  late final GeneratedColumn<double> quantity = GeneratedColumn<double>(
    'quantity',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remainingMeta = const VerificationMeta(
    'remaining',
  );
  @override
  late final GeneratedColumn<double> remaining = GeneratedColumn<double>(
    'remaining',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pricePaiseMeta = const VerificationMeta(
    'pricePaise',
  );
  @override
  late final GeneratedColumn<int> pricePaise = GeneratedColumn<int>(
    'price_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _purchasedAtMeta = const VerificationMeta(
    'purchasedAt',
  );
  @override
  late final GeneratedColumn<DateTime> purchasedAt = GeneratedColumn<DateTime>(
    'purchased_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtMeta = const VerificationMeta(
    'expiresAt',
  );
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
    'expires_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _closedAtMeta = const VerificationMeta(
    'closedAt',
  );
  @override
  late final GeneratedColumn<DateTime> closedAt = GeneratedColumn<DateTime>(
    'closed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    productId,
    orderId,
    packs,
    quantity,
    unit,
    remaining,
    pricePaise,
    purchasedAt,
    expiresAt,
    state,
    closedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'stock_batches';
  @override
  VerificationContext validateIntegrity(
    Insertable<StockBatch> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('product_id')) {
      context.handle(
        _productIdMeta,
        productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta),
      );
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('order_id')) {
      context.handle(
        _orderIdMeta,
        orderId.isAcceptableOrUnknown(data['order_id']!, _orderIdMeta),
      );
    }
    if (data.containsKey('packs')) {
      context.handle(
        _packsMeta,
        packs.isAcceptableOrUnknown(data['packs']!, _packsMeta),
      );
    }
    if (data.containsKey('quantity')) {
      context.handle(
        _quantityMeta,
        quantity.isAcceptableOrUnknown(data['quantity']!, _quantityMeta),
      );
    } else if (isInserting) {
      context.missing(_quantityMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('remaining')) {
      context.handle(
        _remainingMeta,
        remaining.isAcceptableOrUnknown(data['remaining']!, _remainingMeta),
      );
    } else if (isInserting) {
      context.missing(_remainingMeta);
    }
    if (data.containsKey('price_paise')) {
      context.handle(
        _pricePaiseMeta,
        pricePaise.isAcceptableOrUnknown(data['price_paise']!, _pricePaiseMeta),
      );
    }
    if (data.containsKey('purchased_at')) {
      context.handle(
        _purchasedAtMeta,
        purchasedAt.isAcceptableOrUnknown(
          data['purchased_at']!,
          _purchasedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_purchasedAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(
        _expiresAtMeta,
        expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta),
      );
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('closed_at')) {
      context.handle(
        _closedAtMeta,
        closedAt.isAcceptableOrUnknown(data['closed_at']!, _closedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  StockBatch map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return StockBatch(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      productId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_id'],
      )!,
      orderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}order_id'],
      ),
      packs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}packs'],
      )!,
      quantity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}quantity'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      remaining: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}remaining'],
      )!,
      pricePaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}price_paise'],
      ),
      purchasedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}purchased_at'],
      )!,
      expiresAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}expires_at'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      closedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}closed_at'],
      ),
    );
  }

  @override
  $StockBatchesTable createAlias(String alias) {
    return $StockBatchesTable(attachedDatabase, alias);
  }
}

class StockBatch extends DataClass implements Insertable<StockBatch> {
  final String id;
  final String productId;
  final String? orderId;
  final int packs;
  final double quantity;
  final String unit;
  final double remaining;
  final int? pricePaise;
  final DateTime purchasedAt;
  final DateTime expiresAt;
  final String state;
  final DateTime? closedAt;
  const StockBatch({
    required this.id,
    required this.productId,
    this.orderId,
    required this.packs,
    required this.quantity,
    required this.unit,
    required this.remaining,
    this.pricePaise,
    required this.purchasedAt,
    required this.expiresAt,
    required this.state,
    this.closedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['product_id'] = Variable<String>(productId);
    if (!nullToAbsent || orderId != null) {
      map['order_id'] = Variable<String>(orderId);
    }
    map['packs'] = Variable<int>(packs);
    map['quantity'] = Variable<double>(quantity);
    map['unit'] = Variable<String>(unit);
    map['remaining'] = Variable<double>(remaining);
    if (!nullToAbsent || pricePaise != null) {
      map['price_paise'] = Variable<int>(pricePaise);
    }
    map['purchased_at'] = Variable<DateTime>(purchasedAt);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['state'] = Variable<String>(state);
    if (!nullToAbsent || closedAt != null) {
      map['closed_at'] = Variable<DateTime>(closedAt);
    }
    return map;
  }

  StockBatchesCompanion toCompanion(bool nullToAbsent) {
    return StockBatchesCompanion(
      id: Value(id),
      productId: Value(productId),
      orderId: orderId == null && nullToAbsent
          ? const Value.absent()
          : Value(orderId),
      packs: Value(packs),
      quantity: Value(quantity),
      unit: Value(unit),
      remaining: Value(remaining),
      pricePaise: pricePaise == null && nullToAbsent
          ? const Value.absent()
          : Value(pricePaise),
      purchasedAt: Value(purchasedAt),
      expiresAt: Value(expiresAt),
      state: Value(state),
      closedAt: closedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(closedAt),
    );
  }

  factory StockBatch.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return StockBatch(
      id: serializer.fromJson<String>(json['id']),
      productId: serializer.fromJson<String>(json['productId']),
      orderId: serializer.fromJson<String?>(json['orderId']),
      packs: serializer.fromJson<int>(json['packs']),
      quantity: serializer.fromJson<double>(json['quantity']),
      unit: serializer.fromJson<String>(json['unit']),
      remaining: serializer.fromJson<double>(json['remaining']),
      pricePaise: serializer.fromJson<int?>(json['pricePaise']),
      purchasedAt: serializer.fromJson<DateTime>(json['purchasedAt']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      state: serializer.fromJson<String>(json['state']),
      closedAt: serializer.fromJson<DateTime?>(json['closedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'productId': serializer.toJson<String>(productId),
      'orderId': serializer.toJson<String?>(orderId),
      'packs': serializer.toJson<int>(packs),
      'quantity': serializer.toJson<double>(quantity),
      'unit': serializer.toJson<String>(unit),
      'remaining': serializer.toJson<double>(remaining),
      'pricePaise': serializer.toJson<int?>(pricePaise),
      'purchasedAt': serializer.toJson<DateTime>(purchasedAt),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'state': serializer.toJson<String>(state),
      'closedAt': serializer.toJson<DateTime?>(closedAt),
    };
  }

  StockBatch copyWith({
    String? id,
    String? productId,
    Value<String?> orderId = const Value.absent(),
    int? packs,
    double? quantity,
    String? unit,
    double? remaining,
    Value<int?> pricePaise = const Value.absent(),
    DateTime? purchasedAt,
    DateTime? expiresAt,
    String? state,
    Value<DateTime?> closedAt = const Value.absent(),
  }) => StockBatch(
    id: id ?? this.id,
    productId: productId ?? this.productId,
    orderId: orderId.present ? orderId.value : this.orderId,
    packs: packs ?? this.packs,
    quantity: quantity ?? this.quantity,
    unit: unit ?? this.unit,
    remaining: remaining ?? this.remaining,
    pricePaise: pricePaise.present ? pricePaise.value : this.pricePaise,
    purchasedAt: purchasedAt ?? this.purchasedAt,
    expiresAt: expiresAt ?? this.expiresAt,
    state: state ?? this.state,
    closedAt: closedAt.present ? closedAt.value : this.closedAt,
  );
  StockBatch copyWithCompanion(StockBatchesCompanion data) {
    return StockBatch(
      id: data.id.present ? data.id.value : this.id,
      productId: data.productId.present ? data.productId.value : this.productId,
      orderId: data.orderId.present ? data.orderId.value : this.orderId,
      packs: data.packs.present ? data.packs.value : this.packs,
      quantity: data.quantity.present ? data.quantity.value : this.quantity,
      unit: data.unit.present ? data.unit.value : this.unit,
      remaining: data.remaining.present ? data.remaining.value : this.remaining,
      pricePaise: data.pricePaise.present
          ? data.pricePaise.value
          : this.pricePaise,
      purchasedAt: data.purchasedAt.present
          ? data.purchasedAt.value
          : this.purchasedAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      state: data.state.present ? data.state.value : this.state,
      closedAt: data.closedAt.present ? data.closedAt.value : this.closedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('StockBatch(')
          ..write('id: $id, ')
          ..write('productId: $productId, ')
          ..write('orderId: $orderId, ')
          ..write('packs: $packs, ')
          ..write('quantity: $quantity, ')
          ..write('unit: $unit, ')
          ..write('remaining: $remaining, ')
          ..write('pricePaise: $pricePaise, ')
          ..write('purchasedAt: $purchasedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('state: $state, ')
          ..write('closedAt: $closedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    productId,
    orderId,
    packs,
    quantity,
    unit,
    remaining,
    pricePaise,
    purchasedAt,
    expiresAt,
    state,
    closedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is StockBatch &&
          other.id == this.id &&
          other.productId == this.productId &&
          other.orderId == this.orderId &&
          other.packs == this.packs &&
          other.quantity == this.quantity &&
          other.unit == this.unit &&
          other.remaining == this.remaining &&
          other.pricePaise == this.pricePaise &&
          other.purchasedAt == this.purchasedAt &&
          other.expiresAt == this.expiresAt &&
          other.state == this.state &&
          other.closedAt == this.closedAt);
}

class StockBatchesCompanion extends UpdateCompanion<StockBatch> {
  final Value<String> id;
  final Value<String> productId;
  final Value<String?> orderId;
  final Value<int> packs;
  final Value<double> quantity;
  final Value<String> unit;
  final Value<double> remaining;
  final Value<int?> pricePaise;
  final Value<DateTime> purchasedAt;
  final Value<DateTime> expiresAt;
  final Value<String> state;
  final Value<DateTime?> closedAt;
  final Value<int> rowid;
  const StockBatchesCompanion({
    this.id = const Value.absent(),
    this.productId = const Value.absent(),
    this.orderId = const Value.absent(),
    this.packs = const Value.absent(),
    this.quantity = const Value.absent(),
    this.unit = const Value.absent(),
    this.remaining = const Value.absent(),
    this.pricePaise = const Value.absent(),
    this.purchasedAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.state = const Value.absent(),
    this.closedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StockBatchesCompanion.insert({
    required String id,
    required String productId,
    this.orderId = const Value.absent(),
    this.packs = const Value.absent(),
    required double quantity,
    required String unit,
    required double remaining,
    this.pricePaise = const Value.absent(),
    required DateTime purchasedAt,
    required DateTime expiresAt,
    required String state,
    this.closedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       productId = Value(productId),
       quantity = Value(quantity),
       unit = Value(unit),
       remaining = Value(remaining),
       purchasedAt = Value(purchasedAt),
       expiresAt = Value(expiresAt),
       state = Value(state);
  static Insertable<StockBatch> custom({
    Expression<String>? id,
    Expression<String>? productId,
    Expression<String>? orderId,
    Expression<int>? packs,
    Expression<double>? quantity,
    Expression<String>? unit,
    Expression<double>? remaining,
    Expression<int>? pricePaise,
    Expression<DateTime>? purchasedAt,
    Expression<DateTime>? expiresAt,
    Expression<String>? state,
    Expression<DateTime>? closedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (productId != null) 'product_id': productId,
      if (orderId != null) 'order_id': orderId,
      if (packs != null) 'packs': packs,
      if (quantity != null) 'quantity': quantity,
      if (unit != null) 'unit': unit,
      if (remaining != null) 'remaining': remaining,
      if (pricePaise != null) 'price_paise': pricePaise,
      if (purchasedAt != null) 'purchased_at': purchasedAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (state != null) 'state': state,
      if (closedAt != null) 'closed_at': closedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StockBatchesCompanion copyWith({
    Value<String>? id,
    Value<String>? productId,
    Value<String?>? orderId,
    Value<int>? packs,
    Value<double>? quantity,
    Value<String>? unit,
    Value<double>? remaining,
    Value<int?>? pricePaise,
    Value<DateTime>? purchasedAt,
    Value<DateTime>? expiresAt,
    Value<String>? state,
    Value<DateTime?>? closedAt,
    Value<int>? rowid,
  }) {
    return StockBatchesCompanion(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      orderId: orderId ?? this.orderId,
      packs: packs ?? this.packs,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      remaining: remaining ?? this.remaining,
      pricePaise: pricePaise ?? this.pricePaise,
      purchasedAt: purchasedAt ?? this.purchasedAt,
      expiresAt: expiresAt ?? this.expiresAt,
      state: state ?? this.state,
      closedAt: closedAt ?? this.closedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (orderId.present) {
      map['order_id'] = Variable<String>(orderId.value);
    }
    if (packs.present) {
      map['packs'] = Variable<int>(packs.value);
    }
    if (quantity.present) {
      map['quantity'] = Variable<double>(quantity.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (remaining.present) {
      map['remaining'] = Variable<double>(remaining.value);
    }
    if (pricePaise.present) {
      map['price_paise'] = Variable<int>(pricePaise.value);
    }
    if (purchasedAt.present) {
      map['purchased_at'] = Variable<DateTime>(purchasedAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (closedAt.present) {
      map['closed_at'] = Variable<DateTime>(closedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StockBatchesCompanion(')
          ..write('id: $id, ')
          ..write('productId: $productId, ')
          ..write('orderId: $orderId, ')
          ..write('packs: $packs, ')
          ..write('quantity: $quantity, ')
          ..write('unit: $unit, ')
          ..write('remaining: $remaining, ')
          ..write('pricePaise: $pricePaise, ')
          ..write('purchasedAt: $purchasedAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('state: $state, ')
          ..write('closedAt: $closedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ConsumptionEventsTable extends ConsumptionEvents
    with TableInfo<$ConsumptionEventsTable, ConsumptionEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConsumptionEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _productIdMeta = const VerificationMeta(
    'productId',
  );
  @override
  late final GeneratedColumn<String> productId = GeneratedColumn<String>(
    'product_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES products (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES stock_batches (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valuePaiseMeta = const VerificationMeta(
    'valuePaise',
  );
  @override
  late final GeneratedColumn<int> valuePaise = GeneratedColumn<int>(
    'value_paise',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    productId,
    batchId,
    kind,
    amount,
    unit,
    valuePaise,
    occurredAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'consumption_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConsumptionEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('product_id')) {
      context.handle(
        _productIdMeta,
        productId.isAcceptableOrUnknown(data['product_id']!, _productIdMeta),
      );
    } else if (isInserting) {
      context.missing(_productIdMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('value_paise')) {
      context.handle(
        _valuePaiseMeta,
        valuePaise.isAcceptableOrUnknown(data['value_paise']!, _valuePaiseMeta),
      );
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ConsumptionEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConsumptionEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      productId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}product_id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      valuePaise: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value_paise'],
      ),
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
    );
  }

  @override
  $ConsumptionEventsTable createAlias(String alias) {
    return $ConsumptionEventsTable(attachedDatabase, alias);
  }
}

class ConsumptionEvent extends DataClass
    implements Insertable<ConsumptionEvent> {
  final String id;
  final String productId;
  final String? batchId;
  final String kind;

  /// In [unit]. Negative when a manual edit raised the remaining amount.
  final double amount;
  final String unit;

  /// Share of the batch price this amount represents.
  final int? valuePaise;
  final DateTime occurredAt;
  const ConsumptionEvent({
    required this.id,
    required this.productId,
    this.batchId,
    required this.kind,
    required this.amount,
    required this.unit,
    this.valuePaise,
    required this.occurredAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['product_id'] = Variable<String>(productId);
    if (!nullToAbsent || batchId != null) {
      map['batch_id'] = Variable<String>(batchId);
    }
    map['kind'] = Variable<String>(kind);
    map['amount'] = Variable<double>(amount);
    map['unit'] = Variable<String>(unit);
    if (!nullToAbsent || valuePaise != null) {
      map['value_paise'] = Variable<int>(valuePaise);
    }
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    return map;
  }

  ConsumptionEventsCompanion toCompanion(bool nullToAbsent) {
    return ConsumptionEventsCompanion(
      id: Value(id),
      productId: Value(productId),
      batchId: batchId == null && nullToAbsent
          ? const Value.absent()
          : Value(batchId),
      kind: Value(kind),
      amount: Value(amount),
      unit: Value(unit),
      valuePaise: valuePaise == null && nullToAbsent
          ? const Value.absent()
          : Value(valuePaise),
      occurredAt: Value(occurredAt),
    );
  }

  factory ConsumptionEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConsumptionEvent(
      id: serializer.fromJson<String>(json['id']),
      productId: serializer.fromJson<String>(json['productId']),
      batchId: serializer.fromJson<String?>(json['batchId']),
      kind: serializer.fromJson<String>(json['kind']),
      amount: serializer.fromJson<double>(json['amount']),
      unit: serializer.fromJson<String>(json['unit']),
      valuePaise: serializer.fromJson<int?>(json['valuePaise']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'productId': serializer.toJson<String>(productId),
      'batchId': serializer.toJson<String?>(batchId),
      'kind': serializer.toJson<String>(kind),
      'amount': serializer.toJson<double>(amount),
      'unit': serializer.toJson<String>(unit),
      'valuePaise': serializer.toJson<int?>(valuePaise),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
    };
  }

  ConsumptionEvent copyWith({
    String? id,
    String? productId,
    Value<String?> batchId = const Value.absent(),
    String? kind,
    double? amount,
    String? unit,
    Value<int?> valuePaise = const Value.absent(),
    DateTime? occurredAt,
  }) => ConsumptionEvent(
    id: id ?? this.id,
    productId: productId ?? this.productId,
    batchId: batchId.present ? batchId.value : this.batchId,
    kind: kind ?? this.kind,
    amount: amount ?? this.amount,
    unit: unit ?? this.unit,
    valuePaise: valuePaise.present ? valuePaise.value : this.valuePaise,
    occurredAt: occurredAt ?? this.occurredAt,
  );
  ConsumptionEvent copyWithCompanion(ConsumptionEventsCompanion data) {
    return ConsumptionEvent(
      id: data.id.present ? data.id.value : this.id,
      productId: data.productId.present ? data.productId.value : this.productId,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      kind: data.kind.present ? data.kind.value : this.kind,
      amount: data.amount.present ? data.amount.value : this.amount,
      unit: data.unit.present ? data.unit.value : this.unit,
      valuePaise: data.valuePaise.present
          ? data.valuePaise.value
          : this.valuePaise,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConsumptionEvent(')
          ..write('id: $id, ')
          ..write('productId: $productId, ')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('amount: $amount, ')
          ..write('unit: $unit, ')
          ..write('valuePaise: $valuePaise, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    productId,
    batchId,
    kind,
    amount,
    unit,
    valuePaise,
    occurredAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConsumptionEvent &&
          other.id == this.id &&
          other.productId == this.productId &&
          other.batchId == this.batchId &&
          other.kind == this.kind &&
          other.amount == this.amount &&
          other.unit == this.unit &&
          other.valuePaise == this.valuePaise &&
          other.occurredAt == this.occurredAt);
}

class ConsumptionEventsCompanion extends UpdateCompanion<ConsumptionEvent> {
  final Value<String> id;
  final Value<String> productId;
  final Value<String?> batchId;
  final Value<String> kind;
  final Value<double> amount;
  final Value<String> unit;
  final Value<int?> valuePaise;
  final Value<DateTime> occurredAt;
  final Value<int> rowid;
  const ConsumptionEventsCompanion({
    this.id = const Value.absent(),
    this.productId = const Value.absent(),
    this.batchId = const Value.absent(),
    this.kind = const Value.absent(),
    this.amount = const Value.absent(),
    this.unit = const Value.absent(),
    this.valuePaise = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConsumptionEventsCompanion.insert({
    required String id,
    required String productId,
    this.batchId = const Value.absent(),
    required String kind,
    required double amount,
    required String unit,
    this.valuePaise = const Value.absent(),
    required DateTime occurredAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       productId = Value(productId),
       kind = Value(kind),
       amount = Value(amount),
       unit = Value(unit),
       occurredAt = Value(occurredAt);
  static Insertable<ConsumptionEvent> custom({
    Expression<String>? id,
    Expression<String>? productId,
    Expression<String>? batchId,
    Expression<String>? kind,
    Expression<double>? amount,
    Expression<String>? unit,
    Expression<int>? valuePaise,
    Expression<DateTime>? occurredAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (productId != null) 'product_id': productId,
      if (batchId != null) 'batch_id': batchId,
      if (kind != null) 'kind': kind,
      if (amount != null) 'amount': amount,
      if (unit != null) 'unit': unit,
      if (valuePaise != null) 'value_paise': valuePaise,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConsumptionEventsCompanion copyWith({
    Value<String>? id,
    Value<String>? productId,
    Value<String?>? batchId,
    Value<String>? kind,
    Value<double>? amount,
    Value<String>? unit,
    Value<int?>? valuePaise,
    Value<DateTime>? occurredAt,
    Value<int>? rowid,
  }) {
    return ConsumptionEventsCompanion(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      batchId: batchId ?? this.batchId,
      kind: kind ?? this.kind,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      valuePaise: valuePaise ?? this.valuePaise,
      occurredAt: occurredAt ?? this.occurredAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (productId.present) {
      map['product_id'] = Variable<String>(productId.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (valuePaise.present) {
      map['value_paise'] = Variable<int>(valuePaise.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConsumptionEventsCompanion(')
          ..write('id: $id, ')
          ..write('productId: $productId, ')
          ..write('batchId: $batchId, ')
          ..write('kind: $kind, ')
          ..write('amount: $amount, ')
          ..write('unit: $unit, ')
          ..write('valuePaise: $valuePaise, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _notificationsEnabledMeta =
      const VerificationMeta('notificationsEnabled');
  @override
  late final GeneratedColumn<bool> notificationsEnabled = GeneratedColumn<bool>(
    'notifications_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("notifications_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _reminderHourMeta = const VerificationMeta(
    'reminderHour',
  );
  @override
  late final GeneratedColumn<int> reminderHour = GeneratedColumn<int>(
    'reminder_hour',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(9),
  );
  static const VerificationMeta _reminderMinuteMeta = const VerificationMeta(
    'reminderMinute',
  );
  @override
  late final GeneratedColumn<int> reminderMinute = GeneratedColumn<int>(
    'reminder_minute',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _shopEnabledMeta = const VerificationMeta(
    'shopEnabled',
  );
  @override
  late final GeneratedColumn<bool> shopEnabled = GeneratedColumn<bool>(
    'shop_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("shop_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _shopStoreMeta = const VerificationMeta(
    'shopStore',
  );
  @override
  late final GeneratedColumn<String> shopStore = GeneratedColumn<String>(
    'shop_store',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('blinkit'),
  );
  static const VerificationMeta _newLayoutMeta = const VerificationMeta(
    'newLayout',
  );
  @override
  late final GeneratedColumn<bool> newLayout = GeneratedColumn<bool>(
    'new_layout',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("new_layout" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _onlineEnabledMeta = const VerificationMeta(
    'onlineEnabled',
  );
  @override
  late final GeneratedColumn<bool> onlineEnabled = GeneratedColumn<bool>(
    'online_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("online_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _serverUrlMeta = const VerificationMeta(
    'serverUrl',
  );
  @override
  late final GeneratedColumn<String> serverUrl = GeneratedColumn<String>(
    'server_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _requireSignInMeta = const VerificationMeta(
    'requireSignIn',
  );
  @override
  late final GeneratedColumn<bool> requireSignIn = GeneratedColumn<bool>(
    'require_sign_in',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("require_sign_in" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _themeColorMeta = const VerificationMeta(
    'themeColor',
  );
  @override
  late final GeneratedColumn<String> themeColor = GeneratedColumn<String>(
    'theme_color',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('green'),
  );
  static const VerificationMeta _themeModeMeta = const VerificationMeta(
    'themeMode',
  );
  @override
  late final GeneratedColumn<String> themeMode = GeneratedColumn<String>(
    'theme_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    notificationsEnabled,
    reminderHour,
    reminderMinute,
    shopEnabled,
    shopStore,
    newLayout,
    onlineEnabled,
    serverUrl,
    requireSignIn,
    themeColor,
    themeMode,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('notifications_enabled')) {
      context.handle(
        _notificationsEnabledMeta,
        notificationsEnabled.isAcceptableOrUnknown(
          data['notifications_enabled']!,
          _notificationsEnabledMeta,
        ),
      );
    }
    if (data.containsKey('reminder_hour')) {
      context.handle(
        _reminderHourMeta,
        reminderHour.isAcceptableOrUnknown(
          data['reminder_hour']!,
          _reminderHourMeta,
        ),
      );
    }
    if (data.containsKey('reminder_minute')) {
      context.handle(
        _reminderMinuteMeta,
        reminderMinute.isAcceptableOrUnknown(
          data['reminder_minute']!,
          _reminderMinuteMeta,
        ),
      );
    }
    if (data.containsKey('shop_enabled')) {
      context.handle(
        _shopEnabledMeta,
        shopEnabled.isAcceptableOrUnknown(
          data['shop_enabled']!,
          _shopEnabledMeta,
        ),
      );
    }
    if (data.containsKey('shop_store')) {
      context.handle(
        _shopStoreMeta,
        shopStore.isAcceptableOrUnknown(data['shop_store']!, _shopStoreMeta),
      );
    }
    if (data.containsKey('new_layout')) {
      context.handle(
        _newLayoutMeta,
        newLayout.isAcceptableOrUnknown(data['new_layout']!, _newLayoutMeta),
      );
    }
    if (data.containsKey('online_enabled')) {
      context.handle(
        _onlineEnabledMeta,
        onlineEnabled.isAcceptableOrUnknown(
          data['online_enabled']!,
          _onlineEnabledMeta,
        ),
      );
    }
    if (data.containsKey('server_url')) {
      context.handle(
        _serverUrlMeta,
        serverUrl.isAcceptableOrUnknown(data['server_url']!, _serverUrlMeta),
      );
    }
    if (data.containsKey('require_sign_in')) {
      context.handle(
        _requireSignInMeta,
        requireSignIn.isAcceptableOrUnknown(
          data['require_sign_in']!,
          _requireSignInMeta,
        ),
      );
    }
    if (data.containsKey('theme_color')) {
      context.handle(
        _themeColorMeta,
        themeColor.isAcceptableOrUnknown(data['theme_color']!, _themeColorMeta),
      );
    }
    if (data.containsKey('theme_mode')) {
      context.handle(
        _themeModeMeta,
        themeMode.isAcceptableOrUnknown(data['theme_mode']!, _themeModeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      notificationsEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}notifications_enabled'],
      )!,
      reminderHour: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_hour'],
      )!,
      reminderMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minute'],
      )!,
      shopEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shop_enabled'],
      )!,
      shopStore: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}shop_store'],
      )!,
      newLayout: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}new_layout'],
      )!,
      onlineEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}online_enabled'],
      )!,
      serverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_url'],
      ),
      requireSignIn: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}require_sign_in'],
      )!,
      themeColor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_color'],
      )!,
      themeMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}theme_mode'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final int id;
  final bool notificationsEnabled;
  final int reminderHour;
  final int reminderMinute;
  final bool shopEnabled;

  /// The store the Re-order list shops on: a [GroceryStore] name.
  final String shopStore;
  final bool newLayout;
  final bool onlineEnabled;

  /// Server address set in the app; null uses AUTH_BASE_URL from the build.
  final String? serverUrl;

  /// Ask for sign-in before the app opens (only while online is on).
  final bool requireSignIn;

  /// Accent colour: an [AppColor] name.
  final String themeColor;

  /// 'system', 'light' or 'dark'.
  final String themeMode;
  const AppSetting({
    required this.id,
    required this.notificationsEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.shopEnabled,
    required this.shopStore,
    required this.newLayout,
    required this.onlineEnabled,
    this.serverUrl,
    required this.requireSignIn,
    required this.themeColor,
    required this.themeMode,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['notifications_enabled'] = Variable<bool>(notificationsEnabled);
    map['reminder_hour'] = Variable<int>(reminderHour);
    map['reminder_minute'] = Variable<int>(reminderMinute);
    map['shop_enabled'] = Variable<bool>(shopEnabled);
    map['shop_store'] = Variable<String>(shopStore);
    map['new_layout'] = Variable<bool>(newLayout);
    map['online_enabled'] = Variable<bool>(onlineEnabled);
    if (!nullToAbsent || serverUrl != null) {
      map['server_url'] = Variable<String>(serverUrl);
    }
    map['require_sign_in'] = Variable<bool>(requireSignIn);
    map['theme_color'] = Variable<String>(themeColor);
    map['theme_mode'] = Variable<String>(themeMode);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      id: Value(id),
      notificationsEnabled: Value(notificationsEnabled),
      reminderHour: Value(reminderHour),
      reminderMinute: Value(reminderMinute),
      shopEnabled: Value(shopEnabled),
      shopStore: Value(shopStore),
      newLayout: Value(newLayout),
      onlineEnabled: Value(onlineEnabled),
      serverUrl: serverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(serverUrl),
      requireSignIn: Value(requireSignIn),
      themeColor: Value(themeColor),
      themeMode: Value(themeMode),
    );
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      id: serializer.fromJson<int>(json['id']),
      notificationsEnabled: serializer.fromJson<bool>(
        json['notificationsEnabled'],
      ),
      reminderHour: serializer.fromJson<int>(json['reminderHour']),
      reminderMinute: serializer.fromJson<int>(json['reminderMinute']),
      shopEnabled: serializer.fromJson<bool>(json['shopEnabled']),
      shopStore: serializer.fromJson<String>(json['shopStore']),
      newLayout: serializer.fromJson<bool>(json['newLayout']),
      onlineEnabled: serializer.fromJson<bool>(json['onlineEnabled']),
      serverUrl: serializer.fromJson<String?>(json['serverUrl']),
      requireSignIn: serializer.fromJson<bool>(json['requireSignIn']),
      themeColor: serializer.fromJson<String>(json['themeColor']),
      themeMode: serializer.fromJson<String>(json['themeMode']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'notificationsEnabled': serializer.toJson<bool>(notificationsEnabled),
      'reminderHour': serializer.toJson<int>(reminderHour),
      'reminderMinute': serializer.toJson<int>(reminderMinute),
      'shopEnabled': serializer.toJson<bool>(shopEnabled),
      'shopStore': serializer.toJson<String>(shopStore),
      'newLayout': serializer.toJson<bool>(newLayout),
      'onlineEnabled': serializer.toJson<bool>(onlineEnabled),
      'serverUrl': serializer.toJson<String?>(serverUrl),
      'requireSignIn': serializer.toJson<bool>(requireSignIn),
      'themeColor': serializer.toJson<String>(themeColor),
      'themeMode': serializer.toJson<String>(themeMode),
    };
  }

  AppSetting copyWith({
    int? id,
    bool? notificationsEnabled,
    int? reminderHour,
    int? reminderMinute,
    bool? shopEnabled,
    String? shopStore,
    bool? newLayout,
    bool? onlineEnabled,
    Value<String?> serverUrl = const Value.absent(),
    bool? requireSignIn,
    String? themeColor,
    String? themeMode,
  }) => AppSetting(
    id: id ?? this.id,
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    reminderHour: reminderHour ?? this.reminderHour,
    reminderMinute: reminderMinute ?? this.reminderMinute,
    shopEnabled: shopEnabled ?? this.shopEnabled,
    shopStore: shopStore ?? this.shopStore,
    newLayout: newLayout ?? this.newLayout,
    onlineEnabled: onlineEnabled ?? this.onlineEnabled,
    serverUrl: serverUrl.present ? serverUrl.value : this.serverUrl,
    requireSignIn: requireSignIn ?? this.requireSignIn,
    themeColor: themeColor ?? this.themeColor,
    themeMode: themeMode ?? this.themeMode,
  );
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      id: data.id.present ? data.id.value : this.id,
      notificationsEnabled: data.notificationsEnabled.present
          ? data.notificationsEnabled.value
          : this.notificationsEnabled,
      reminderHour: data.reminderHour.present
          ? data.reminderHour.value
          : this.reminderHour,
      reminderMinute: data.reminderMinute.present
          ? data.reminderMinute.value
          : this.reminderMinute,
      shopEnabled: data.shopEnabled.present
          ? data.shopEnabled.value
          : this.shopEnabled,
      shopStore: data.shopStore.present ? data.shopStore.value : this.shopStore,
      newLayout: data.newLayout.present ? data.newLayout.value : this.newLayout,
      onlineEnabled: data.onlineEnabled.present
          ? data.onlineEnabled.value
          : this.onlineEnabled,
      serverUrl: data.serverUrl.present ? data.serverUrl.value : this.serverUrl,
      requireSignIn: data.requireSignIn.present
          ? data.requireSignIn.value
          : this.requireSignIn,
      themeColor: data.themeColor.present
          ? data.themeColor.value
          : this.themeColor,
      themeMode: data.themeMode.present ? data.themeMode.value : this.themeMode,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('id: $id, ')
          ..write('notificationsEnabled: $notificationsEnabled, ')
          ..write('reminderHour: $reminderHour, ')
          ..write('reminderMinute: $reminderMinute, ')
          ..write('shopEnabled: $shopEnabled, ')
          ..write('shopStore: $shopStore, ')
          ..write('newLayout: $newLayout, ')
          ..write('onlineEnabled: $onlineEnabled, ')
          ..write('serverUrl: $serverUrl, ')
          ..write('requireSignIn: $requireSignIn, ')
          ..write('themeColor: $themeColor, ')
          ..write('themeMode: $themeMode')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    notificationsEnabled,
    reminderHour,
    reminderMinute,
    shopEnabled,
    shopStore,
    newLayout,
    onlineEnabled,
    serverUrl,
    requireSignIn,
    themeColor,
    themeMode,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.id == this.id &&
          other.notificationsEnabled == this.notificationsEnabled &&
          other.reminderHour == this.reminderHour &&
          other.reminderMinute == this.reminderMinute &&
          other.shopEnabled == this.shopEnabled &&
          other.shopStore == this.shopStore &&
          other.newLayout == this.newLayout &&
          other.onlineEnabled == this.onlineEnabled &&
          other.serverUrl == this.serverUrl &&
          other.requireSignIn == this.requireSignIn &&
          other.themeColor == this.themeColor &&
          other.themeMode == this.themeMode);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<int> id;
  final Value<bool> notificationsEnabled;
  final Value<int> reminderHour;
  final Value<int> reminderMinute;
  final Value<bool> shopEnabled;
  final Value<String> shopStore;
  final Value<bool> newLayout;
  final Value<bool> onlineEnabled;
  final Value<String?> serverUrl;
  final Value<bool> requireSignIn;
  final Value<String> themeColor;
  final Value<String> themeMode;
  const AppSettingsCompanion({
    this.id = const Value.absent(),
    this.notificationsEnabled = const Value.absent(),
    this.reminderHour = const Value.absent(),
    this.reminderMinute = const Value.absent(),
    this.shopEnabled = const Value.absent(),
    this.shopStore = const Value.absent(),
    this.newLayout = const Value.absent(),
    this.onlineEnabled = const Value.absent(),
    this.serverUrl = const Value.absent(),
    this.requireSignIn = const Value.absent(),
    this.themeColor = const Value.absent(),
    this.themeMode = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    this.id = const Value.absent(),
    this.notificationsEnabled = const Value.absent(),
    this.reminderHour = const Value.absent(),
    this.reminderMinute = const Value.absent(),
    this.shopEnabled = const Value.absent(),
    this.shopStore = const Value.absent(),
    this.newLayout = const Value.absent(),
    this.onlineEnabled = const Value.absent(),
    this.serverUrl = const Value.absent(),
    this.requireSignIn = const Value.absent(),
    this.themeColor = const Value.absent(),
    this.themeMode = const Value.absent(),
  });
  static Insertable<AppSetting> custom({
    Expression<int>? id,
    Expression<bool>? notificationsEnabled,
    Expression<int>? reminderHour,
    Expression<int>? reminderMinute,
    Expression<bool>? shopEnabled,
    Expression<String>? shopStore,
    Expression<bool>? newLayout,
    Expression<bool>? onlineEnabled,
    Expression<String>? serverUrl,
    Expression<bool>? requireSignIn,
    Expression<String>? themeColor,
    Expression<String>? themeMode,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (notificationsEnabled != null)
        'notifications_enabled': notificationsEnabled,
      if (reminderHour != null) 'reminder_hour': reminderHour,
      if (reminderMinute != null) 'reminder_minute': reminderMinute,
      if (shopEnabled != null) 'shop_enabled': shopEnabled,
      if (shopStore != null) 'shop_store': shopStore,
      if (newLayout != null) 'new_layout': newLayout,
      if (onlineEnabled != null) 'online_enabled': onlineEnabled,
      if (serverUrl != null) 'server_url': serverUrl,
      if (requireSignIn != null) 'require_sign_in': requireSignIn,
      if (themeColor != null) 'theme_color': themeColor,
      if (themeMode != null) 'theme_mode': themeMode,
    });
  }

  AppSettingsCompanion copyWith({
    Value<int>? id,
    Value<bool>? notificationsEnabled,
    Value<int>? reminderHour,
    Value<int>? reminderMinute,
    Value<bool>? shopEnabled,
    Value<String>? shopStore,
    Value<bool>? newLayout,
    Value<bool>? onlineEnabled,
    Value<String?>? serverUrl,
    Value<bool>? requireSignIn,
    Value<String>? themeColor,
    Value<String>? themeMode,
  }) {
    return AppSettingsCompanion(
      id: id ?? this.id,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      shopEnabled: shopEnabled ?? this.shopEnabled,
      shopStore: shopStore ?? this.shopStore,
      newLayout: newLayout ?? this.newLayout,
      onlineEnabled: onlineEnabled ?? this.onlineEnabled,
      serverUrl: serverUrl ?? this.serverUrl,
      requireSignIn: requireSignIn ?? this.requireSignIn,
      themeColor: themeColor ?? this.themeColor,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (notificationsEnabled.present) {
      map['notifications_enabled'] = Variable<bool>(notificationsEnabled.value);
    }
    if (reminderHour.present) {
      map['reminder_hour'] = Variable<int>(reminderHour.value);
    }
    if (reminderMinute.present) {
      map['reminder_minute'] = Variable<int>(reminderMinute.value);
    }
    if (shopEnabled.present) {
      map['shop_enabled'] = Variable<bool>(shopEnabled.value);
    }
    if (shopStore.present) {
      map['shop_store'] = Variable<String>(shopStore.value);
    }
    if (newLayout.present) {
      map['new_layout'] = Variable<bool>(newLayout.value);
    }
    if (onlineEnabled.present) {
      map['online_enabled'] = Variable<bool>(onlineEnabled.value);
    }
    if (serverUrl.present) {
      map['server_url'] = Variable<String>(serverUrl.value);
    }
    if (requireSignIn.present) {
      map['require_sign_in'] = Variable<bool>(requireSignIn.value);
    }
    if (themeColor.present) {
      map['theme_color'] = Variable<String>(themeColor.value);
    }
    if (themeMode.present) {
      map['theme_mode'] = Variable<String>(themeMode.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('id: $id, ')
          ..write('notificationsEnabled: $notificationsEnabled, ')
          ..write('reminderHour: $reminderHour, ')
          ..write('reminderMinute: $reminderMinute, ')
          ..write('shopEnabled: $shopEnabled, ')
          ..write('shopStore: $shopStore, ')
          ..write('newLayout: $newLayout, ')
          ..write('onlineEnabled: $onlineEnabled, ')
          ..write('serverUrl: $serverUrl, ')
          ..write('requireSignIn: $requireSignIn, ')
          ..write('themeColor: $themeColor, ')
          ..write('themeMode: $themeMode')
          ..write(')'))
        .toString();
  }
}

class $ShopListStatesTable extends ShopListStates
    with TableInfo<$ShopListStatesTable, ShopListState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShopListStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _dataMeta = const VerificationMeta('data');
  @override
  late final GeneratedColumn<String> data = GeneratedColumn<String>(
    'data',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, data];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shop_list_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShopListState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('data')) {
      context.handle(
        _dataMeta,
        this.data.isAcceptableOrUnknown(data['data']!, _dataMeta),
      );
    } else if (isInserting) {
      context.missing(_dataMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ShopListState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShopListState(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      data: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}data'],
      )!,
    );
  }

  @override
  $ShopListStatesTable createAlias(String alias) {
    return $ShopListStatesTable(attachedDatabase, alias);
  }
}

class ShopListState extends DataClass implements Insertable<ShopListState> {
  final int id;
  final String data;
  const ShopListState({required this.id, required this.data});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['data'] = Variable<String>(data);
    return map;
  }

  ShopListStatesCompanion toCompanion(bool nullToAbsent) {
    return ShopListStatesCompanion(id: Value(id), data: Value(data));
  }

  factory ShopListState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShopListState(
      id: serializer.fromJson<int>(json['id']),
      data: serializer.fromJson<String>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'data': serializer.toJson<String>(data),
    };
  }

  ShopListState copyWith({int? id, String? data}) =>
      ShopListState(id: id ?? this.id, data: data ?? this.data);
  ShopListState copyWithCompanion(ShopListStatesCompanion data) {
    return ShopListState(
      id: data.id.present ? data.id.value : this.id,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShopListState(')
          ..write('id: $id, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, data);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShopListState &&
          other.id == this.id &&
          other.data == this.data);
}

class ShopListStatesCompanion extends UpdateCompanion<ShopListState> {
  final Value<int> id;
  final Value<String> data;
  const ShopListStatesCompanion({
    this.id = const Value.absent(),
    this.data = const Value.absent(),
  });
  ShopListStatesCompanion.insert({
    this.id = const Value.absent(),
    required String data,
  }) : data = Value(data);
  static Insertable<ShopListState> custom({
    Expression<int>? id,
    Expression<String>? data,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (data != null) 'data': data,
    });
  }

  ShopListStatesCompanion copyWith({Value<int>? id, Value<String>? data}) {
    return ShopListStatesCompanion(id: id ?? this.id, data: data ?? this.data);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(data.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShopListStatesCompanion(')
          ..write('id: $id, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $OrdersTable orders = $OrdersTable(this);
  late final $ProductsTable products = $ProductsTable(this);
  late final $StockBatchesTable stockBatches = $StockBatchesTable(this);
  late final $ConsumptionEventsTable consumptionEvents =
      $ConsumptionEventsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $ShopListStatesTable shopListStates = $ShopListStatesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    orders,
    products,
    stockBatches,
    consumptionEvents,
    appSettings,
    shopListStates,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'products',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('stock_batches', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'orders',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('stock_batches', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'products',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('consumption_events', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'stock_batches',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('consumption_events', kind: UpdateKind.update)],
    ),
  ]);
}

typedef $$OrdersTableCreateCompanionBuilder = OrdersCompanion Function({
  required String id,
  required String source,
  Value<String?> externalOrderId,
  Value<String> invoiceNumbers,
  Value<int?> itemUnits,
  Value<int?> totalAmountPaise,
  required DateTime orderedAt,
  required DateTime importedAt,
  Value<int> rowid,
});
typedef $$OrdersTableUpdateCompanionBuilder = OrdersCompanion Function({
  Value<String> id,
  Value<String> source,
  Value<String?> externalOrderId,
  Value<String> invoiceNumbers,
  Value<int?> itemUnits,
  Value<int?> totalAmountPaise,
  Value<DateTime> orderedAt,
  Value<DateTime> importedAt,
  Value<int> rowid,
});

final class $$OrdersTableReferences
    extends BaseReferences<_$AppDatabase, $OrdersTable, Order> {
  $$OrdersTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StockBatchesTable, List<StockBatch>>
  _stockBatchesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.stockBatches,
    aliasName: 'orders__id__stock_batches__order_id',
  );

  $$StockBatchesTableProcessedTableManager get stockBatchesRefs {
    final manager = $$StockBatchesTableTableManager(
      $_db,
      $_db.stockBatches,
    ).filter((f) => f.orderId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stockBatchesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$OrdersTableFilterComposer
    extends Composer<_$AppDatabase, $OrdersTable> {
  $$OrdersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalOrderId => $composableBuilder(
    column: $table.externalOrderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invoiceNumbers => $composableBuilder(
    column: $table.invoiceNumbers,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get itemUnits => $composableBuilder(
    column: $table.itemUnits,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalAmountPaise => $composableBuilder(
    column: $table.totalAmountPaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get orderedAt => $composableBuilder(
    column: $table.orderedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> stockBatchesRefs(
    Expression<bool> Function($$StockBatchesTableFilterComposer f) f,
  ) {
    final $$StockBatchesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.orderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableFilterComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$OrdersTableOrderingComposer
    extends Composer<_$AppDatabase, $OrdersTable> {
  $$OrdersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalOrderId => $composableBuilder(
    column: $table.externalOrderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invoiceNumbers => $composableBuilder(
    column: $table.invoiceNumbers,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get itemUnits => $composableBuilder(
    column: $table.itemUnits,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalAmountPaise => $composableBuilder(
    column: $table.totalAmountPaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get orderedAt => $composableBuilder(
    column: $table.orderedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OrdersTableAnnotationComposer
    extends Composer<_$AppDatabase, $OrdersTable> {
  $$OrdersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalOrderId => $composableBuilder(
    column: $table.externalOrderId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get invoiceNumbers => $composableBuilder(
    column: $table.invoiceNumbers,
    builder: (column) => column,
  );

  GeneratedColumn<int> get itemUnits =>
      $composableBuilder(column: $table.itemUnits, builder: (column) => column);

  GeneratedColumn<int> get totalAmountPaise => $composableBuilder(
    column: $table.totalAmountPaise,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get orderedAt =>
      $composableBuilder(column: $table.orderedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  Expression<T> stockBatchesRefs<T extends Object>(
    Expression<T> Function($$StockBatchesTableAnnotationComposer a) f,
  ) {
    final $$StockBatchesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.orderId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableAnnotationComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$OrdersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OrdersTable,
          Order,
          $$OrdersTableFilterComposer,
          $$OrdersTableOrderingComposer,
          $$OrdersTableAnnotationComposer,
          $$OrdersTableCreateCompanionBuilder,
          $$OrdersTableUpdateCompanionBuilder,
          (Order, $$OrdersTableReferences),
          Order,
          PrefetchHooks Function({bool stockBatchesRefs})
        > {
  $$OrdersTableTableManager(_$AppDatabase db, $OrdersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OrdersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OrdersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OrdersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String?> externalOrderId = const Value.absent(),
                Value<String> invoiceNumbers = const Value.absent(),
                Value<int?> itemUnits = const Value.absent(),
                Value<int?> totalAmountPaise = const Value.absent(),
                Value<DateTime> orderedAt = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OrdersCompanion(
                id: id,
                source: source,
                externalOrderId: externalOrderId,
                invoiceNumbers: invoiceNumbers,
                itemUnits: itemUnits,
                totalAmountPaise: totalAmountPaise,
                orderedAt: orderedAt,
                importedAt: importedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String source,
                Value<String?> externalOrderId = const Value.absent(),
                Value<String> invoiceNumbers = const Value.absent(),
                Value<int?> itemUnits = const Value.absent(),
                Value<int?> totalAmountPaise = const Value.absent(),
                required DateTime orderedAt,
                required DateTime importedAt,
                Value<int> rowid = const Value.absent(),
              }) => OrdersCompanion.insert(
                id: id,
                source: source,
                externalOrderId: externalOrderId,
                invoiceNumbers: invoiceNumbers,
                itemUnits: itemUnits,
                totalAmountPaise: totalAmountPaise,
                orderedAt: orderedAt,
                importedAt: importedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OrdersTable, Order>(table),
                  $$OrdersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({stockBatchesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (stockBatchesRefs) db.stockBatches],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (stockBatchesRefs)
                    await $_getPrefetchedDataByColumns<
                      Order,
                      $OrdersTable,
                      StockBatch,
                      $StockBatchesTable
                    >(
                      currentTable: table,
                      referencedTable: $$OrdersTableReferences
                          ._stockBatchesRefsTable(db),
                      managerFromTypedResult: (p0) => $$OrdersTableReferences(
                        db,
                        table,
                        p0,
                      ).stockBatchesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'order_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$OrdersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OrdersTable,
      Order,
      $$OrdersTableFilterComposer,
      $$OrdersTableOrderingComposer,
      $$OrdersTableAnnotationComposer,
      $$OrdersTableCreateCompanionBuilder,
      $$OrdersTableUpdateCompanionBuilder,
      (Order, $$OrdersTableReferences),
      Order,
      PrefetchHooks Function({bool stockBatchesRefs})
    >;
typedef $$ProductsTableCreateCompanionBuilder = ProductsCompanion Function({
  required String id,
  Value<String?> upc,
  required String name,
  required String matchKey,
  required String category,
  required int shelfLifeDays,
  required String storage,
  Value<bool> isStaple,
  required double defaultQty,
  required String defaultUnit,
  Value<int> rowid,
});
typedef $$ProductsTableUpdateCompanionBuilder = ProductsCompanion Function({
  Value<String> id,
  Value<String?> upc,
  Value<String> name,
  Value<String> matchKey,
  Value<String> category,
  Value<int> shelfLifeDays,
  Value<String> storage,
  Value<bool> isStaple,
  Value<double> defaultQty,
  Value<String> defaultUnit,
  Value<int> rowid,
});

final class $$ProductsTableReferences
    extends BaseReferences<_$AppDatabase, $ProductsTable, Product> {
  $$ProductsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$StockBatchesTable, List<StockBatch>>
  _stockBatchesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.stockBatches,
    aliasName: 'products__id__stock_batches__product_id',
  );

  $$StockBatchesTableProcessedTableManager get stockBatchesRefs {
    final manager = $$StockBatchesTableTableManager(
      $_db,
      $_db.stockBatches,
    ).filter((f) => f.productId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_stockBatchesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ConsumptionEventsTable, List<ConsumptionEvent>>
  _consumptionEventsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.consumptionEvents,
        aliasName: 'products__id__consumption_events__product_id',
      );

  $$ConsumptionEventsTableProcessedTableManager get consumptionEventsRefs {
    final manager = $$ConsumptionEventsTableTableManager(
      $_db,
      $_db.consumptionEvents,
    ).filter((f) => f.productId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _consumptionEventsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ProductsTableFilterComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get upc => $composableBuilder(
    column: $table.upc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get matchKey => $composableBuilder(
    column: $table.matchKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shelfLifeDays => $composableBuilder(
    column: $table.shelfLifeDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get storage => $composableBuilder(
    column: $table.storage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isStaple => $composableBuilder(
    column: $table.isStaple,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get defaultQty => $composableBuilder(
    column: $table.defaultQty,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get defaultUnit => $composableBuilder(
    column: $table.defaultUnit,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> stockBatchesRefs(
    Expression<bool> Function($$StockBatchesTableFilterComposer f) f,
  ) {
    final $$StockBatchesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.productId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableFilterComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> consumptionEventsRefs(
    Expression<bool> Function($$ConsumptionEventsTableFilterComposer f) f,
  ) {
    final $$ConsumptionEventsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.consumptionEvents,
      getReferencedColumn: (t) => t.productId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConsumptionEventsTableFilterComposer(
            $db: $db,
            $table: $db.consumptionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ProductsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get upc => $composableBuilder(
    column: $table.upc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get matchKey => $composableBuilder(
    column: $table.matchKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shelfLifeDays => $composableBuilder(
    column: $table.shelfLifeDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get storage => $composableBuilder(
    column: $table.storage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isStaple => $composableBuilder(
    column: $table.isStaple,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get defaultQty => $composableBuilder(
    column: $table.defaultQty,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get defaultUnit => $composableBuilder(
    column: $table.defaultUnit,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProductsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProductsTable> {
  $$ProductsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get upc =>
      $composableBuilder(column: $table.upc, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get matchKey =>
      $composableBuilder(column: $table.matchKey, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<int> get shelfLifeDays => $composableBuilder(
    column: $table.shelfLifeDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get storage =>
      $composableBuilder(column: $table.storage, builder: (column) => column);

  GeneratedColumn<bool> get isStaple =>
      $composableBuilder(column: $table.isStaple, builder: (column) => column);

  GeneratedColumn<double> get defaultQty => $composableBuilder(
    column: $table.defaultQty,
    builder: (column) => column,
  );

  GeneratedColumn<String> get defaultUnit => $composableBuilder(
    column: $table.defaultUnit,
    builder: (column) => column,
  );

  Expression<T> stockBatchesRefs<T extends Object>(
    Expression<T> Function($$StockBatchesTableAnnotationComposer a) f,
  ) {
    final $$StockBatchesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.productId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableAnnotationComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> consumptionEventsRefs<T extends Object>(
    Expression<T> Function($$ConsumptionEventsTableAnnotationComposer a) f,
  ) {
    final $$ConsumptionEventsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.consumptionEvents,
          getReferencedColumn: (t) => t.productId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ConsumptionEventsTableAnnotationComposer(
                $db: $db,
                $table: $db.consumptionEvents,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ProductsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProductsTable,
          Product,
          $$ProductsTableFilterComposer,
          $$ProductsTableOrderingComposer,
          $$ProductsTableAnnotationComposer,
          $$ProductsTableCreateCompanionBuilder,
          $$ProductsTableUpdateCompanionBuilder,
          (Product, $$ProductsTableReferences),
          Product,
          PrefetchHooks Function({
            bool stockBatchesRefs,
            bool consumptionEventsRefs,
          })
        > {
  $$ProductsTableTableManager(_$AppDatabase db, $ProductsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProductsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProductsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProductsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> upc = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> matchKey = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<int> shelfLifeDays = const Value.absent(),
                Value<String> storage = const Value.absent(),
                Value<bool> isStaple = const Value.absent(),
                Value<double> defaultQty = const Value.absent(),
                Value<String> defaultUnit = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion(
                id: id,
                upc: upc,
                name: name,
                matchKey: matchKey,
                category: category,
                shelfLifeDays: shelfLifeDays,
                storage: storage,
                isStaple: isStaple,
                defaultQty: defaultQty,
                defaultUnit: defaultUnit,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> upc = const Value.absent(),
                required String name,
                required String matchKey,
                required String category,
                required int shelfLifeDays,
                required String storage,
                Value<bool> isStaple = const Value.absent(),
                required double defaultQty,
                required String defaultUnit,
                Value<int> rowid = const Value.absent(),
              }) => ProductsCompanion.insert(
                id: id,
                upc: upc,
                name: name,
                matchKey: matchKey,
                category: category,
                shelfLifeDays: shelfLifeDays,
                storage: storage,
                isStaple: isStaple,
                defaultQty: defaultQty,
                defaultUnit: defaultUnit,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProductsTable, Product>(table),
                  $$ProductsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({stockBatchesRefs = false, consumptionEventsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (stockBatchesRefs) db.stockBatches,
                    if (consumptionEventsRefs) db.consumptionEvents,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (stockBatchesRefs)
                        await $_getPrefetchedDataByColumns<
                          Product,
                          $ProductsTable,
                          StockBatch,
                          $StockBatchesTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProductsTableReferences
                              ._stockBatchesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProductsTableReferences(
                                db,
                                table,
                                p0,
                              ).stockBatchesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'product_id',
                          typedResults: items,
                        ),
                      if (consumptionEventsRefs)
                        await $_getPrefetchedDataByColumns<
                          Product,
                          $ProductsTable,
                          ConsumptionEvent,
                          $ConsumptionEventsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ProductsTableReferences
                              ._consumptionEventsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ProductsTableReferences(
                                db,
                                table,
                                p0,
                              ).consumptionEventsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'product_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ProductsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProductsTable,
      Product,
      $$ProductsTableFilterComposer,
      $$ProductsTableOrderingComposer,
      $$ProductsTableAnnotationComposer,
      $$ProductsTableCreateCompanionBuilder,
      $$ProductsTableUpdateCompanionBuilder,
      (Product, $$ProductsTableReferences),
      Product,
      PrefetchHooks Function({
        bool stockBatchesRefs,
        bool consumptionEventsRefs,
      })
    >;
typedef $$StockBatchesTableCreateCompanionBuilder =
    StockBatchesCompanion Function({
      required String id,
      required String productId,
      Value<String?> orderId,
      Value<int> packs,
      required double quantity,
      required String unit,
      required double remaining,
      Value<int?> pricePaise,
      required DateTime purchasedAt,
      required DateTime expiresAt,
      required String state,
      Value<DateTime?> closedAt,
      Value<int> rowid,
    });
typedef $$StockBatchesTableUpdateCompanionBuilder =
    StockBatchesCompanion Function({
      Value<String> id,
      Value<String> productId,
      Value<String?> orderId,
      Value<int> packs,
      Value<double> quantity,
      Value<String> unit,
      Value<double> remaining,
      Value<int?> pricePaise,
      Value<DateTime> purchasedAt,
      Value<DateTime> expiresAt,
      Value<String> state,
      Value<DateTime?> closedAt,
      Value<int> rowid,
    });

final class $$StockBatchesTableReferences
    extends BaseReferences<_$AppDatabase, $StockBatchesTable, StockBatch> {
  $$StockBatchesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ProductsTable _productIdTable(_$AppDatabase db) =>
      db.products.createAlias('stock_batches__product_id__products__id');

  $$ProductsTableProcessedTableManager get productId {
    final $_column = $_itemColumn<String>('product_id')!;

    final manager = $$ProductsTableTableManager(
      $_db,
      $_db.products,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_productIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $OrdersTable _orderIdTable(_$AppDatabase db) =>
      db.orders.createAlias('stock_batches__order_id__orders__id');

  $$OrdersTableProcessedTableManager? get orderId {
    final $_column = $_itemColumn<String>('order_id');
    if ($_column == null) return null;
    final manager = $$OrdersTableTableManager(
      $_db,
      $_db.orders,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_orderIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ConsumptionEventsTable, List<ConsumptionEvent>>
  _consumptionEventsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.consumptionEvents,
        aliasName: 'stock_batches__id__consumption_events__batch_id',
      );

  $$ConsumptionEventsTableProcessedTableManager get consumptionEventsRefs {
    final manager = $$ConsumptionEventsTableTableManager(
      $_db,
      $_db.consumptionEvents,
    ).filter((f) => f.batchId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _consumptionEventsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$StockBatchesTableFilterComposer
    extends Composer<_$AppDatabase, $StockBatchesTable> {
  $$StockBatchesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get packs => $composableBuilder(
    column: $table.packs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get remaining => $composableBuilder(
    column: $table.remaining,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pricePaise => $composableBuilder(
    column: $table.pricePaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get purchasedAt => $composableBuilder(
    column: $table.purchasedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ProductsTableFilterComposer get productId {
    final $$ProductsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableFilterComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$OrdersTableFilterComposer get orderId {
    final $$OrdersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.orderId,
      referencedTable: $db.orders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OrdersTableFilterComposer(
            $db: $db,
            $table: $db.orders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> consumptionEventsRefs(
    Expression<bool> Function($$ConsumptionEventsTableFilterComposer f) f,
  ) {
    final $$ConsumptionEventsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.consumptionEvents,
      getReferencedColumn: (t) => t.batchId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConsumptionEventsTableFilterComposer(
            $db: $db,
            $table: $db.consumptionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$StockBatchesTableOrderingComposer
    extends Composer<_$AppDatabase, $StockBatchesTable> {
  $$StockBatchesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get packs => $composableBuilder(
    column: $table.packs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get quantity => $composableBuilder(
    column: $table.quantity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get remaining => $composableBuilder(
    column: $table.remaining,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pricePaise => $composableBuilder(
    column: $table.pricePaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get purchasedAt => $composableBuilder(
    column: $table.purchasedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
    column: $table.expiresAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get closedAt => $composableBuilder(
    column: $table.closedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProductsTableOrderingComposer get productId {
    final $$ProductsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableOrderingComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$OrdersTableOrderingComposer get orderId {
    final $$OrdersTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.orderId,
      referencedTable: $db.orders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OrdersTableOrderingComposer(
            $db: $db,
            $table: $db.orders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$StockBatchesTableAnnotationComposer
    extends Composer<_$AppDatabase, $StockBatchesTable> {
  $$StockBatchesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get packs =>
      $composableBuilder(column: $table.packs, builder: (column) => column);

  GeneratedColumn<double> get quantity =>
      $composableBuilder(column: $table.quantity, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<double> get remaining =>
      $composableBuilder(column: $table.remaining, builder: (column) => column);

  GeneratedColumn<int> get pricePaise => $composableBuilder(
    column: $table.pricePaise,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get purchasedAt => $composableBuilder(
    column: $table.purchasedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<DateTime> get closedAt =>
      $composableBuilder(column: $table.closedAt, builder: (column) => column);

  $$ProductsTableAnnotationComposer get productId {
    final $$ProductsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableAnnotationComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$OrdersTableAnnotationComposer get orderId {
    final $$OrdersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.orderId,
      referencedTable: $db.orders,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$OrdersTableAnnotationComposer(
            $db: $db,
            $table: $db.orders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> consumptionEventsRefs<T extends Object>(
    Expression<T> Function($$ConsumptionEventsTableAnnotationComposer a) f,
  ) {
    final $$ConsumptionEventsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.consumptionEvents,
          getReferencedColumn: (t) => t.batchId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ConsumptionEventsTableAnnotationComposer(
                $db: $db,
                $table: $db.consumptionEvents,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$StockBatchesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $StockBatchesTable,
          StockBatch,
          $$StockBatchesTableFilterComposer,
          $$StockBatchesTableOrderingComposer,
          $$StockBatchesTableAnnotationComposer,
          $$StockBatchesTableCreateCompanionBuilder,
          $$StockBatchesTableUpdateCompanionBuilder,
          (StockBatch, $$StockBatchesTableReferences),
          StockBatch,
          PrefetchHooks Function({
            bool productId,
            bool orderId,
            bool consumptionEventsRefs,
          })
        > {
  $$StockBatchesTableTableManager(_$AppDatabase db, $StockBatchesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StockBatchesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StockBatchesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StockBatchesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> productId = const Value.absent(),
                Value<String?> orderId = const Value.absent(),
                Value<int> packs = const Value.absent(),
                Value<double> quantity = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<double> remaining = const Value.absent(),
                Value<int?> pricePaise = const Value.absent(),
                Value<DateTime> purchasedAt = const Value.absent(),
                Value<DateTime> expiresAt = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<DateTime?> closedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StockBatchesCompanion(
                id: id,
                productId: productId,
                orderId: orderId,
                packs: packs,
                quantity: quantity,
                unit: unit,
                remaining: remaining,
                pricePaise: pricePaise,
                purchasedAt: purchasedAt,
                expiresAt: expiresAt,
                state: state,
                closedAt: closedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String productId,
                Value<String?> orderId = const Value.absent(),
                Value<int> packs = const Value.absent(),
                required double quantity,
                required String unit,
                required double remaining,
                Value<int?> pricePaise = const Value.absent(),
                required DateTime purchasedAt,
                required DateTime expiresAt,
                required String state,
                Value<DateTime?> closedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StockBatchesCompanion.insert(
                id: id,
                productId: productId,
                orderId: orderId,
                packs: packs,
                quantity: quantity,
                unit: unit,
                remaining: remaining,
                pricePaise: pricePaise,
                purchasedAt: purchasedAt,
                expiresAt: expiresAt,
                state: state,
                closedAt: closedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StockBatchesTable, StockBatch>(table),
                  $$StockBatchesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                productId = false,
                orderId = false,
                consumptionEventsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (consumptionEventsRefs) db.consumptionEvents,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (productId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.productId,
                            referencedTable: $$StockBatchesTableReferences
                                ._productIdTable(db),
                            referencedColumn: $$StockBatchesTableReferences
                                ._productIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (orderId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.orderId,
                            referencedTable: $$StockBatchesTableReferences
                                ._orderIdTable(db),
                            referencedColumn: $$StockBatchesTableReferences
                                ._orderIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (consumptionEventsRefs)
                        await $_getPrefetchedDataByColumns<
                          StockBatch,
                          $StockBatchesTable,
                          ConsumptionEvent,
                          $ConsumptionEventsTable
                        >(
                          currentTable: table,
                          referencedTable: $$StockBatchesTableReferences
                              ._consumptionEventsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$StockBatchesTableReferences(
                                db,
                                table,
                                p0,
                              ).consumptionEventsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'batch_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$StockBatchesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $StockBatchesTable,
      StockBatch,
      $$StockBatchesTableFilterComposer,
      $$StockBatchesTableOrderingComposer,
      $$StockBatchesTableAnnotationComposer,
      $$StockBatchesTableCreateCompanionBuilder,
      $$StockBatchesTableUpdateCompanionBuilder,
      (StockBatch, $$StockBatchesTableReferences),
      StockBatch,
      PrefetchHooks Function({
        bool productId,
        bool orderId,
        bool consumptionEventsRefs,
      })
    >;
typedef $$ConsumptionEventsTableCreateCompanionBuilder =
    ConsumptionEventsCompanion Function({
      required String id,
      required String productId,
      Value<String?> batchId,
      required String kind,
      required double amount,
      required String unit,
      Value<int?> valuePaise,
      required DateTime occurredAt,
      Value<int> rowid,
    });
typedef $$ConsumptionEventsTableUpdateCompanionBuilder =
    ConsumptionEventsCompanion Function({
      Value<String> id,
      Value<String> productId,
      Value<String?> batchId,
      Value<String> kind,
      Value<double> amount,
      Value<String> unit,
      Value<int?> valuePaise,
      Value<DateTime> occurredAt,
      Value<int> rowid,
    });

final class $$ConsumptionEventsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $ConsumptionEventsTable,
          ConsumptionEvent
        > {
  $$ConsumptionEventsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ProductsTable _productIdTable(_$AppDatabase db) =>
      db.products.createAlias('consumption_events__product_id__products__id');

  $$ProductsTableProcessedTableManager get productId {
    final $_column = $_itemColumn<String>('product_id')!;

    final manager = $$ProductsTableTableManager(
      $_db,
      $_db.products,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_productIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $StockBatchesTable _batchIdTable(_$AppDatabase db) => db.stockBatches
      .createAlias('consumption_events__batch_id__stock_batches__id');

  $$StockBatchesTableProcessedTableManager? get batchId {
    final $_column = $_itemColumn<String>('batch_id');
    if ($_column == null) return null;
    final manager = $$StockBatchesTableTableManager(
      $_db,
      $_db.stockBatches,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_batchIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ConsumptionEventsTableFilterComposer
    extends Composer<_$AppDatabase, $ConsumptionEventsTable> {
  $$ConsumptionEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get valuePaise => $composableBuilder(
    column: $table.valuePaise,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ProductsTableFilterComposer get productId {
    final $$ProductsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableFilterComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StockBatchesTableFilterComposer get batchId {
    final $$StockBatchesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.batchId,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableFilterComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConsumptionEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $ConsumptionEventsTable> {
  $$ConsumptionEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get valuePaise => $composableBuilder(
    column: $table.valuePaise,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ProductsTableOrderingComposer get productId {
    final $$ProductsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableOrderingComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StockBatchesTableOrderingComposer get batchId {
    final $$StockBatchesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.batchId,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableOrderingComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConsumptionEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ConsumptionEventsTable> {
  $$ConsumptionEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<int> get valuePaise => $composableBuilder(
    column: $table.valuePaise,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  $$ProductsTableAnnotationComposer get productId {
    final $$ProductsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.productId,
      referencedTable: $db.products,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProductsTableAnnotationComposer(
            $db: $db,
            $table: $db.products,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$StockBatchesTableAnnotationComposer get batchId {
    final $$StockBatchesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.batchId,
      referencedTable: $db.stockBatches,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$StockBatchesTableAnnotationComposer(
            $db: $db,
            $table: $db.stockBatches,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ConsumptionEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ConsumptionEventsTable,
          ConsumptionEvent,
          $$ConsumptionEventsTableFilterComposer,
          $$ConsumptionEventsTableOrderingComposer,
          $$ConsumptionEventsTableAnnotationComposer,
          $$ConsumptionEventsTableCreateCompanionBuilder,
          $$ConsumptionEventsTableUpdateCompanionBuilder,
          (ConsumptionEvent, $$ConsumptionEventsTableReferences),
          ConsumptionEvent,
          PrefetchHooks Function({bool productId, bool batchId})
        > {
  $$ConsumptionEventsTableTableManager(
    _$AppDatabase db,
    $ConsumptionEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConsumptionEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConsumptionEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConsumptionEventsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> productId = const Value.absent(),
                Value<String?> batchId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<double> amount = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<int?> valuePaise = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConsumptionEventsCompanion(
                id: id,
                productId: productId,
                batchId: batchId,
                kind: kind,
                amount: amount,
                unit: unit,
                valuePaise: valuePaise,
                occurredAt: occurredAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String productId,
                Value<String?> batchId = const Value.absent(),
                required String kind,
                required double amount,
                required String unit,
                Value<int?> valuePaise = const Value.absent(),
                required DateTime occurredAt,
                Value<int> rowid = const Value.absent(),
              }) => ConsumptionEventsCompanion.insert(
                id: id,
                productId: productId,
                batchId: batchId,
                kind: kind,
                amount: amount,
                unit: unit,
                valuePaise: valuePaise,
                occurredAt: occurredAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConsumptionEventsTable, ConsumptionEvent>(table),
                  $$ConsumptionEventsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({productId = false, batchId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (productId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.productId,
                        referencedTable: $$ConsumptionEventsTableReferences
                            ._productIdTable(db),
                        referencedColumn: $$ConsumptionEventsTableReferences
                            ._productIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (batchId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.batchId,
                        referencedTable: $$ConsumptionEventsTableReferences
                            ._batchIdTable(db),
                        referencedColumn: $$ConsumptionEventsTableReferences
                            ._batchIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ConsumptionEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ConsumptionEventsTable,
      ConsumptionEvent,
      $$ConsumptionEventsTableFilterComposer,
      $$ConsumptionEventsTableOrderingComposer,
      $$ConsumptionEventsTableAnnotationComposer,
      $$ConsumptionEventsTableCreateCompanionBuilder,
      $$ConsumptionEventsTableUpdateCompanionBuilder,
      (ConsumptionEvent, $$ConsumptionEventsTableReferences),
      ConsumptionEvent,
      PrefetchHooks Function({bool productId, bool batchId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<bool> notificationsEnabled,
      Value<int> reminderHour,
      Value<int> reminderMinute,
      Value<bool> shopEnabled,
      Value<String> shopStore,
      Value<bool> newLayout,
      Value<bool> onlineEnabled,
      Value<String?> serverUrl,
      Value<bool> requireSignIn,
      Value<String> themeColor,
      Value<String> themeMode,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<int> id,
      Value<bool> notificationsEnabled,
      Value<int> reminderHour,
      Value<int> reminderMinute,
      Value<bool> shopEnabled,
      Value<String> shopStore,
      Value<bool> newLayout,
      Value<bool> onlineEnabled,
      Value<String?> serverUrl,
      Value<bool> requireSignIn,
      Value<String> themeColor,
      Value<String> themeMode,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get notificationsEnabled => $composableBuilder(
    column: $table.notificationsEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get shopEnabled => $composableBuilder(
    column: $table.shopEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get shopStore => $composableBuilder(
    column: $table.shopStore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get newLayout => $composableBuilder(
    column: $table.newLayout,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onlineEnabled => $composableBuilder(
    column: $table.onlineEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverUrl => $composableBuilder(
    column: $table.serverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get requireSignIn => $composableBuilder(
    column: $table.requireSignIn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeColor => $composableBuilder(
    column: $table.themeColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get notificationsEnabled => $composableBuilder(
    column: $table.notificationsEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get shopEnabled => $composableBuilder(
    column: $table.shopEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get shopStore => $composableBuilder(
    column: $table.shopStore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get newLayout => $composableBuilder(
    column: $table.newLayout,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onlineEnabled => $composableBuilder(
    column: $table.onlineEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverUrl => $composableBuilder(
    column: $table.serverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get requireSignIn => $composableBuilder(
    column: $table.requireSignIn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeColor => $composableBuilder(
    column: $table.themeColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get themeMode => $composableBuilder(
    column: $table.themeMode,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get notificationsEnabled => $composableBuilder(
    column: $table.notificationsEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reminderHour => $composableBuilder(
    column: $table.reminderHour,
    builder: (column) => column,
  );

  GeneratedColumn<int> get reminderMinute => $composableBuilder(
    column: $table.reminderMinute,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get shopEnabled => $composableBuilder(
    column: $table.shopEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get shopStore =>
      $composableBuilder(column: $table.shopStore, builder: (column) => column);

  GeneratedColumn<bool> get newLayout =>
      $composableBuilder(column: $table.newLayout, builder: (column) => column);

  GeneratedColumn<bool> get onlineEnabled => $composableBuilder(
    column: $table.onlineEnabled,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverUrl =>
      $composableBuilder(column: $table.serverUrl, builder: (column) => column);

  GeneratedColumn<bool> get requireSignIn => $composableBuilder(
    column: $table.requireSignIn,
    builder: (column) => column,
  );

  GeneratedColumn<String> get themeColor => $composableBuilder(
    column: $table.themeColor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get themeMode =>
      $composableBuilder(column: $table.themeMode, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> notificationsEnabled = const Value.absent(),
                Value<int> reminderHour = const Value.absent(),
                Value<int> reminderMinute = const Value.absent(),
                Value<bool> shopEnabled = const Value.absent(),
                Value<String> shopStore = const Value.absent(),
                Value<bool> newLayout = const Value.absent(),
                Value<bool> onlineEnabled = const Value.absent(),
                Value<String?> serverUrl = const Value.absent(),
                Value<bool> requireSignIn = const Value.absent(),
                Value<String> themeColor = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
              }) => AppSettingsCompanion(
                id: id,
                notificationsEnabled: notificationsEnabled,
                reminderHour: reminderHour,
                reminderMinute: reminderMinute,
                shopEnabled: shopEnabled,
                shopStore: shopStore,
                newLayout: newLayout,
                onlineEnabled: onlineEnabled,
                serverUrl: serverUrl,
                requireSignIn: requireSignIn,
                themeColor: themeColor,
                themeMode: themeMode,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> notificationsEnabled = const Value.absent(),
                Value<int> reminderHour = const Value.absent(),
                Value<int> reminderMinute = const Value.absent(),
                Value<bool> shopEnabled = const Value.absent(),
                Value<String> shopStore = const Value.absent(),
                Value<bool> newLayout = const Value.absent(),
                Value<bool> onlineEnabled = const Value.absent(),
                Value<String?> serverUrl = const Value.absent(),
                Value<bool> requireSignIn = const Value.absent(),
                Value<String> themeColor = const Value.absent(),
                Value<String> themeMode = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                id: id,
                notificationsEnabled: notificationsEnabled,
                reminderHour: reminderHour,
                reminderMinute: reminderMinute,
                shopEnabled: shopEnabled,
                shopStore: shopStore,
                newLayout: newLayout,
                onlineEnabled: onlineEnabled,
                serverUrl: serverUrl,
                requireSignIn: requireSignIn,
                themeColor: themeColor,
                themeMode: themeMode,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSetting>(table),
                  BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;
typedef $$ShopListStatesTableCreateCompanionBuilder =
    ShopListStatesCompanion Function({Value<int> id, required String data});
typedef $$ShopListStatesTableUpdateCompanionBuilder =
    ShopListStatesCompanion Function({Value<int> id, Value<String> data});

class $$ShopListStatesTableFilterComposer
    extends Composer<_$AppDatabase, $ShopListStatesTable> {
  $$ShopListStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ShopListStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShopListStatesTable> {
  $$ShopListStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ShopListStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShopListStatesTable> {
  $$ShopListStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);
}

class $$ShopListStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShopListStatesTable,
          ShopListState,
          $$ShopListStatesTableFilterComposer,
          $$ShopListStatesTableOrderingComposer,
          $$ShopListStatesTableAnnotationComposer,
          $$ShopListStatesTableCreateCompanionBuilder,
          $$ShopListStatesTableUpdateCompanionBuilder,
          (
            ShopListState,
            BaseReferences<_$AppDatabase, $ShopListStatesTable, ShopListState>,
          ),
          ShopListState,
          PrefetchHooks Function()
        > {
  $$ShopListStatesTableTableManager(
    _$AppDatabase db,
    $ShopListStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShopListStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShopListStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShopListStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> data = const Value.absent(),
          }) => ShopListStatesCompanion(id: id, data: data),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String data,
          }) => ShopListStatesCompanion.insert(id: id, data: data),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ShopListStatesTable, ShopListState>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ShopListStatesTable,
                    ShopListState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ShopListStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShopListStatesTable,
      ShopListState,
      $$ShopListStatesTableFilterComposer,
      $$ShopListStatesTableOrderingComposer,
      $$ShopListStatesTableAnnotationComposer,
      $$ShopListStatesTableCreateCompanionBuilder,
      $$ShopListStatesTableUpdateCompanionBuilder,
      (
        ShopListState,
        BaseReferences<_$AppDatabase, $ShopListStatesTable, ShopListState>,
      ),
      ShopListState,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$OrdersTableTableManager get orders =>
      $$OrdersTableTableManager(_db, _db.orders);
  $$ProductsTableTableManager get products =>
      $$ProductsTableTableManager(_db, _db.products);
  $$StockBatchesTableTableManager get stockBatches =>
      $$StockBatchesTableTableManager(_db, _db.stockBatches);
  $$ConsumptionEventsTableTableManager get consumptionEvents =>
      $$ConsumptionEventsTableTableManager(_db, _db.consumptionEvents);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$ShopListStatesTableTableManager get shopListStates =>
      $$ShopListStatesTableTableManager(_db, _db.shopListStates);
}
