// lib/core/models/recurring_transaction.g.dart
// ignore_for_file: type=lint

import 'package:hive_ce/hive.dart';
import 'recurring_transaction.dart';
import 'transaction_model.dart';

class RecurrenceFrequencyAdapter extends TypeAdapter<RecurrenceFrequency> {
  @override final int typeId = 10;

  @override
  RecurrenceFrequency read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0: return RecurrenceFrequency.daily;
      case 1: return RecurrenceFrequency.weekly;
      case 2: return RecurrenceFrequency.biweekly;
      case 3: return RecurrenceFrequency.monthly;
      case 4: return RecurrenceFrequency.quarterly;
      case 5: return RecurrenceFrequency.yearly;
      default: return RecurrenceFrequency.monthly;
    }
  }

  @override
  void write(BinaryWriter writer, RecurrenceFrequency obj) => writer.writeByte(obj.index);
}

class RecurringTransactionAdapter extends TypeAdapter<RecurringTransaction> {
  @override final int typeId = 5;

  @override
  RecurringTransaction read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (int i = 0; i < n; i++) reader.readByte(): reader.read()};
    return RecurringTransaction(
      id:                     f[0] as String,
      label:                  f[1] as String,
      amount:                 f[2] as double,
      type:                   f[3] as TransactionType,
      category:               f[4] as TransactionCategory,
      frequency:              f[5] as RecurrenceFrequency,
      startDate:              f[6] as DateTime,
      lastFiredAt:            f[7] as DateTime?,
      isActive:               f[8] as bool? ?? true,
      currencyCode:           f[9] as String?,
      exchangeRateAtCreation: f[10] as double?,
    );
  }

  @override
  void write(BinaryWriter writer, RecurringTransaction obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)..write(obj.id)
      ..writeByte(1)..write(obj.label)
      ..writeByte(2)..write(obj.amount)
      ..writeByte(3)..write(obj.type)
      ..writeByte(4)..write(obj.category)
      ..writeByte(5)..write(obj.frequency)
      ..writeByte(6)..write(obj.startDate)
      ..writeByte(7)..write(obj.lastFiredAt)
      ..writeByte(8)..write(obj.isActive)
      ..writeByte(9)..write(obj.currencyCode)
      ..writeByte(10)..write(obj.exchangeRateAtCreation);
  }

  @override int get hashCode => typeId.hashCode;
  @override bool operator ==(Object o) =>
      identical(this, o) || o is RecurringTransactionAdapter && typeId == o.typeId;
}
