package com.posecapture.pose_native

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.lifecycle.LifecycleOwner
import com.google.mediapipe.tasks.components.containers.Landmark
import com.google.mediapipe.tasks.components.containers.NormalizedLandmark
import java.util.ArrayDeque
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Rear camera -> CameraX preview (shown in a PreviewView) + CameraX image analysis
 * (480x640 upright RGBA frames) -> MediaPipe -> compact number lists sent to Flutter.
 *
 * Both use cases ask for a 4:3 aspect ratio so the overlay lines up with the preview.
 * Inference runs on [analysisExecutor], never on the UI thread.
 */
class CameraPipeline(
    private val context: Context,
    private val emit: (Map<String, Any?>) -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val analysisExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    private var cameraProvider: ProcessCameraProvider? = null
    private var preview: Preview? = null
    private var surfaceProvider: Preview.SurfaceProvider? = null

    // Touched only on analysisExecutor.
    private var engine: PoseEngine? = null
    private var config: PoseConfig? = null
    private var firstSensorMs = -1L
    private var lastSensorMs = -1L
    private var frameNumber = 0L
    private val recentFrameTimes = ArrayDeque<Long>()

    @Volatile private var running = false

    /** Called on the main thread when the Flutter preview view is created. */
    fun attachPreview(provider: Preview.SurfaceProvider) {
        surfaceProvider = provider
        preview?.setSurfaceProvider(provider)
    }

    /** Starts (or restarts with new settings). Calls [onDone] on the main thread with an error or null. */
    fun start(owner: LifecycleOwner, newConfig: PoseConfig, onDone: (String?) -> Unit) {
        running = false
        analysisExecutor.execute {
            engine?.close()
            engine = null
            val created = try {
                PoseEngine.create(context, newConfig)
            } catch (e: Exception) {
                Log.e(TAG, "Could not load pose model", e)
                mainHandler.post { onDone("Could not load the ${newConfig.model} pose model: ${e.message}") }
                return@execute
            }
            engine = created
            config = newConfig
            firstSensorMs = -1L
            lastSensorMs = -1L
            frameNumber = 0L
            recentFrameTimes.clear()
            val delegate = created.delegateName
            mainHandler.post { bindCamera(owner, newConfig, delegate, onDone) }
        }
    }

    fun stop() {
        running = false
        cameraProvider?.unbindAll()
        preview = null
        analysisExecutor.execute {
            engine?.close()
            engine = null
        }
    }

    fun dispose() {
        stop()
        analysisExecutor.shutdown()
    }

    private fun bindCamera(owner: LifecycleOwner, cfg: PoseConfig, delegate: String, onDone: (String?) -> Unit) {
        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            try {
                val provider = future.get()
                cameraProvider = provider

                val previewSelector = ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .build()
                val newPreview = Preview.Builder()
                    .setResolutionSelector(previewSelector)
                    .build()

                // Inference resolution is chosen separately from the preview resolution.
                val analysisSelector = ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .setResolutionStrategy(
                        ResolutionStrategy(Size(640, 480), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER)
                    )
                    .build()
                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(analysisSelector)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888)
                    .setOutputImageRotationEnabled(true)
                    .build()
                analysis.setAnalyzer(analysisExecutor) { image -> analyze(image) }

                provider.unbindAll()
                provider.bindToLifecycle(owner, CameraSelector.DEFAULT_BACK_CAMERA, newPreview, analysis)
                preview = newPreview
                surfaceProvider?.let { newPreview.setSurfaceProvider(it) }
                running = true
                Log.i(TAG, "camera started model=${cfg.model} delegate=$delegate")
                emit(
                    mapOf(
                        "type" to "status",
                        "state" to "running",
                        "model" to cfg.model,
                        "delegate" to delegate,
                    )
                )
                onDone(null)
            } catch (e: Exception) {
                Log.e(TAG, "Could not start the camera", e)
                onDone("Could not start the camera: ${e.message}")
            }
        }, context.mainExecutor)
    }

    private fun analyze(image: ImageProxy) {
        try {
            val eng = engine ?: return
            val cfg = config ?: return
            if (!running) return

            // Sensor timestamp (ns, monotonic) -> ms. MediaPipe VIDEO mode needs it to increase.
            val sensorMs = image.imageInfo.timestamp / 1_000_000L
            if (lastSensorMs >= 0) {
                if (sensorMs <= lastSensorMs) return
                val minIntervalMs = 1000L / cfg.targetFps.coerceIn(1, 60)
                if (sensorMs - lastSensorMs < minIntervalMs) return // throttle to target FPS
            }

            val bitmap = upright(image.toBitmap(), image.imageInfo.rotationDegrees)
            val wallClockMs = System.currentTimeMillis()
            val startNs = SystemClock.elapsedRealtimeNanos()
            val result = eng.detect(bitmap, sensorMs)
            val inferenceMs = (SystemClock.elapsedRealtimeNanos() - startNs) / 1_000_000.0

            if (firstSensorMs < 0) firstSensorMs = sensorMs
            lastSensorMs = sensorMs
            frameNumber += 1

            val poses = ArrayList<FloatArray>()
            for (pose in result.landmarks()) poses.add(packNormalized(pose))
            val worldPoses = ArrayList<FloatArray>()
            for (pose in result.worldLandmarks()) worldPoses.add(packWorld(pose))

            emit(
                mapOf(
                    "type" to "frame",
                    "frameNumber" to frameNumber,
                    "timestampMs" to (sensorMs - firstSensorMs),
                    "wallClockMs" to wallClockMs,
                    "imageWidth" to bitmap.width,
                    "imageHeight" to bitmap.height,
                    "inferenceMs" to inferenceMs,
                    "fps" to measureFps(),
                    "model" to eng.modelName,
                    "delegate" to eng.delegateName,
                    "poses" to poses,
                    "worldPoses" to worldPoses,
                )
            )
            if (frameNumber % 30L == 1L) {
                Log.i(
                    TAG,
                    "frame=$frameNumber size=${bitmap.width}x${bitmap.height} model=${eng.modelName} " +
                        "delegate=${eng.delegateName} people=${poses.size} inferenceMs=${"%.1f".format(inferenceMs)}",
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "Frame analysis failed", e)
            emit(mapOf("type" to "status", "state" to "error", "message" to "Frame analysis failed: ${e.message}"))
        } finally {
            image.close()
        }
    }

    /** Processed frames per second over the last second (wall time on this thread). */
    private fun measureFps(): Double {
        val now = SystemClock.elapsedRealtime()
        recentFrameTimes.addLast(now)
        while (recentFrameTimes.isNotEmpty() && now - recentFrameTimes.first() > 1000L) {
            recentFrameTimes.removeFirst()
        }
        if (recentFrameTimes.size < 2) return 0.0
        val span = (recentFrameTimes.last() - recentFrameTimes.first()).toDouble()
        if (span <= 0.0) return 0.0
        return (recentFrameTimes.size - 1) * 1000.0 / span
    }

    private fun upright(bitmap: Bitmap, rotationDegrees: Int): Bitmap {
        // CameraX already rotates (setOutputImageRotationEnabled); this is a safety net.
        if (rotationDegrees == 0) return bitmap
        val matrix = Matrix()
        matrix.postRotate(rotationDegrees.toFloat())
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }

    companion object {
        private const val TAG = "CameraPipeline"

        /** 5 numbers per landmark: x, y, z, visibility, presence (-1 = not provided). */
        const val VALUES_PER_LANDMARK = 5

        fun packNormalized(pose: List<NormalizedLandmark>): FloatArray {
            val out = FloatArray(pose.size * VALUES_PER_LANDMARK)
            for ((i, lm) in pose.withIndex()) {
                val o = i * VALUES_PER_LANDMARK
                out[o] = lm.x()
                out[o + 1] = lm.y()
                out[o + 2] = lm.z()
                out[o + 3] = lm.visibility().orElse(-1f)
                out[o + 4] = lm.presence().orElse(-1f)
            }
            return out
        }

        fun packWorld(pose: List<Landmark>): FloatArray {
            val out = FloatArray(pose.size * VALUES_PER_LANDMARK)
            for ((i, lm) in pose.withIndex()) {
                val o = i * VALUES_PER_LANDMARK
                out[o] = lm.x()
                out[o + 1] = lm.y()
                out[o + 2] = lm.z()
                out[o + 3] = lm.visibility().orElse(-1f)
                out[o + 4] = lm.presence().orElse(-1f)
            }
            return out
        }
    }
}
