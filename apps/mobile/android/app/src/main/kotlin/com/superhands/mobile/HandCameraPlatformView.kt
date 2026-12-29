package com.superhands.mobile

import android.content.Context
import android.view.View
import androidx.camera.view.PreviewView
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/**
 * Flutter PlatformView wrapping CameraX PreviewView in COMPATIBLE (TextureView) mode
 * so Flutter hand-landmark overlays and rounded controls composite cleanly on top.
 */
class HandCameraPlatformView(
    context: Context,
    private val controller: HandCameraController,
) : PlatformView {
    private val previewView = PreviewView(context).apply {
        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
        scaleType = PreviewView.ScaleType.FILL_CENTER
    }

    init {
        controller.attachPreviewView(previewView)
    }

    override fun getView(): View = previewView

    override fun dispose() {
        controller.detachPreviewView(previewView)
    }
}

class HandCameraViewFactory(
    private val controller: HandCameraController,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return HandCameraPlatformView(context, controller)
    }
}
