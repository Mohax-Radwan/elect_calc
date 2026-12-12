// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_models.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class MeterRecordAdapter extends TypeAdapter<MeterRecord> {
  @override
  final typeId = 0;

  @override
  MeterRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3, field4, field5, field6, field7;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        case 6:
          field6 = reader.read();
        case 7:
          field7 = reader.read();
        default:
          reader.read();
      }
    }
    return MeterRecord(
      id: field0 as String,
      previousReading: (field1 as num).toDouble(),
      currentReading: (field2 as num).toDouble(),
      consumptionKwh: (field3 as num).toDouble(),
      costEgp: (field4 as num).toDouble(),
      date: field5 as DateTime,
      note: field6 as String?,
      isReset: field7 == null ? false : field7 as bool,
    );
  }

  @override
  void write(BinaryWriter writer, MeterRecord obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.previousReading)
      ..writeByte(2)
      ..write(obj.currentReading)
      ..writeByte(3)
      ..write(obj.consumptionKwh)
      ..writeByte(4)
      ..write(obj.costEgp)
      ..writeByte(5)
      ..write(obj.date)
      ..writeByte(6)
      ..write(obj.note)
      ..writeByte(7)
      ..write(obj.isReset);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MeterRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class ApplianceItemAdapter extends TypeAdapter<ApplianceItem> {
  @override
  final typeId = 1;

  @override
  ApplianceItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3, field4;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        default:
          reader.read();
      }
    }
    return ApplianceItem(
      id: field0 as String,
      name: field1 as String,
      powerWatts: (field2 as num).toDouble(),
      voltage: (field3 as num).toDouble(),
      dailyHours: (field4 as num).toDouble(),
    );
  }

  @override
  void write(BinaryWriter writer, ApplianceItem obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.powerWatts)
      ..writeByte(3)
      ..write(obj.voltage)
      ..writeByte(4)
      ..write(obj.dailyHours);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ApplianceItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}

class UserSettingsAdapter extends TypeAdapter<UserSettings> {
  @override
  final typeId = 2;

  @override
  UserSettings read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1, field2, field3, field4, field5;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        case 2:
          field2 = reader.read();
        case 3:
          field3 = reader.read();
        case 4:
          field4 = reader.read();
        case 5:
          field5 = reader.read();
        default:
          reader.read();
      }
    }
    return UserSettings(
      billingCycleDay: field0 == null ? 1 : (field0 as num).toInt(),
      startingReading: (field1 as num?)?.toDouble(),
      alertTierEnabled: field2 == null ? true : field2 as bool,
      alertTierThresholdKwh: field3 == null ? 20 : (field3 as num).toDouble(),
      reminderEnabled: field4 == null ? false : field4 as bool,
      onboardingDone: field5 == null ? false : field5 as bool,
    );
  }

  @override
  void write(BinaryWriter writer, UserSettings obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.billingCycleDay)
      ..writeByte(1)
      ..write(obj.startingReading)
      ..writeByte(2)
      ..write(obj.alertTierEnabled)
      ..writeByte(3)
      ..write(obj.alertTierThresholdKwh)
      ..writeByte(4)
      ..write(obj.reminderEnabled)
      ..writeByte(5)
      ..write(obj.onboardingDone);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserSettingsAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
