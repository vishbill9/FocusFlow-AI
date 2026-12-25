package com.focusflow.ai.smartspectra

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import androidx.camera.core.Preview
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.focusflow.ai.BuildConfig
import com.presagetech.smartspectra.CameraSelection
import com.presagetech.smartspectra.SmartSpectraConfig
import com.presagetech.smartspectra.SmartSpectraSdk
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch

/**
 * Isolated wrapper around Presage [SmartSpectraSdk.shared].
 *
 * Security & privacy invariants:
 * - Reads API key from BuildConfig (populated via local.properties) or OAuth presage_services.xml.
 * - Sets imageOutputEnabled = false so raw bitmap frames are never forwarded to Flutter or stored.
 * - Requires runtime CAMERA permission before calling sdk.start().
 *
 * VERIFY_ON_SYNC: Confirm whether your installed SmartSpectra SDK version exposes
 * processingStatus / validationStatus / error / metrics as StateFlow or LiveData.
 */
class SmartSpectraBridge(private val context: Context) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private var eventSink: ((Map<String, Any?>) -> Unit)? = null
    private var observerJob: Job? = null
    private var initialized = false
    private var running = false
    private var authMode = "unconfigured"

    private val sdk: SmartSpectraSdk
        get() = SmartSpectraSdk.shared

    fun setEventSink(sink: ((Map<String, Any?>) -> Unit)?) {
        eventSink = sink
    }

    fun getCapabilities(): Map<String, Any?> {
        val hasApiKey = BuildConfig.SMARTSPECTRA_API_KEY.isNotBlank()
        val hasOAuth = hasOAuthConfigResource()
        return hashMapOf(
            "sdkAvailable" to true,
            "configured" to (hasApiKey || hasOAuth),
            "authMode" to when {
                hasApiKey -> "api_key"
                hasOAuth -> "oauth"
                else -> "unconfigured"
            },
            "supportsPulse" to true,
            "supportsBreathing" to true,
            "supportsHrv" to true,
            "minSdk" to 28,
        )
    }

    fun initialize(useOAuth: Boolean): Map<String, Any?> {
        val apiKey = BuildConfig.SMARTSPECTRA_API_KEY
        val hasOAuth = hasOAuthConfigResource()

        authMode = when {
            useOAuth && hasOAuth -> "oauth"
            apiKey.isNotBlank() -> {
                sdk.config.apiKey = apiKey
                "api_key"
            }
            hasOAuth -> "oauth"
            else -> "unconfigured"
        }

        // Request ONLY supported breathing + cardio bundles (never APNEA or INHALE_EXHALE_RATIO).
        sdk.config.requestedMetrics =
            SmartSpectraConfig.breathingMetrics + SmartSpectraConfig.cardioMetrics
        // Disable redundant bitmap frames for performance and privacy.
        sdk.config.imageOutputEnabled = false
        sdk.useCamera(CameraSelection.Front)

        initialized = authMode != "unconfigured"
        attachObservers()

        return hashMapOf(
            "initialized" to initialized,
            "mode" to authMode,
        )
    }

    fun attachPreviewSurfaceProvider(surfaceProvider: Preview.SurfaceProvider?) {
        sdk.config.previewSurfaceProvider = surfaceProvider
    }

    fun startMonitoring(): Boolean {
        if (!hasCameraPermission()) {
            emitError(
                code = "CAMERA_PERMISSION_DENIED",
                message = "Camera permission is required before starting SmartSpectra monitoring.",
                retryable = false,
            )
            return false
        }

        if (!initialized) {
            val initResult = initialize(useOAuth = false)
            if (initResult["initialized"] != true) {
                emitError(
                    code = "UNCONFIGURED_CREDENTIALS",
                    message = "Presage SmartSpectra credentials are missing. Add SMARTSPECTRA_API_KEY to android/local.properties or provide presage_services.xml.",
                    retryable = false,
                )
                return false
            }
        }

        if (running) return true
        running = true
        emitStatus("starting")

        scope.launch {
            try {
                sdk.start()
            } catch (e: Exception) {
                running = false
                emitStatus("error")
                emitError(
                    code = "START_FAILED",
                    message = e.message ?: "Unable to start SmartSpectra SDK.",
                    retryable = true,
                )
            }
        }
        return true
    }

    fun pauseMonitoring(): Boolean {
        return stopMonitoring()
    }

    fun stopMonitoring(): Boolean {
        if (!running) {
            emitStatus("idle")
            return true
        }
        running = false
        emitStatus("stopping")
        scope.launch {
            try {
                sdk.stop()
                emitStatus("idle")
            } catch (e: Exception) {
                emitError(
                    code = "STOP_FAILED",
                    message = e.message ?: "Error while stopping SmartSpectra SDK.",
                    retryable = true,
                )
            }
        }
        return true
    }

    fun dispose() {
        observerJob?.cancel()
        observerJob = null
        if (running) {
            running = false
            scope.launch {
                runCatching { sdk.stop() }
            }
        }
        scope.cancel()
        eventSink = null
    }

    private fun attachObservers() {
        observerJob?.cancel()
        // If your SDK version exposes LiveData instead of Flow, replace collectLatest with observe(lifecycleOwner).
        val owner = context as? LifecycleOwner
        if (owner != null) {
            observerJob = scope.launch {
                launch {
                    runCatching {
                        sdk.processingStatus.collectLatest { status ->
                            emitStatus(status.toString().lowercase())
                        }
                    }
                }
                launch {
                    runCatching {
                        sdk.validationStatus.collectLatest { validation ->
                            val code = validation.toString()
                            emitEvent(
                                hashMapOf(
                                    "type" to "validationStatus",
                                    "code" to code,
                                    "message" to SmartSpectraMetricsMapper.validationHintForCode(code),
                                    "timestamp" to System.currentTimeMillis(),
                                )
                            )
                        }
                    }
                }
                launch {
                    runCatching {
                        sdk.metrics.collectLatest { metrics ->
                            emitEvent(SmartSpectraMetricsMapper.mapMetrics(metrics))
                        }
                    }
                }
                launch {
                    runCatching {
                        sdk.error.collectLatest { err ->
                            emitError(
                                code = err.code.toString(),
                                message = err.message ?: "SmartSpectra error occurred.",
                                retryable = err.retryable,
                            )
                        }
                    }
                }
            }
        }
    }

    private fun hasCameraPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasOAuthConfigResource(): Boolean {
        val resId = context.resources.getIdentifier(
            "presage_services",
            "xml",
            context.packageName
        )
        return resId != 0
    }

    private fun emitStatus(status: String) {
        emitEvent(
            hashMapOf(
                "type" to "processingStatus",
                "status" to status,
                "timestamp" to System.currentTimeMillis(),
            )
        )
    }

    private fun emitError(code: String, message: String, retryable: Boolean) {
        emitEvent(
            hashMapOf(
                "type" to "error",
                "code" to code,
                "message" to message,
                "retryable" to retryable,
                "timestamp" to System.currentTimeMillis(),
            )
        )
    }

    private fun emitEvent(payload: Map<String, Any?>) {
        val sink = eventSink ?: return
        if (Looper.myLooper() == Looper.getMainLooper()) {
            sink(payload)
        } else {
            mainHandler.post { sink(payload) }
        }
    }
}
