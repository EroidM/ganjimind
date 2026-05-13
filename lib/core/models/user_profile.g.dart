// lib/core/models/user_profile.g.dart
//
// Hand-written Hive adapters for UserProfile and its enums.
// Re-run build_runner if you add fields to user_profile.dart.

// ignore_for_file: type=lint

import 'package:hive_ce/hive.dart';
import 'user_profile.dart';

class IncomeFrequencyAdapter extends TypeAdapter<IncomeFrequency> {
  @override final int typeId = 8;

  @override
  IncomeFrequency read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0: return IncomeFrequency.monthly;
      case 1: return IncomeFrequency.weekly;
      case 2: return IncomeFrequency.biweekly;
      case 3: return IncomeFrequency.irregular;
      default: return IncomeFrequency.monthly;
    }
  }

  @override
  void write(BinaryWriter writer, IncomeFrequency obj) => writer.writeByte(obj.index);
}

class NotificationLevelAdapter extends TypeAdapter<NotificationLevel> {
  @override final int typeId = 9;

  @override
  NotificationLevel read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0: return NotificationLevel.all;
      case 1: return NotificationLevel.goalsOnly;
      case 2: return NotificationLevel.none;
      default: return NotificationLevel.all;
    }
  }

  @override
  void write(BinaryWriter writer, NotificationLevel obj) => writer.writeByte(obj.index);
}

class UserProfileAdapter extends TypeAdapter<UserProfile> {
  @override final int typeId = 4;

  @override
  UserProfile read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (int i = 0; i < n; i++) reader.readByte(): reader.read()};
    return UserProfile(
      primaryCurrency:               f[0] as String?               ?? 'KES',
      secondaryCurrencies:           (f[1] as List?)?.cast<String>() ?? const [],
      displayName:                   f[2] as String?,
      occupation:                    f[3] as String?,
      incomeFrequency:               f[4] as IncomeFrequency?       ?? IncomeFrequency.monthly,
      notificationLevel:             f[5] as NotificationLevel?     ?? NotificationLevel.all,
      smsPermissionGranted:          f[6] as bool?                  ?? false,
      notificationPermissionGranted: f[7] as bool?                  ?? false,
      lastCompletedStep:             f[8] as int?                   ?? -1,
    );
  }

  @override
  void write(BinaryWriter writer, UserProfile obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)..write(obj.primaryCurrency)
      ..writeByte(1)..write(obj.secondaryCurrencies)
      ..writeByte(2)..write(obj.displayName)
      ..writeByte(3)..write(obj.occupation)
      ..writeByte(4)..write(obj.incomeFrequency)
      ..writeByte(5)..write(obj.notificationLevel)
      ..writeByte(6)..write(obj.smsPermissionGranted)
      ..writeByte(7)..write(obj.notificationPermissionGranted)
      ..writeByte(8)..write(obj.lastCompletedStep);
  }

  @override int get hashCode => typeId.hashCode;
  @override bool operator ==(Object o) =>
      identical(this, o) || o is UserProfileAdapter && typeId == o.typeId;
}
