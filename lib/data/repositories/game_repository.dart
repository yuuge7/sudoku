import '../hive_boxes.dart';
import '../models/game_snapshot.dart';
import '../models/json_read.dart';

/// Holds the single game in progress. Written after every move, so a kill from
/// the task switcher costs nothing.
class GameRepository {
  static const String _currentKey = 'current';

  GameSnapshot? load() => GameSnapshot.fromJson(
    readMap(HiveBoxes.box(HiveBoxes.game).get(_currentKey)),
  );

  Future<void> save(GameSnapshot snapshot) =>
      HiveBoxes.box(HiveBoxes.game).put(_currentKey, snapshot.toJson());

  Future<void> clear() => HiveBoxes.box(HiveBoxes.game).delete(_currentKey);

  bool get hasSaved => load() != null;
}
