/// Forgiving readers for stored JSON.
///
/// Everything in Hive can also arrive through a backup file, which is meant to
/// be editable by hand. A plain `as int?` throws on the wrong type, and because
/// these models load at startup, one bad field would crash the app on every
/// launch. A bad field falls back to its default instead.
library;

int readInt(Object? value, [int fallback = 0]) => switch (value) {
  int() => value,
  double() when value.isFinite => value.toInt(),
  _ => fallback,
};

/// Like [readInt], for quantities that are never negative.
int readCount(Object? value, [int fallback = 0]) {
  final read = readInt(value, fallback);
  return read < 0 ? fallback : read;
}

bool readBool(Object? value, bool fallback) => value is bool ? value : fallback;

String? readString(Object? value) => value is String ? value : null;

Map<dynamic, dynamic>? readMap(Object? value) => value is Map ? value : null;

final _dayKey = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Whether [key] is a real calendar day written as `yyyy-MM-dd`.
bool isDayKey(String key) {
  final match = _dayKey.firstMatch(key);
  if (match == null) return false;
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  // UTC has no missing hours, and an impossible date rolls over to another.
  final date = DateTime.utc(int.parse(match[1]!), month, day);
  return date.month == month && date.day == day;
}
