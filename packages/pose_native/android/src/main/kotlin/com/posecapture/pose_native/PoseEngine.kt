package com.posecapture.pose_native

import android.content.Context
import android.graphics.Bitmap
import android.util.Log
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.core.Delegate
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarkerResult
import java.io.Closeable
import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Settings for one pose-detection session. */
data class PoseConfig(
    val model: String,      // "lite" or "full"
    val maxPoses: Int,      // MediaPipe numPoses
    val preferGpu: Boolean, // try the GPU delegate first, fall back to CPU
    val targetFps: Int,     // upper limit on processed frames per second
)

/**
 * Wraps MediaPipe Pose Landmarker in VIDEO mode. All calls must come from one thread
 * (the camera analysis thread).
 */
class PoseEngine private constructor(
    private val context: Context,
    private val config: PoseConfig,
    private val modelBuffer: ByteBuffer, // kept alive for as long as the landmarker uses it
    private var landmarker: PoseLandmarker,
    delegate: String,
) : Closeable {

    /** "GPU" or "CPU": the delegate actually in use. */
    var delegateName: String = delegate
        private set

    val modelName: String get() = config.model

    fun detect(bitmap: Bitmap, timestampMs: Long): PoseLandmarkerResult {
        val image = BitmapImageBuilder(bitmap).build()
        try {
            return landmarker.detectForVideo(image, timestampMs)
        } catch (e: RuntimeException) {
            if (delegateName != "GPU") throw e
            // Some phones accept the GPU delegate at start-up but fail on the first frame.
            Log.w(TAG, "GPU inference failed, switching to CPU", e)
            landmarker.close()
            landmarker = build(context, modelBuffer, Delegate.CPU, config.maxPoses)
            delegateName = "CPU"
            return landmarker.detectForVideo(image, timestampMs)
        }
    }

    override fun close() {
        landmarker.close()
    }

    companion object {
        private const val TAG = "PoseEngine"

        fun create(context: Context, config: PoseConfig): PoseEngine {
            val buffer = loadModel(context, "pose_landmarker_${config.model}.task")
            if (config.preferGpu) {
                try {
                    val gpu = build(context, buffer, Delegate.GPU, config.maxPoses)
                    return PoseEngine(context, config, buffer, gpu, "GPU")
                } catch (e: Throwable) {
                    Log.w(TAG, "GPU delegate unavailable, using CPU", e)
                }
            }
            val cpu = build(context, buffer, Delegate.CPU, config.maxPoses)
            return PoseEngine(context, config, buffer, cpu, "CPU")
        }

        private fun build(
            context: Context,
            buffer: ByteBuffer,
            delegate: Delegate,
            maxPoses: Int,
        ): PoseLandmarker {
            val base = BaseOptions.builder()
                .setModelAssetBuffer(buffer)
                .setDelegate(delegate)
                .build()
            val options = PoseLandmarker.PoseLandmarkerOptions.builder()
                .setBaseOptions(base)
                .setRunningMode(RunningMode.VIDEO)
                .setNumPoses(maxPoses)
                .setMinPoseDetectionConfidence(0.5f)
                .setMinPosePresenceConfidence(0.5f)
                .setMinTrackingConfidence(0.5f)
                .setOutputSegmentationMasks(false)
                .build()
            return PoseLandmarker.createFromOptions(context, options)
        }

        /** Reads a model from the APK assets into a direct buffer (works even if the asset is compressed). */
        private fun loadModel(context: Context, assetName: String): ByteBuffer {
            val bytes = context.assets.open(assetName).use { it.readBytes() }
            val buffer = ByteBuffer.allocateDirect(bytes.size).order(ByteOrder.nativeOrder())
            buffer.put(bytes)
            buffer.rewind()
            return buffer
        }
    }
}
