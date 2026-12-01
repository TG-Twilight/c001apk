import 'dart:io';

import 'package:c001apk_flutter/utils/storage_util.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory directory;
  late Box<dynamic> box;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('fresh-install-');
    Hive.init(directory.path);
    box = await Hive.openBox('settings');
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('new Windows installs start without liquid glass', () {
    GStorage.applyFreshInstallDefaults(box, windows: true);
    expect(box.get(SettingsBoxKey.liquidGlass), isFalse);
  });

  test('other platforms keep the glass default', () {
    GStorage.applyFreshInstallDefaults(box, windows: false);
    expect(box.containsKey(SettingsBoxKey.liquidGlass), isFalse);
  });

  test('a saved glass preference is never overwritten', () {
    box.put(SettingsBoxKey.liquidGlass, true);
    GStorage.applyFreshInstallDefaults(box, windows: true);
    expect(box.get(SettingsBoxKey.liquidGlass), isTrue);
  });
}
