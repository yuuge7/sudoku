import 'package:hive_ce_flutter/hive_flutter.dart';

/// Hive setup.
///
/// Five small boxes of plain JSON maps — no generated adapters, so there is no
/// build_runner step and a model change can never make an old save unreadable.
class HiveBoxes {
  HiveBoxes._();

  static const String game = 'game';
  static const String stats = 'stats';
  static const String daily = 'daily';
  static const String settings = 'settings';
  static const String activity = 'activity';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox<dynamic>(game),
      Hive.openBox<dynamic>(stats),
      Hive.openBox<dynamic>(daily),
      Hive.openBox<dynamic>(settings),
      Hive.openBox<dynamic>(activity),
    ]);
  }

  static Box<dynamic> box(String name) => Hive.box<dynamic>(name);
}
