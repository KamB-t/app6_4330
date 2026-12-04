import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Keeps the downloaded recipe list on the phone, so the app doesn't make
/// about 45 requests to TheMealDB on every launch.
///
/// It is stored in the app's cache folder (on Android, `Directory.systemTemp`
/// is that folder), which Android may clear at any time. That only means the
/// list is downloaded again. The raw API records are saved, not [Recipe]s, so
/// changes to how they are parsed apply to old caches too.
class CatalogCache {
  /// How long a saved list is used without checking the API again.
  static const maxAge = Duration(days: 7);

  static const _version = 1;

  static File get _file =>
      File('${Directory.systemTemp.path}/project6_meal_catalog.json');

  /// The saved records, or null if there is no cache or it is older than
  /// [maxAge]. With [allowStale] an old cache is returned too (used when the
  /// phone is offline and the API can't be reached).
  static Future<List<Map<String, dynamic>>?> load({
    bool allowStale = false,
    DateTime? now,
  }) async {
    try {
      final file = _file;
      if (!await file.exists()) return null;
      final data = jsonDecode(await file.readAsString());
      if (data is! Map || data['version'] != _version) return null;
      final saved = DateTime.fromMillisecondsSinceEpoch(data['savedAt'] as int);
      final age = (now ?? DateTime.now()).difference(saved);
      if (!allowStale && age > maxAge) return null;
      final meals = data['meals'];
      if (meals is! List) return null;
      final out = <Map<String, dynamic>>[
        for (final m in meals)
          if (m is Map<String, dynamic>) m,
      ];
      return out.isEmpty ? null : out;
    } catch (e) {
      debugPrint('Recipe cache could not be read: $e');
      return null; // a broken cache is the same as no cache
    }
  }

  /// Saves [meals]. Never throws: failing to cache must not break the app.
  static Future<void> save(
    Iterable<Map<String, dynamic>> meals, {
    DateTime? now,
  }) async {
    try {
      final file = _file;
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode({
        'version': _version,
        'savedAt': (now ?? DateTime.now()).millisecondsSinceEpoch,
        'meals': meals.toList(),
      }));
      await tmp.rename(file.path); // so a half-written file is never read
    } catch (e) {
      debugPrint('Recipe cache could not be saved: $e');
    }
  }

  static Future<void> clear() async {
    try {
      if (await _file.exists()) await _file.delete();
    } catch (_) {}
  }
}
