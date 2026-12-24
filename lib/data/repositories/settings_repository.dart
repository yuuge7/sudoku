import '../hive_boxes.dart';
import '../models/app_settings.dart';
import '../models/json_read.dart';

class SettingsRepository {
  static const String _key = 'settings';

  AppSettings load() => AppSettings.fromJson(
    readMap(HiveBoxes.box(HiveBoxes.settings).get(_key)),
  );

  Future<void> save(AppSettings settings) =>
      HiveBoxes.box(HiveBoxes.settings).put(_key, settings.toJson());
}
