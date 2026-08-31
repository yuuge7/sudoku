import '../hive_boxes.dart';
import '../models/app_settings.dart';

class SettingsRepository {
  static const String _key = 'settings';

  AppSettings load() => AppSettings.fromJson(
    HiveBoxes.box(HiveBoxes.settings).get(_key) as Map<dynamic, dynamic>?,
  );

  Future<void> save(AppSettings settings) =>
      HiveBoxes.box(HiveBoxes.settings).put(_key, settings.toJson());
}
