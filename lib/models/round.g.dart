// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'round.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoundAdapter extends TypeAdapter<Round> {
  @override
  final typeId = 2;

  @override
  Round read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0,
        field1,
        field2,
        field3,
        field4,
        field5,
        field6,
        field7,
        field8,
        field9;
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
        case 8:
          field8 = reader.read();
        case 9:
          field9 = reader.read();
        default:
          reader.read();
      }
    }
    return Round(
      contractType: field0 as String,
      declarerId: field1 as String,
      partnerId: field2 as String?,
      tricksWon: (field3 as num).toInt(),
      scoreDeltas: (field4 as Map).cast<String, int>(),
      success: field5 as bool,
      dealerId: field6 as String?,
      agreedTricks: field7 == null ? 0 : (field7 as num?)?.toInt(),
      trump: field8 as String?,
      multiplier: field9 == null ? 1 : (field9 as num).toInt(),
    );
  }

  @override
  void write(BinaryWriter writer, Round obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.contractType)
      ..writeByte(1)
      ..write(obj.declarerId)
      ..writeByte(2)
      ..write(obj.partnerId)
      ..writeByte(3)
      ..write(obj.tricksWon)
      ..writeByte(4)
      ..write(obj.scoreDeltas)
      ..writeByte(5)
      ..write(obj.success)
      ..writeByte(6)
      ..write(obj.dealerId)
      ..writeByte(7)
      ..write(obj.agreedTricks)
      ..writeByte(8)
      ..write(obj.trump)
      ..writeByte(9)
      ..write(obj.multiplier);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoundAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
