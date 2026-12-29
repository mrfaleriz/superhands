package com.superhands.mobile

import android.content.Context
import android.graphics.Bitmap
import android.os.SystemClock
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult

import java.util.concurrent.ConcurrentHashMap

/**
 * Wraps MediaPipe HandLandmarker in LIVE_STREAM mode for single-hand tracking.
 * Attempts GPU acceleration first and falls back to CPU on incompatible devices.
 */
class HandLandmarkerEngine(
    private val context: Context,
    private val onResult: (
        result: HandLandmarkerResult,
        frameWidth: Int,
        frameHeight: Int,
        delegateName: String,
    ) -> Unit,
    private val onError: (String) -> Unit,
) {
    @Volatile
    private var landmarker: HandLandmarker? = null

    @Volatile
    private var activeDelegate: String = "CPU"

    @Volatile
    private var lastTimestampMs: Long = 0L

    private val frameSizes = ConcurrentHashMap<Long, Pair<Int, Int>>()

    @Synchronized
    fun initialize() {
        if (landmarker != null) {
            return
        }
        try {
            landmarker = createLandmarker(Delegate.GPU)
            activeDelegate = "GPU"
        } catch (_: Throwable) {
            try {
                landmarker = createLandmarker(Delegate.CPU)
                activeDelegate = "CPU"
            } catch (cpuError: Throwable) {
                activeDelegate = "CPU"
                onError("Could not start hand tracker: ${cpuError.message ?: "unknown error"}")
            }
        }
    }

    private fun createLandmarker(delegate: Delegate): HandLandmarker {
        val baseOptions = BaseOptions.builder()
            .setModelAssetPath(MODEL_ASSET_PATH)
            .setDelegate(delegate)
            .build()

        val options = HandLandmarker.HandLandmarkerOptions.builder()
            .setBaseOptions(baseOptions)
            .setRunningMode(RunningMode.LIVE_STREAM)
            .setNumHands(1)
            .setMinHandDetectionConfidence(0.5f)
            .setMinHandPresenceConfidence(0.5f)
            .setMinTrackingConfidence(0.5f)
            .setResultListener { result, inputImage ->
                val size = frameSizes.remove(result.timestampMs())
                    ?: Pair(inputImage.width, inputImage.height)
                if (frameSizes.size > 16) {
                    frameSizes.clear()
                }
                onResult(result, size.first, size.second, activeDelegate)
            }
            .setErrorListener { error ->
                onError(error.message ?: "Hand tracking error")
            }
            .build()

        return HandLandmarker.createFromOptions(context, options)
    }

    fun detectAsync(bitmap: Bitmap) {
        val current = landmarker ?: return

        val now = SystemClock.uptimeMillis()
        val timestampMs = if (now > lastTimestampMs) now else lastTimestampMs + 1L
        lastTimestampMs = timestampMs
        frameSizes[timestampMs] = Pair(bitmap.width, bitmap.height)

        val mpImage = BitmapImageBuilder(bitmap).build()
        try {
            current.detectAsync(mpImage, timestampMs)
        } catch (error: Throwable) {
            frameSizes.remove(timestampMs)
            onError(error.message ?: "Frame detection failed")
        }
    }

    @Synchronized
    fun close() {
        frameSizes.clear()
        try {
            landmarker?.close()
        } catch (_: Throwable) {
            // Safe cleanup during shutdown.
        } finally {
            landmarker = null
        }
    }

    companion object {
        private const val MODEL_ASSET_PATH = "hand_landmarker.task"
    }
}
