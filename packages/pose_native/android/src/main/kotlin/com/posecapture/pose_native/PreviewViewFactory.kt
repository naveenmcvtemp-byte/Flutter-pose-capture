package com.posecapture.pose_native

import android.content.Context
import android.view.View
import androidx.camera.view.PreviewView
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Creates the camera preview shown inside Flutter (an Android platform view).
 * COMPATIBLE mode = TextureView, which Flutter can compose with its own widgets on top.
 * FILL_CENTER matches the cover-fit used by the Flutter skeleton overlay.
 */
class PreviewViewFactory(
    private val fallbackContext: Context,
    private val onCreated: (PreviewView) -> Unit,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {

    override fun create(context: Context?, viewId: Int, args: Any?): PlatformView {
        val view = PreviewView(context ?: fallbackContext)
        view.setImplementationMode(PreviewView.ImplementationMode.COMPATIBLE)
        view.setScaleType(PreviewView.ScaleType.FILL_CENTER)
        onCreated(view)
        return object : PlatformView {
            override fun getView(): View = view
            override fun dispose() {}
        }
    }
}
