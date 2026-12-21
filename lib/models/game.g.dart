// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'game.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class GameAdapter extends TypeAdapter<Game> {
  @override
  final typeId = 1;

  @override
  Game read(BinaryReader reader) {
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
    return Game(
      id: field0 as String,
      dateStarted: field1 as DateTime,
      playerRefs: (field9 as List?)?.cast<GamePlayerRef>(),
      rounds: (field3 as List?)?.cast<Round>(),
      totalScores: (field4 as Map?)?.cast<String, int>(),
      pointMultiplier: field5 == null ? 1 : (field5 as num).toInt(),
      scoringSnapshot: (field6 as Map?)?.cast<String, int>(),
      dateEnded: field7 as DateTime?,
      isComplete: field8 == null ? false : field8 as bool,
    )..legacyPlayers = (field2 as List?)?.cast<Player>();
  }

  @override
  void write(BinaryWriter writer, Game obj) {
    writer
      ..writeByte(10)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.dateStarted)
      ..writeByte(2)
      ..write(obj.legacyPlayers)
      ..writeByte(3)
      ..write(obj.rounds)
      ..writeByte(4)
      ..write(obj.totalScores)
      ..writeByte(5)
      ..write(obj.pointMultiplier)
      ..writeByte(6)
      ..write(obj.scoringSnapshot)
      ..writeByte(7)
      ..write(obj.dateEnded)
      ..writeByte(8)
      ..write(obj.isComplete)
      ..writeByte(9)
      ..write(obj.playerRefs);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
