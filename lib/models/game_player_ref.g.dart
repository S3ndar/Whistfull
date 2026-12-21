// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'game_player_ref.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class GamePlayerRefAdapter extends TypeAdapter<GamePlayerRef> {
  @override
  final typeId = 3;

  @override
  GamePlayerRef read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    dynamic field0, field1;
    for (var i = 0; i < numOfFields; i++) {
      switch (reader.readByte()) {
        case 0:
          field0 = reader.read();
        case 1:
          field1 = reader.read();
        default:
          reader.read();
      }
    }
    return GamePlayerRef(id: field0 as String, name: field1 as String);
  }

  @override
  void write(BinaryWriter writer, GamePlayerRef obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GamePlayerRefAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
