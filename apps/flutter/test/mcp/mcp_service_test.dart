import 'dart:convert';
import 'dart:io';

import 'package:c001apk_flutter/logic/mcp/mcp_service.dart';
import 'package:c001apk_flutter/utils/storage_util.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('MCP is available on the four release platforms', () {
    for (final os in ['android', 'windows', 'linux', 'ios']) {
      expect(McpService.supportsPlatform(os), isTrue, reason: os);
    }
    expect(McpService.supportsPlatform('macos'), isFalse);
    expect(McpService.supportsPlatform('unknown'), isFalse);
  });
  test(
      'disabled by default, port conflict, clipboard config, key rotation and shutdown',
      () async {
    GStorage.settings = await Hive.openBox('settings', bytes: Uint8List(0));
    final service = McpService.instance;
    await service.restore();
    expect(service.running, false);
    await service.configure(allowLan: true);
    expect(GStorage.settings.containsKey('mcpLan'), isFalse);
    await GStorage.settings.put('mcpLan', true);
    expect(service.lan, isFalse);
    final occupied = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    await service.configure(newPort: occupied.port);
    await service.enable(true);
    expect(service.running, false);
    expect(service.error, isNotNull);
    await occupied.close();
    await service.enable(true);
    addTearDown(() => service.enable(false));
    expect(service.running, true);
    expect(service.lan, false);
    String? clipboard;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = call.arguments['text'];
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await service.copy();
    final config = jsonDecode(clipboard!)['mcpServers']['c001apk'];
    expect(config['url'], service.url);
    expect(config['type'], 'http');
    final old = config['headers']['Authorization'];
    await service.copy(tokenOnly: true);
    expect(old == 'Bearer $clipboard', true);
    await service.rotate();
    await service.copy(tokenOnly: true);
    expect(old == 'Bearer $clipboard', false);
    await service.enable(false);
    await service.restore();
    expect(service.running, false);
    final socket =
        await ServerSocket.bind(InternetAddress.loopbackIPv4, service.port);
    await socket.close();
  });
}
