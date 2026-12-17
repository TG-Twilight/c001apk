package app.awavenue.mcp

import android.content.Intent
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel

class McpPlugin : FlutterPlugin {
    private lateinit var channel: MethodChannel

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "app.awavenue.c001apk/mcp")
        channel.setMethodCallHandler { call, result ->
            val service = Intent(context, McpService::class.java)
            when (call.method) {
                "start" -> {
                    if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(service)
                    else context.startService(service)
                }
                "stop" -> context.stopService(service)
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        val context = binding.applicationContext
        context.stopService(Intent(context, McpService::class.java))
    }
}
