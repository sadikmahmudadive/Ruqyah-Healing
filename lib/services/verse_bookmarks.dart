import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Verses the user bookmarked in the reader, by [Ayah.ref] ("2:255",
/// "Sahih Muslim 2186"), oldest first. Kept on the phone.
class VerseBookmarks {
  static const String _key = 'bookmarked_verses';

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_key) ?? const [];
    } catch (e) {
      debugPrint('Could not read verse bookmarks: $e');
      return const [];
    }
  }

  /// Adds [ref] if absent, else removes it. Returns whether it is now
  /// bookmarked.
  static Future<bool> toggle(String ref) async {
    final prefs = await SharedPreferences.getInstance();
    final refs = [...?prefs.getStringList(_key)];
    final added = !refs.remove(ref);
    if (added) refs.add(ref);
    await prefs.setStringList(_key, refs);
    return added;
  }
}
