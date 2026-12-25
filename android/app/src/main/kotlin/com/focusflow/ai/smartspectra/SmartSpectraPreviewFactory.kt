package com.focusflow.ai.smartspectra

import android.content.Context
import android.view.View
import androidx.camera.view.PreviewView
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import io.flutter.plugin.common.StandardMessageCodec

/**
 * Exposes native AndroidX CameraX [PreviewView] to Flutter and attaches its
 * surfaceProvider directly to Presage SmartSpectraSdk.shared.config.previewSurfaceProvider.
 */
class SmartSpectraPreviewFactory(
    private val bridge: SmartSpectraBridge
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    companion object {
        const val VIEW_TYPE = "com.focusflow.ai/smartspectra/preview"
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return SmartSpectraPreviewView(context, bridge)
    }
}

private class SmartSpectraPreviewView(
    context: Context,
    private val bridge: SmartSpectraBridge
) : PlatformView {

    private val previewView = PreviewView(context).apply {
        scaleType = PreviewView.ScaleType.FILL_CENTER
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
    }

    init {
        bridge.attachPreviewSurfaceProvider(previewView.surfaceProvider)
    }

    override fun getView(): View = previewView

    override fun dispose() {
        bridge.attachPreviewSurfaceProvider(null)
    }
}
