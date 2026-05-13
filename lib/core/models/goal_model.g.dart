// lib/core/models/goal_model.g.dart
// ignore_for_file: type=lint

import 'package:hive_ce/hive.dart';
import 'goal_model.dart';

class GoalTypeAdapter extends TypeAdapter<GoalType> {
  @override final int typeId = 11;

  @override
  GoalType read(BinaryReader reader) {
    switch (reader.readByte()) {
      case 0: return GoalType.savings;
      case 1: return GoalType.spending;
      default: return GoalType.savings;
    }
  }

  @override
  void write(BinaryWriter writer, GoalType obj) => writer.writeByte(obj.index);
}

class GoalModelAdapter extends TypeAdapter<GoalModel> {
  @override final int typeId = 6;

  @override
  GoalModel read(BinaryReader reader) {
    final n = reader.readByte();
    final f = <int, dynamic>{for (int i = 0; i < n; i++) reader.readByte(): reader.read()};
    return GoalModel(
      id:             f[0] as String,
      title:          f[1] as String,
      targetAmount:   f[2] as double,
      type:           f[3] as GoalType,
      createdAt:      f[4] as DateTime,
      deadline:       f[5] as DateTime?,
      linkedCategory: f[6] as String?,
      isArchived:     f[7] as bool? ?? false,
      iconEmoji:      f[8] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, GoalModel obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)..write(obj.id)
      ..writeByte(1)..write(obj.title)
      ..writeByte(2)..write(obj.targetAmount)
      ..writeByte(3)..write(obj.type)
      ..writeByte(4)..write(obj.createdAt)
      ..writeByte(5)..write(obj.deadline)
      ..writeByte(6)..write(obj.linkedCategory)
      ..writeByte(7)..write(obj.isArchived)
      ..writeByte(8)..write(obj.iconEmoji);
  }

  @override int get hashCode => typeId.hashCode;
  @override bool operator ==(Object o) =>
      identical(this, o) || o is GoalModelAdapter && typeId == o.typeId;
}
