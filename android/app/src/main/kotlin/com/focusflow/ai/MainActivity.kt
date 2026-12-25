package com.focusflow.ai

import com.focusflow.ai.smartspectra.SmartSpectraBridge
import com.focusflow.ai.smartspectra.SmartSpectraChannelHandler
import com.focusflow.ai.smartspectra.SmartSpectraPreviewFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var bridge: SmartSpectraBridge? = null
    private var channelHandler: SmartSpectraChannelHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val smartSpectraBridge = SmartSpectraBridge(this)
        bridge = smartSpectraBridge

        val handler = SmartSpectraChannelHandler(smartSpectraBridge)
        channelHandler = handler
        handler.register(flutterEngine.dartExecutor.binaryMessenger)

        flutterEngine.platformViewsController.registry.registerViewFactory(
            SmartSpectraPreviewFactory.VIEW_TYPE,
            SmartSpectraPreviewFactory(smartSpectraBridge)
        )
    }

    override fun onPause() {
        super.onPause()
        bridge?.pauseMonitoring()
    }

    override fun onDestroy() {
        channelHandler?.unregister()
        bridge?.dispose()
        channelHandler = null
        bridge = null
        super.onDestroy()
    }
}
