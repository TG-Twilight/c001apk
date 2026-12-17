import '../utils/storage_util.dart';

/// Locally ignored app updates (#55): package name → ignored version code,
/// or [always] when every future update is ignored. Nothing is uploaded.
class AppUpdateIgnore {
  static const always = -1;

  static Map<String, int> get _entries =>
      Map<String, int>.from(GStorage.settings
          .get(SettingsBoxKey.ignoredAppUpdates, defaultValue: const {}));

  static bool contains(String? packageName, int? versionCode) {
    final ignored = _entries[packageName];
    if (ignored == null) return false;
    // A version newer than the ignored one is offered again.
    return ignored == always || (versionCode ?? 0) <= ignored;
  }

  static Future<void> ignore(String packageName, int versionCode) =>
      GStorage.settings.put(SettingsBoxKey.ignoredAppUpdates,
          _entries..[packageName] = versionCode);

  static Future<void> restore(String packageName) => GStorage.settings
      .put(SettingsBoxKey.ignoredAppUpdates, _entries..remove(packageName));
}
