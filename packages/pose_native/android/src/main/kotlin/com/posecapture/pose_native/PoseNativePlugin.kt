package com.posecapture.pose_native

import android.os.Handler
import android.os.Looper
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Flutter <-> Kotlin bridge.
 *  - MethodChannel "pose_native/control": start(settings), stop()
 *  - EventChannel  "pose_native/frames":  one map per processed frame, plus status maps
 *  - Platform view "pose_native/preview": the CameraX PreviewView
 */
class PoseNativePlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var pipeline: CameraPipeline? = null
    private var lifecycleOwner: LifecycleOwner? = null
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        val newPipeline = CameraPipeline(context) { event -> sendEvent(event) }
        pipeline = newPipeline

        val control = MethodChannel(binding.binaryMessenger, "pose_native/control")
        control.setMethodCallHandler(this)
        methodChannel = control

        val frames = EventChannel(binding.binaryMessenger, "pose_native/frames")
        frames.setStreamHandler(this)
        eventChannel = frames

        binding.platformViewRegistry.registerViewFactory(
            "pose_native/preview",
            PreviewViewFactory(context) { view -> newPipeline.attachPreview(view.surfaceProvider) },
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        eventChannel?.setStreamHandler(null)
        methodChannel = null
        eventChannel = null
        pipeline?.dispose()
        pipeline = null
    }

    // FlutterActivity implements androidx LifecycleOwner, so CameraX follows the activity's
    // lifecycle: the camera closes when the app goes to the background and reopens on return.
    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        lifecycleOwner = binding.activity as? LifecycleOwner
    }

    override fun onDetachedFromActivityForConfigChanges() {
        lifecycleOwner = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        lifecycleOwner = binding.activity as? LifecycleOwner
    }

    override fun onDetachedFromActivity() {
        pipeline?.stop()
        lifecycleOwner = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> handleStart(call, result)
            "stop" -> {
                pipeline?.stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun handleStart(call: MethodCall, result: MethodChannel.Result) {
        val owner = lifecycleOwner
        val currentPipeline = pipeline
        if (owner == null || currentPipeline == null) {
            result.error("no_activity", "The camera needs an open app screen.", null)
            return
        }
        val model = call.argument<String>("model") ?: "lite"
        if (model != "lite" && model != "full") {
            result.error("bad_model", "Unknown model: $model", null)
            return
        }
        val config = PoseConfig(
            model = model,
            maxPoses = (call.argument<Int>("maxPoses") ?: 1).coerceIn(1, 10),
            preferGpu = call.argument<Boolean>("preferGpu") ?: true,
            targetFps = (call.argument<Int>("targetFps") ?: 30).coerceIn(1, 60),
        )
        currentPipeline.start(owner, config) { error ->
            if (error == null) result.success(null) else result.error("start_failed", error, null)
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    /** Events may come from the analysis thread; Flutter channels must be used on the main thread. */
    private fun sendEvent(event: Map<String, Any?>) {
        mainHandler.post { eventSink?.success(event) }
    }
}
