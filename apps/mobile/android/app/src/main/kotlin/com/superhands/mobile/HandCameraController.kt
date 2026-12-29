package com.superhands.mobile

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Size
import android.view.Surface
import android.view.WindowManager
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarkerResult
import io.flutter.plugin.common.EventChannel
import java.nio.ByteBuffer
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.max

/**
 * Owns CameraX Preview + ImageAnalysis lifecycle and streams normalized single-hand
 * landmarks, low-light hints, and debug FPS to Flutter via [EventChannel].
 */
class HandCameraController(
    private val context: Context,
) : LifecycleOwner {
    private val lifecycleRegistry = LifecycleRegistry(this)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val analysisExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    private var previewView: PreviewView? = null
    private var cameraProvider: ProcessCameraProvider? = null
    private var previewUseCase: Preview? = null
    private var analysisUseCase: ImageAnalysis? = null
    private var eventSink: EventChannel.EventSink? = null

    @Volatile
    private var isFrontCamera: Boolean = true

    @Volatile
    private var isStarted: Boolean = false

    @Volatile
    private var smoothedFps: Double = 0.0

    @Volatile
    private var lastFrameTimestampMs: Long = 0L

    @Volatile
    private var lowLightActive: Boolean = false

    @Volatile
    private var lastRotationDegrees: Int = 0

    private var sourceBitmap: Bitmap? = null
    private var rowBuffer: ByteArray = ByteArray(0)

    private val engine = HandLandmarkerEngine(
        context = context,
        onResult = ::handleLandmarkerResult,
        onError = ::emitError,
    )

    private val displayManager =
        context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) = Unit
        override fun onDisplayRemoved(displayId: Int) = Unit
        override fun onDisplayChanged(displayId: Int) {
            updateTargetRotation()
        }
    }

    init {
        lifecycleRegistry.currentState = Lifecycle.State.CREATED
        displayManager.registerDisplayListener(displayListener, mainHandler)
    }

    override val lifecycle: Lifecycle
        get() = lifecycleRegistry

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun attachPreviewView(view: PreviewView) {
        previewView = view
        if (isStarted) {
            bindCameraUseCases()
        }
    }

    fun detachPreviewView(view: PreviewView) {
        if (previewView === view) {
            previewView = null
        }
    }

    fun start(frontCamera: Boolean) {
        isFrontCamera = frontCamera
        isStarted = true
        mainHandler.post {
            if (lifecycleRegistry.currentState == Lifecycle.State.DESTROYED) {
                return@post
            }
            lifecycleRegistry.currentState = Lifecycle.State.RESUMED
            analysisExecutor.execute {
                engine.initialize()
            }
            bindCameraUseCases()
        }
    }

    fun stop() {
        isStarted = false
        mainHandler.post {
            try {
                cameraProvider?.unbindAll()
            } catch (_: Throwable) {
                // Safe teardown if provider was already released.
            }
            if (lifecycleRegistry.currentState.isAtLeast(Lifecycle.State.STARTED)) {
                lifecycleRegistry.currentState = Lifecycle.State.CREATED
            }
            lastFrameTimestampMs = 0L
            smoothedFps = 0.0
        }
    }

    fun switchCamera(frontCamera: Boolean) {
        isFrontCamera = frontCamera
        if (isStarted) {
            mainHandler.post {
                bindCameraUseCases()
            }
        }
    }

    fun dispose() {
        isStarted = false
        displayManager.unregisterDisplayListener(displayListener)
        mainHandler.post {
            try {
                cameraProvider?.unbindAll()
            } catch (_: Throwable) {
                // Safe shutdown.
            }
            lifecycleRegistry.currentState = Lifecycle.State.DESTROYED
            previewView = null
        }
        analysisExecutor.execute {
            engine.close()
            sourceBitmap?.recycle()
            sourceBitmap = null
        }
        analysisExecutor.shutdown()
    }

    private fun currentDisplayRotation(): Int {
        val windowManager =
            context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        @Suppress("DEPRECATION")
        return windowManager.defaultDisplay?.rotation ?: Surface.ROTATION_0
    }

    private fun updateTargetRotation() {
        val rotation = currentDisplayRotation()
        previewUseCase?.targetRotation = rotation
        analysisUseCase?.targetRotation = rotation
    }

    private fun bindCameraUseCases() {
        val view = previewView ?: return
        val providerFuture = ProcessCameraProvider.getInstance(context)
        providerFuture.addListener(
            {
                if (!isStarted || lifecycleRegistry.currentState == Lifecycle.State.DESTROYED) {
                    return@addListener
                }
                try {
                    val provider = providerFuture.get()
                    cameraProvider = provider
                    provider.unbindAll()

                    val rotation = currentDisplayRotation()
                    val resolutionSelector = ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(640, 480),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()

                    val preview = Preview.Builder()
                        .setTargetRotation(rotation)
                        .build()
                        .also { it.setSurfaceProvider(view.surfaceProvider) }

                    val analysis = ImageAnalysis.Builder()
                        .setTargetRotation(rotation)
                        .setResolutionSelector(resolutionSelector)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                        .build()
                        .also { it.setAnalyzer(analysisExecutor, ::analyzeImageProxy) }

                    val desiredSelector = if (isFrontCamera) {
                        CameraSelector.DEFAULT_FRONT_CAMERA
                    } else {
                        CameraSelector.DEFAULT_BACK_CAMERA
                    }
                    val selector = if (provider.hasCamera(desiredSelector)) {
                        desiredSelector
                    } else {
                        CameraSelector.DEFAULT_BACK_CAMERA
                    }

                    previewUseCase = preview
                    analysisUseCase = analysis
                    provider.bindToLifecycle(this, selector, preview, analysis)
                } catch (error: Throwable) {
                    emitError("Camera failed to start: ${error.message ?: "unknown error"}")
                }
            },
            ContextCompat.getMainExecutor(context),
        )
    }

    private fun analyzeImageProxy(imageProxy: ImageProxy) {
        try {
            if (!isStarted) {
                return
            }
            val nowMs = SystemClock.uptimeMillis()
            val prevMs = lastFrameTimestampMs
            if (prevMs > 0L) {
                val deltaMs = max(1L, nowMs - prevMs)
                val instantFps = 1000.0 / deltaMs.toDouble()
                smoothedFps = if (smoothedFps == 0.0) {
                    instantFps
                } else {
                    (smoothedFps * 0.8) + (instantFps * 0.2)
                }
            }
            lastFrameTimestampMs = nowMs

            val plane = imageProxy.planes[0]
            val buffer = plane.buffer
            val width = imageProxy.width
            val height = imageProxy.height
            val rowStride = plane.rowStride
            val pixelStride = plane.pixelStride

            updateLowLightHint(buffer, width, height, rowStride, pixelStride)

            val bitmap = copyRgbaToBitmap(buffer, width, height, rowStride, pixelStride)
            val rotationDegrees = imageProxy.imageInfo.rotationDegrees
            lastRotationDegrees = rotationDegrees

            val matrix = Matrix().apply {
                if (rotationDegrees != 0) {
                    postRotate(rotationDegrees.toFloat())
                }
                // Mirror front-camera frames after upright rotation to match PreviewView.
                if (isFrontCamera) {
                    postScale(-1f, 1f)
                }
            }

            val transformed = Bitmap.createBitmap(
                bitmap,
                0,
                0,
                bitmap.width,
                bitmap.height,
                matrix,
                false,
            )
            // Never share the mutable reusable source bitmap with async MediaPipe reads.
            val frameForDetector = if (transformed === bitmap) {
                bitmap.copy(Bitmap.Config.ARGB_8888, false)
            } else {
                transformed
            }
            engine.detectAsync(frameForDetector)
        } catch (error: Throwable) {
            emitError("Frame analysis failed: ${error.message ?: "unknown error"}")
        } finally {
            imageProxy.close()
        }
    }

    private fun copyRgbaToBitmap(
        buffer: ByteBuffer,
        width: Int,
        height: Int,
        rowStride: Int,
        pixelStride: Int,
    ): Bitmap {
        var reusable = sourceBitmap
        if (reusable == null || reusable.width != width || reusable.height != height) {
            reusable?.recycle()
            reusable = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            sourceBitmap = reusable
        }

        buffer.rewind()
        val expectedRowBytes = width * pixelStride
        if (rowStride == expectedRowBytes && pixelStride == 4) {
            reusable.copyPixelsFromBuffer(buffer)
            return reusable
        }

        val needed = width * height * 4
        if (rowBuffer.size != needed) {
            rowBuffer = ByteArray(needed)
        }
        val rowData = ByteArray(rowStride)
        var dstOffset = 0
        for (y in 0 until height) {
            val remaining = buffer.remaining()
            val toRead = minOf(rowStride, remaining)
            buffer.get(rowData, 0, toRead)
            for (x in 0 until width) {
                val src = x * pixelStride
                if (src + 3 < toRead) {
                    rowBuffer[dstOffset++] = rowData[src]
                    rowBuffer[dstOffset++] = rowData[src + 1]
                    rowBuffer[dstOffset++] = rowData[src + 2]
                    rowBuffer[dstOffset++] = rowData[src + 3]
                }
            }
        }
        reusable.copyPixelsFromBuffer(ByteBuffer.wrap(rowBuffer))
        return reusable
    }

    private fun updateLowLightHint(
        buffer: ByteBuffer,
        width: Int,
        height: Int,
        rowStride: Int,
        pixelStride: Int,
    ) {
        val stepX = max(1, width / 24)
        val stepY = max(1, height / 24)
        var totalLuma = 0.0
        var samples = 0
        val limit = buffer.limit()

        var y = 0
        while (y < height) {
            var x = 0
            while (x < width) {
                val idx = y * rowStride + x * pixelStride
                if (idx + 2 < limit) {
                    val r = buffer.get(idx).toInt() and 0xFF
                    val g = buffer.get(idx + 1).toInt() and 0xFF
                    val b = buffer.get(idx + 2).toInt() and 0xFF
                    totalLuma += (0.299 * r) + (0.587 * g) + (0.114 * b)
                    samples++
                }
                x += stepX
            }
            y += stepY
        }

        if (samples == 0) {
            return
        }
        val avgLuma = totalLuma / samples
        lowLightActive = if (lowLightActive) {
            avgLuma < LOW_LIGHT_EXIT_THRESHOLD
        } else {
            avgLuma < LOW_LIGHT_ENTER_THRESHOLD
        }
    }

    private fun handleLandmarkerResult(
        result: HandLandmarkerResult,
        frameWidth: Int,
        frameHeight: Int,
        delegateName: String,
    ) {
        val hands = result.landmarks()
        val points = if (hands.isNotEmpty()) {
            hands[0].map { lm -> listOf(lm.x().toDouble(), lm.y().toDouble(), lm.z().toDouble()) }
        } else {
            emptyList()
        }

        val payload = hashMapOf<String, Any>(
            "type" to "frame",
            "landmarks" to points,
            "handFound" to points.isNotEmpty(),
            "lowLight" to lowLightActive,
            "fps" to smoothedFps,
            "frameWidth" to frameWidth,
            "frameHeight" to frameHeight,
            "isFrontCamera" to isFrontCamera,
            "rotationDegrees" to lastRotationDegrees,
            "delegate" to delegateName,
            "timestampMs" to result.timestampMs(),
        )

        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    private fun emitError(message: String) {
        val payload = hashMapOf<String, Any>(
            "type" to "error",
            "message" to message,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    companion object {
        private const val LOW_LIGHT_ENTER_THRESHOLD = 52.0
        private const val LOW_LIGHT_EXIT_THRESHOLD = 62.0
    }
}
