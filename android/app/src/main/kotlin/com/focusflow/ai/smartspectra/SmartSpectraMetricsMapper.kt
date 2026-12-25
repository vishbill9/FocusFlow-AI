package com.focusflow.ai.smartspectra

import com.presagetech.smartspectra.Metrics

/**
 * Maps official Presage SmartSpectra [Metrics] payloads into Flutter-safe maps.
 *
 * IMPORTANT:
 * - Event-driven lists (pulseRateList, rateList) may be empty/null between updates.
 *   We intentionally return nulls ONLY when no new sample exists, and the Dart
 *   repository retains the last valid timestamped reading rather than clearing UI.
 * - VERIFY_ON_SYNC: Confirm exact protobuf getter names (value, confidence,
 *   timestamp, stable) against your synced `com.presagetech:smartspectra` version.
 */
object SmartSpectraMetricsMapper {

    fun mapMetrics(
        metrics: Metrics,
        nowMillis: Long = System.currentTimeMillis()
    ): Map<String, Any?> {
        val latestPulse = metrics.cardio?.pulseRateList?.lastOrNull()
        val latestBreathing = metrics.breathing?.rateList?.lastOrNull()
        val latestHrv = metrics.cardio?.hrvList?.lastOrNull()

        return hashMapOf(
            "type" to "metrics",
            "pulse" to latestPulse?.value?.toDouble(),
            "pulseConfidence" to latestPulse?.confidence?.toDouble(),
            "pulseStable" to latestPulse?.stable,
            "breathingRate" to latestBreathing?.value?.toDouble(),
            "breathingConfidence" to latestBreathing?.confidence?.toDouble(),
            "breathingStable" to latestBreathing?.stable,
            "hrvRmssd" to latestHrv?.rmssd,
            "hrvSdnn" to latestHrv?.sdnn,
            "hrvMeanNn" to latestHrv?.meanNn,
            "hrvBaevsky" to latestHrv?.baevsky,
            "hrvConfidence" to latestHrv?.confidence?.toDouble(),
            "hrvStable" to latestHrv?.stable,
            "timestamp" to (latestPulse?.timestamp ?: latestBreathing?.timestamp ?: latestHrv?.timestamp ?: nowMillis),
        )
    }

    fun validationHintForCode(code: String): String {
        return when (code) {
            "kOk", "OK" -> "Position looks good — hold steady."
            "kNoFaceFound", "NO_FACE_FOUND" -> "No face detected. Center your face in the frame."
            "kMultipleFacesFound", "MULTIPLE_FACES_FOUND" -> "Multiple faces detected. Keep only one person in view."
            "kFaceNotCentered", "FACE_NOT_CENTERED" -> "Center your face inside the oval guide."
            "kFaceSizeOutOfRange", "FACE_SIZE_OUT_OF_RANGE" -> "Adjust your distance so your face fills the guide."
            "kTooDark", "TOO_DARK" -> "Lighting is too low. Face a brighter, even light source."
            "kTooBright", "TOO_BRIGHT" -> "Lighting is too bright. Avoid harsh backlighting or glare."
            else -> "Adjust lighting and keep your face and upper chest visible."
        }
    }
}
