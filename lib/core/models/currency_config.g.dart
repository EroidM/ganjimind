// lib/core/models/currency_config.g.dart
// ignore_for_file: type=lint

import 'package:hive_ce/hive.dart';
import 'currency_config.dart';

class CurrencyEntryAdapter extends TypeAdapter<CurrencyEntry> {
  @override final int typeId = 12;

  @override
  CurrencyEntry read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (int i = 0; i < n; i++) reader.readByte(): reader.read()};
    return CurrencyEntry(
      code:          f[0] as String,
      symbol:        f[1] as String,
      name:          f[2] as String,
      rateToBase:    f[3] as double,
      rateUpdatedAt: f[4] as DateTime,
    );
  }

  @override
  void write(BinaryWriter writer, CurrencyEntry obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)..write(obj.code)
      ..writeByte(1)..write(obj.symbol)
      ..writeByte(2)..write(obj.name)
      ..writeByte(3)..write(obj.rateToBase)
      ..writeByte(4)..write(obj.rateUpdatedAt);
  }

  @override int get hashCode => typeId.hashCode;
  @override bool operator ==(Object o) =>
      identical(this, o) || o is CurrencyEntryAdapter && typeId == o.typeId;
}

class CurrencyConfigAdapter extends TypeAdapter<CurrencyConfig> {
  @override final int typeId = 7;

  @override
  CurrencyConfig read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (int i = 0; i < n; i++) reader.readByte(): reader.read()};
    return CurrencyConfig(
      baseCurrencyCode: f[0] as String?                    ?? 'KES',
      currencies:       (f[1] as List?)?.cast<CurrencyEntry>() ?? const [],
    );
  }

  @override
  void write(BinaryWriter writer, CurrencyConfig obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)..write(obj.baseCurrencyCode)
      ..writeByte(1)..write(obj.currencies);
  }

  @override int get hashCode => typeId.hashCode;
  @override bool operator ==(Object o) =>
      identical(this, o) || o is CurrencyConfigAdapter && typeId == o.typeId;
}
