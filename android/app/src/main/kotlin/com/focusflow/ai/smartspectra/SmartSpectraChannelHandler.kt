package com.focusflow.ai.smartspectra

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Registers Flutter MethodChannel and EventChannel endpoints for SmartSpectra.
 */
class SmartSpectraChannelHandler(
    private val bridge: SmartSpectraBridge
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "com.focusflow.ai/smartspectra/methods"
        const val EVENT_CHANNEL = "com.focusflow.ai/smartspectra/events"
    }

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null

    fun register(messenger: BinaryMessenger) {
        methodChannel = MethodChannel(messenger, METHOD_CHANNEL).also {
            it.setMethodCallHandler(this)
        }
        eventChannel = EventChannel(messenger, EVENT_CHANNEL).also {
            it.setStreamHandler(this)
        }
    }

    fun unregister() {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        bridge.setEventSink(null)
        methodChannel = null
        eventChannel = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getCapabilities" -> result.success(bridge.getCapabilities())
            "initialize" -> {
                val useOAuth = call.argument<Boolean>("useOAuth") ?: false
                result.success(bridge.initialize(useOAuth))
            }
            "startMonitoring" -> result.success(bridge.startMonitoring())
            "pauseMonitoring" -> result.success(bridge.pauseMonitoring())
            "stopMonitoring" -> result.success(bridge.stopMonitoring())
            "dispose" -> {
                bridge.stopMonitoring()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        bridge.setEventSink { payload ->
            events?.success(payload)
        }
    }

    override fun onCancel(arguments: Any?) {
        bridge.setEventSink(null)
    }
}
