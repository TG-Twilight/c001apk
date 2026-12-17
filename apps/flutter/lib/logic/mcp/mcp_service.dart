import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../utils/storage_util.dart';
import 'coolapk_reader.dart';
import 'mcp_server.dart';

class McpService extends ChangeNotifier {
  static final instance = McpService._();
  McpService._();
  static const _channel = MethodChannel('app.awavenue.c001apk/mcp');
  static bool supportsPlatform(String os) =>
      const {'android', 'windows', 'linux', 'ios'}.contains(os);
  static bool get supported => supportsPlatform(Platform.operatingSystem);
  final _settings = GStorage.settings;
  McpServer? _server;
  bool get running => _server != null;
  bool busy = false;
  String? error;
  int get port => _settings.get('mcpPort', defaultValue: 18765);
  bool get lan => Platform.isAndroid && _settings.get('mcpLan') == true;
  String get url => 'http://127.0.0.1:$port/mcp';
  String get _token => _settings.get('mcpToken');
  final history = <String>[];
  List<String> addresses = [];

  Future<void> restore() async {
    if (_settings.get('mcpEnabled') == true) await enable(true);
  }

  Future<void> enable(bool value) async {
    if (busy || running == value) return;
    busy = true;
    error = null;
    notifyListeners();
    McpServer? candidate;
    try {
      if (value) {
        if (port < 1024 || port > 65535) throw const SocketException('端口无效');
        if (_settings.get('mcpToken') == null) await rotate();
        candidate = McpServer(readCoolapk, token: _token, onCall: (name, ok) {
          final time = DateTime.now().toString().substring(11, 19);
          history.insert(0, '$time   $name   ${ok ? '成功' : '失败'}');
          if (history.length > 30) history.removeLast();
          notifyListeners();
        });
        if (lan) {
          addresses = [
            for (final nic
                in await NetworkInterface.list(type: InternetAddressType.IPv4))
              for (final a in nic.addresses)
                if (privateAddress(a.address)) a.address
          ];
        }
        await candidate.start(port, lan: lan);
        if (Platform.isAndroid) await _channel.invokeMethod('start');
        _server = candidate;
      } else {
        await _server?.stop();
        _server = null;
        if (Platform.isAndroid) await _channel.invokeMethod('stop');
      }
      await _settings.put('mcpEnabled', value);
    } catch (e) {
      await candidate?.stop();
      _server = null;
      try {
        await _settings.put('mcpEnabled', false);
      } catch (_) {
        // The box itself may be unavailable. The socket is already closed.
      }
      if (Platform.isAndroid) {
        try {
          await _channel.invokeMethod('stop');
        } catch (_) {}
      }
      error = e is SocketException ? '无法监听端口，请更换端口后重试' : '服务设置失败，请重新打开应用后重试';
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> configure({int? newPort, bool? allowLan}) async {
    if (running || busy) return;
    if (newPort != null && newPort >= 1024 && newPort <= 65535) {
      await _settings.put('mcpPort', newPort);
    }
    if (allowLan != null && Platform.isAndroid) {
      await _settings.put('mcpLan', allowLan);
    }
    error = null;
    notifyListeners();
  }

  Future<void> rotate() async {
    final random = Random.secure();
    final value = base64Url
        .encode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    await _settings.put('mcpToken', value);
    _server?.token = value;
  }

  Future<void> copy({bool tokenOnly = false, String? host}) async {
    if (!running) return;
    final config = {
      'mcpServers': {
        'c001apk': {
          'type': 'http',
          'url': host == null ? url : 'http://$host:$port/mcp',
          'headers': {'Authorization': 'Bearer $_token'}
        }
      }
    };
    await Clipboard.setData(ClipboardData(
        text: tokenOnly
            ? _token
            : const JsonEncoder.withIndent('  ').convert(config)));
  }

  void clear() {
    history.clear();
    notifyListeners();
  }
}
