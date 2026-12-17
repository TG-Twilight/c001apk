import 'dart:io';

import 'package:flutter/material.dart';

import '../../components/expressive_list_section.dart';
import '../../components/keyboard_scroll_region.dart';
import '../../logic/mcp/mcp_service.dart';

class McpPage extends StatelessWidget {
  const McpPage({super.key});

  Future<void> _editPort(BuildContext context, McpService service) async {
    final form = GlobalKey<FormState>();
    int? port;
    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('监听端口'),
                content: Form(
                    key: form,
                    child: TextFormField(
                        initialValue: '${service.port}',
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          port = int.tryParse(v ?? '', radix: 10);
                          return port == null || port! < 1024 || port! > 65535
                              ? '请输入 1024 至 65535 之间的整数'
                              : null;
                        })),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('取消')),
                  FilledButton(
                      onPressed: () {
                        if (form.currentState!.validate()) {
                          service.configure(newPort: port);
                          Navigator.pop(ctx);
                        }
                      },
                      child: const Text('保存'))
                ]));
  }

  Future<void> _copy(BuildContext context,
      {String? host, bool token = false}) async {
    var message = '已复制，内容含密钥，请勿分享';
    try {
      await McpService.instance.copy(tokenOnly: token, host: host);
    } catch (_) {
      message = '复制失败';
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = McpService.instance;
    return Scaffold(
        appBar: AppBar(title: const Text('MCP 服务')),
        body: SafeArea(
            child: KeyboardScrollRegion(
                child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: ListenableBuilder(
                          listenable: service,
                          builder: (context, _) => _controls(context, service),
                        ))))));
  }

  Widget _controls(BuildContext context, McpService service) {
    final locked = service.running || service.busy;
    return ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ExpressiveListSection(children: [
            SwitchListTile(
                title: const Text('启用 MCP 服务'),
                subtitle: Text(service.error ??
                    (service.running
                        ? '运行中 · ${service.url}'
                        : '允许持有密钥的客户端以当前身份搜索、读取动态、评论、用户和话题。退出应用后停止。')),
                value: service.running,
                onChanged: service.busy ? null : service.enable),
            if (Platform.isIOS)
              const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('仅限本机连接，请保持 c001apk 在前台'),
                  subtitle: Text('切换到其他应用或锁屏后，iOS 可能暂停服务。')),
            ListTile(
                leading: const Icon(Icons.lan_outlined),
                title: const Text('监听端口'),
                subtitle: locked ? const Text('停止服务后可修改') : null,
                trailing: Text('${service.port}'),
                onTap: locked ? null : () => _editPort(context, service)),
            if (Platform.isAndroid)
              SwitchListTile(
                  title: const Text('允许局域网连接'),
                  subtitle: const Text('仅在可信网络开启。HTTP 明文传输密钥和内容，网络切换后请重新检查地址。'),
                  value: service.lan,
                  onChanged:
                      locked ? null : (v) => service.configure(allowLan: v)),
          ]),
          if (service.running) ...[
            const SizedBox(height: 16),
            ExpressiveListSection(children: [
              ListTile(
                  leading: const Icon(Icons.copy_outlined),
                  title: const Text('复制连接配置'),
                  subtitle: const Text('本机 · Streamable HTTP · 包含密钥'),
                  onTap: () => _copy(context)),
              if (service.lan)
                for (final host in service.addresses)
                  ListTile(
                      leading: const Icon(Icons.wifi),
                      title: const Text('复制局域网配置'),
                      subtitle: Text('http://$host:${service.port}/mcp'),
                      onTap: () => _copy(context, host: host)),
              ListTile(
                  leading: const Icon(Icons.key_outlined),
                  title: const Text('复制密钥'),
                  subtitle: const Text('用于 Bearer 认证，请勿分享'),
                  onTap: () => _copy(context, token: true)),
              ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('重置密钥'),
                  onTap: () async {
                    final reset = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                                title: const Text('重置密钥？'),
                                content: const Text('原密钥立即失效，所有客户端都需要重新配置。'),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('取消')),
                                  FilledButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: const Text('重置'))
                                ]));
                    if (reset == true) await service.rotate();
                  }),
            ])
          ],
          const SizedBox(height: 16),
          ExpressiveListSection(children: [
            ListTile(
                title: const Text('调用记录'),
                subtitle: Text(service.history.isEmpty
                    ? '暂无记录'
                    : '仅保留本次运行的最近 30 条，不保存查询内容'),
                trailing: service.history.isEmpty
                    ? null
                    : TextButton(
                        onPressed: service.clear, child: const Text('清空'))),
            for (final entry in service.history)
              ListTile(dense: true, title: Text(entry))
          ])
        ]);
  }
}
